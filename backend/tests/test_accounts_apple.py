"""iOS-app account endpoints: Sign in with Apple, App Store subscription
verification and App Store Server Notifications.

Nothing here talks to Apple. Sign-in tokens are signed with a throw-away RSA
key that stands in for Apple's JWKS; App Store JWS are signed by a throw-away
root -> intermediate -> leaf chain that stands in for Apple Root CA G3. The
real bundled root is checked separately (hash pin + rejection of our fake
chain).
"""

from __future__ import annotations

import base64
import time
from datetime import datetime, timedelta, timezone

import jwt
import pytest
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, rsa
from cryptography.x509.oid import NameOID
from fastapi.testclient import TestClient

import accounts.apple_auth as apple_auth
import accounts.apple_billing as apple_billing
import accounts.google_auth as google_auth
import accounts.ratelimit as ratelimit
from accounts import db, users
from server import app

BUNDLE = "com.example.panchanga"
MONTHLY = f"{BUNDLE}.premium.monthly"
PASSWORD = "correct horse battery"


@pytest.fixture(scope="module")
def db_file(tmp_path_factory):
    return tmp_path_factory.mktemp("accounts_apple") / "app.db"


@pytest.fixture(autouse=True)
def apple_env(monkeypatch, db_file):
    monkeypatch.setenv("SESSION_SECRET", "test-session-secret-not-for-prod")
    monkeypatch.setenv("DATABASE_PATH", str(db_file))
    monkeypatch.setenv("APPLE_BUNDLE_ID", BUNDLE)
    for var in (
        "API_KEYS",
        "APPLE_IAP_PRODUCT_IDS",
        "APPLE_SERVICES_ID",
        "APPLE_TEAM_ID",
        "APPLE_KEY_ID",
        "APPLE_PRIVATE_KEY",
        "GOOGLE_CLIENT_IDS",
    ):
        monkeypatch.delenv(var, raising=False)
    db.reset_schema_cache()
    ratelimit.reset()


@pytest.fixture
def client():
    return TestClient(app)


def _signup(client, email):
    r = client.post("/api/auth/signup", json={"email": email, "password": PASSWORD})
    assert r.status_code == 200, r.text
    return r.json()["user"]


# ── Sign in with Apple ───────────────────────────────────────────────────

_RSA = rsa.generate_private_key(public_exponent=65537, key_size=2048)


@pytest.fixture
def apple_keys(monkeypatch):
    monkeypatch.setattr(apple_auth, "_signing_key", lambda token: _RSA.public_key())


def _identity_token(sub="apple-1", email="apple@example.com", **overrides):
    claims = {
        "iss": apple_auth.ISSUER,
        "aud": BUNDLE,
        "sub": sub,
        "iat": int(time.time()),
        "exp": int(time.time()) + 600,
        "email": email,
        "email_verified": "true",
    }
    claims.update(overrides)
    claims = {k: v for k, v in claims.items() if v is not None}
    return jwt.encode(claims, _RSA, algorithm="RS256")


def test_config_reports_apple_flags(client, monkeypatch):
    cfg = client.get("/api/auth/config").json()
    assert cfg["apple"] is True and cfg["apple_billing"] is True
    monkeypatch.delenv("APPLE_BUNDLE_ID")
    cfg = client.get("/api/auth/config").json()
    assert cfg["apple"] is False and cfg["apple_billing"] is False
    r = client.post("/api/auth/apple", json={"identity_token": "x"})
    assert r.status_code == 503 and r.json()["detail"] == "apple_disabled"


def test_web_services_id_is_a_separate_audience(client, apple_keys, monkeypatch):
    web_token = _identity_token("apple-web", "web@example.com", aud="com.example.web")
    r = client.post("/api/auth/apple", json={"identity_token": web_token})
    assert r.status_code == 401  # Services ID not configured yet

    monkeypatch.setenv("APPLE_SERVICES_ID", "com.example.web")
    cfg = client.get("/api/auth/config").json()
    assert cfg["apple_client_id"] == "com.example.web" and cfg["apple"] is True
    r = client.post("/api/auth/apple", json={"identity_token": web_token})
    assert r.status_code == 200 and r.json()["user"]["provider"] == "apple"

    # Web only (no iOS bundle id): sign-in works, App Store billing stays off.
    monkeypatch.delenv("APPLE_BUNDLE_ID")
    cfg = client.get("/api/auth/config").json()
    assert cfg["apple"] is False and cfg["apple_billing"] is False
    again = TestClient(app).post("/api/auth/apple", json={"identity_token": web_token})
    assert again.status_code == 200


def test_apple_creates_then_reuses_user(client, apple_keys):
    r = client.post(
        "/api/auth/apple",
        json={"identity_token": _identity_token(), "name": "Asha Rao"},
    )
    assert r.status_code == 200, r.text
    user = r.json()["user"]
    assert user["provider"] == "apple" and user["name"] == "Asha Rao"
    assert user["has_password"] is False
    assert client.get("/api/auth/me").json()["user"]["id"] == user["id"]

    # Later sign-ins carry no email and no name; the sub alone identifies them.
    again = TestClient(app).post(
        "/api/auth/apple", json={"identity_token": _identity_token(email=None)}
    )
    assert again.json()["user"]["id"] == user["id"]


def test_apple_links_to_existing_email_account(client, apple_keys):
    uid = _signup(client, "applelink@example.com")["id"]
    r = TestClient(app).post(
        "/api/auth/apple",
        json={"identity_token": _identity_token("apple-link", "AppleLink@example.com")},
    )
    assert r.status_code == 200
    assert r.json()["user"]["id"] == uid
    assert r.json()["user"]["has_password"] is True


@pytest.mark.parametrize(
    "overrides",
    [
        {"aud": "com.someone.else"},
        {"iss": "https://evil.example"},
        {"exp": int(time.time()) - 60},
        {"sub": "apple-unverified", "email_verified": "false"},
        {"sub": "apple-no-email", "email": None},
    ],
)
def test_apple_rejects_bad_tokens(client, apple_keys, overrides):
    r = client.post(
        "/api/auth/apple", json={"identity_token": _identity_token(**overrides)}
    )
    assert r.status_code == 401 and r.json()["detail"] == "apple_token_invalid"


def test_apple_rejects_token_signed_by_another_key(client, apple_keys):
    other = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    token = jwt.encode(
        {
            "iss": apple_auth.ISSUER,
            "aud": BUNDLE,
            "sub": "x",
            "iat": int(time.time()),
            "exp": int(time.time()) + 600,
        },
        other,
        algorithm="RS256",
    )
    r = client.post("/api/auth/apple", json={"identity_token": token})
    assert r.status_code == 401


# ── Apple token revocation on account deletion ───────────────────────────


@pytest.fixture
def apple_http(monkeypatch):
    """Configure a signing key and record what would be posted to Apple."""
    key = ec.generate_private_key(ec.SECP256R1())
    pem = key.private_bytes(
        serialization.Encoding.PEM,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    ).decode()
    monkeypatch.setenv("APPLE_TEAM_ID", "TEAM123456")
    monkeypatch.setenv("APPLE_KEY_ID", "KEY1234567")
    monkeypatch.setenv("APPLE_PRIVATE_KEY", pem.replace("\n", "\\n"))
    calls = []

    class Reply:
        def __init__(self, status, content):
            self.status_code, self.content, self.text = status, content, ""

        def json(self):
            return {"refresh_token": "refresh-1"}

    def post(url, data, timeout):
        claims = jwt.decode(
            data["client_secret"],
            key.public_key(),
            algorithms=["ES256"],
            audience=apple_auth.ISSUER,
        )
        assert claims["iss"] == "TEAM123456" and claims["sub"] == data["client_id"]
        assert jwt.get_unverified_header(data["client_secret"])["kid"] == "KEY1234567"
        calls.append((url, data))
        if post.fail:
            return Reply(400, b"{}")
        return Reply(200, b"" if url == apple_auth.REVOKE_URL else b"{}")

    post.fail = False
    monkeypatch.setattr(apple_auth.requests, "post", post)
    return calls, post


def _apple_login(client, sub, **token):
    r = client.post(
        "/api/auth/apple",
        json={
            "identity_token": _identity_token(sub, f"{sub}@example.com", **token),
            "authorization_code": "code-1",
        },
    )
    assert r.status_code == 200, r.text
    return r.json()["user"]


def test_delete_revokes_apple_authorization(client, apple_keys, apple_http):
    calls, _ = apple_http
    user = _apple_login(client, "revoke-app")
    assert "refresh-1" not in str(user)  # never leaves the server
    assert client.delete("/api/auth/account").status_code == 200
    (token_url, exchange), (revoke_url, revoked) = calls
    assert token_url == apple_auth.TOKEN_URL and exchange["code"] == "code-1"
    assert "redirect_uri" not in exchange
    assert revoke_url == apple_auth.REVOKE_URL and revoked["token"] == "refresh-1"
    assert exchange["client_id"] == revoked["client_id"] == BUNDLE
    assert users.get_user_by_id(user["id"]) is None


def test_web_sign_in_revokes_with_the_services_id(
    client, apple_keys, apple_http, monkeypatch
):
    monkeypatch.setenv("APPLE_SERVICES_ID", "com.example.web")
    calls, _ = apple_http
    _apple_login(client, "revoke-web", aud="com.example.web")
    client.delete("/api/auth/account")
    assert calls[0][1]["redirect_uri"].endswith("/account")
    assert [c[1]["client_id"] for c in calls] == ["com.example.web"] * 2


def test_apple_failure_blocks_neither_sign_in_nor_deletion(
    client, apple_keys, apple_http
):
    calls, post = apple_http
    post.fail = True
    user = _apple_login(client, "revoke-down")
    post.fail = False
    _apple_login(client, "revoke-down")  # an existing user gets a token later
    post.fail = True
    assert client.delete("/api/auth/account").status_code == 200
    assert len(calls) == 3 and users.get_user_by_id(user["id"]) is None


# ── Google: extra audiences for the iOS client id ────────────────────────


def test_google_accepts_ios_client_id_audience(monkeypatch):
    monkeypatch.setenv("GOOGLE_CLIENT_ID", "web.apps.googleusercontent.com")
    monkeypatch.setenv(
        "GOOGLE_CLIENT_IDS",
        "ios.apps.googleusercontent.com, web.apps.googleusercontent.com",
    )
    seen = {}

    def fake_verify(token, request, audience):
        seen["audience"] = audience
        return {
            "iss": "https://accounts.google.com",
            "sub": "g",
            "email": "g@example.com",
            "email_verified": True,
        }

    monkeypatch.setattr(google_auth.id_token, "verify_oauth2_token", fake_verify)
    google_auth.verify_credential("token")
    assert seen["audience"] == [
        "web.apps.googleusercontent.com",
        "ios.apps.googleusercontent.com",
    ]


# ── App Store JWS ────────────────────────────────────────────────────────


def _cert(subject, issuer_name, public_key, signing_key, *, ca, oid=None, days=365):
    now = datetime.now(timezone.utc)
    builder = (
        x509.CertificateBuilder()
        .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, subject)]))
        .issuer_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, issuer_name)]))
        .public_key(public_key)
        .serial_number(x509.random_serial_number())
        .not_valid_before(now - timedelta(days=1))
        .not_valid_after(now + timedelta(days=days))
        .add_extension(x509.BasicConstraints(ca=ca, path_length=None), critical=True)
    )
    if oid is not None:
        builder = builder.add_extension(
            x509.UnrecognizedExtension(oid, b"\x05\x00"), critical=False
        )
    return builder.sign(signing_key, hashes.SHA256())


class Chain:
    """A stand-in for Apple's root -> WWDR intermediate -> signing leaf."""

    def __init__(self, *, leaf_oid=apple_billing._LEAF_OID, leaf_days=365):
        self.root_key = ec.generate_private_key(ec.SECP384R1())
        self.inter_key = ec.generate_private_key(ec.SECP384R1())
        self.leaf_key = ec.generate_private_key(ec.SECP256R1())
        self.root = _cert(
            "Test Root", "Test Root", self.root_key.public_key(), self.root_key, ca=True
        )
        self.inter = _cert(
            "Test WWDR",
            "Test Root",
            self.inter_key.public_key(),
            self.root_key,
            ca=True,
            oid=apple_billing._INTERMEDIATE_OID,
        )
        self.leaf = _cert(
            "Test Leaf",
            "Test WWDR",
            self.leaf_key.public_key(),
            self.inter_key,
            ca=False,
            oid=leaf_oid,
            days=leaf_days,
        )

    def sign(self, payload, key=None):
        x5c = [
            base64.b64encode(c.public_bytes(serialization.Encoding.DER)).decode()
            for c in (self.leaf, self.inter, self.root)
        ]
        return jwt.encode(
            payload, key or self.leaf_key, algorithm="ES256", headers={"x5c": x5c}
        )


CHAIN = Chain()


@pytest.fixture
def fake_root(monkeypatch):
    monkeypatch.setattr(apple_billing, "_root", lambda: CHAIN.root)


def _ms(dt):
    return int(dt.timestamp() * 1000)


def _tx(original_id, *, days=30, **overrides):
    tx = {
        "bundleId": BUNDLE,
        "productId": MONTHLY,
        "originalTransactionId": original_id,
        "transactionId": original_id,
        "expiresDate": _ms(datetime.now(timezone.utc) + timedelta(days=days)),
        "environment": "Sandbox",
        "type": "Auto-Renewable Subscription",
    }
    tx.update(overrides)
    return tx


def _submit(client, payload, chain=CHAIN):
    return client.post(
        "/api/billing/apple/transaction",
        json={"signed_transaction": chain.sign(payload)},
    )


def test_bundled_root_is_apples_and_rejects_other_chains():
    root = apple_billing._root()
    assert "Apple Root CA - G3" in root.subject.rfc4514_string()
    # A well-formed chain that does not lead to Apple's root is refused.
    with pytest.raises(ValueError, match="Apple's root"):
        apple_billing.verify_jws(CHAIN.sign(_tx("1")))


def test_verify_jws_checks_chain_markers_and_signature(fake_root):
    assert apple_billing.verify_jws(CHAIN.sign(_tx("1")))["productId"] == MONTHLY

    with pytest.raises(ValueError):  # signed by a key that is not the leaf's
        stranger = ec.generate_private_key(ec.SECP256R1())
        apple_billing.verify_jws(CHAIN.sign(_tx("1"), key=stranger))
    with pytest.raises(ValueError):  # leaf without the App Store marker
        apple_billing.verify_jws(Chain(leaf_oid=None).sign(_tx("1")))
    with pytest.raises(ValueError):  # another root entirely
        apple_billing.verify_jws(Chain().sign(_tx("1")))
    with pytest.raises(ValueError):  # no certificates at all
        apple_billing.verify_jws(
            jwt.encode(_tx("1"), CHAIN.leaf_key, algorithm="ES256")
        )
    with pytest.raises(ValueError):
        apple_billing.verify_jws("not-a-jws")


def test_transaction_requires_login_and_configuration(client, fake_root, monkeypatch):
    assert _submit(client, _tx("100")).status_code == 401
    _signup(client, "iap-off@example.com")
    monkeypatch.delenv("APPLE_BUNDLE_ID")
    r = _submit(client, _tx("100"))
    assert r.status_code == 503 and r.json()["detail"] == "billing_disabled"


def test_transaction_grants_premium(client, fake_root):
    _signup(client, "iap@example.com")
    r = _submit(client, _tx("200"))
    assert r.status_code == 200, r.text
    user = r.json()["user"]
    assert user["is_premium"] is True and user["plan"] == "premium"
    assert user["billing_provider"] == "apple"
    assert user["subscription_status"] == "active"
    assert user["has_billing"] is False  # no Stripe portal for App Store plans

    # A replay of an older renewal must not shorten the recorded period.
    until = user["premium_until"]
    r = _submit(client, _tx("200", days=2))
    assert r.json()["user"]["premium_until"] == until


@pytest.mark.parametrize(
    "overrides",
    [
        {"bundleId": "com.someone.else"},
        {"productId": "com.example.panchanga.coins"},
        {"originalTransactionId": ""},
    ],
)
def test_transaction_for_another_app_or_product_rejected(client, fake_root, overrides):
    _signup(client, f"iap-bad-{abs(hash(str(overrides)))}@example.com")
    r = _submit(client, _tx("300", **overrides))
    assert r.status_code == 400
    assert r.json()["detail"] == "apple_transaction_invalid"
    assert client.get("/api/auth/me").json()["user"]["is_premium"] is False


def test_untrusted_chain_rejected_by_endpoint(client, fake_root):
    _signup(client, "iap-forged@example.com")
    r = _submit(client, _tx("350"), chain=Chain())
    assert r.status_code == 400
    assert client.get("/api/auth/me").json()["user"]["is_premium"] is False


def _me(client):
    return client.get("/api/auth/me").json()["user"]


def test_running_subscription_moves_to_the_account_that_restores_it(client, fake_root):
    first = _signup(client, "iap-first@example.com")
    assert _submit(client, _tx("400", days=20)).status_code == 200
    users.update_billing(first["id"], cancel_at_period_end=True)
    until = _me(client)["premium_until"]

    other = TestClient(app)
    second = _signup(other, "iap-second@example.com")
    # An older, still running renewal: the recorded period and the
    # "auto-renew is off" flag travel with the subscription.
    r = _submit(other, _tx("400", days=5))
    assert r.status_code == 200, r.text
    moved = r.json()["user"]
    assert moved["is_premium"] is True and moved["billing_provider"] == "apple"
    assert moved["premium_until"] == until and moved["cancel_at_period_end"] is True

    # Never both at once.
    old = _me(client)
    assert old["is_premium"] is False and old["billing_provider"] is None
    assert old["subscription_status"] is None

    # Apple's notifications now follow the new account.
    _notify(client, "DID_RENEW", _tx("400", days=50), {"autoRenewStatus": 1})
    assert users.get_user_by_id(second["id"])["premium_until"] > until
    assert _me(client)["is_premium"] is False


def test_subscription_does_not_move_when_ended_or_not_needed(client, fake_root):
    _signup(client, "iap-keep@example.com")
    assert _submit(client, _tx("410")).status_code == 200

    other = TestClient(app)
    _signup(other, "iap-taker@example.com")
    for tx in (
        _tx("410", days=-1),
        _tx("410", revocationDate=_ms(datetime.now(timezone.utc))),
    ):
        r = _submit(other, tx)
        assert r.status_code == 409
        assert r.json()["detail"] == "apple_subscription_in_use"

    # An account that is already Premium does not take a second one.
    assert _submit(other, _tx("411")).status_code == 200
    r = _submit(other, _tx("410"))
    assert r.status_code == 409 and r.json()["detail"] == "apple_subscription_in_use"
    assert _me(client)["is_premium"] is True


def test_moving_an_old_subscription_keeps_the_stripe_plan(client, fake_root):
    uid = _signup(client, "iap-now-stripe@example.com")["id"]
    future = (datetime.now(timezone.utc) + timedelta(days=20)).isoformat()
    users.update_billing(
        uid,
        apple_original_transaction_id="420",
        premium_until=future,
        subscription_status="active",
        billing_provider="stripe",
    )
    other = TestClient(app)
    _signup(other, "iap-from-stripe@example.com")
    r = _submit(other, _tx("420"))
    assert r.status_code == 200 and r.json()["user"]["is_premium"] is True
    kept = _me(client)
    assert kept["is_premium"] is True and kept["billing_provider"] == "stripe"


def test_revoked_and_expired_transactions_give_no_premium(client, fake_root):
    _signup(client, "iap-revoked@example.com")
    r = _submit(client, _tx("500", revocationDate=_ms(datetime.now(timezone.utc))))
    assert r.status_code == 200 and r.json()["user"]["is_premium"] is False
    other = TestClient(app)
    _signup(other, "iap-expired@example.com")
    r = _submit(other, _tx("501", days=-3))
    assert r.json()["user"]["is_premium"] is False
    assert r.json()["user"]["subscription_status"] == "expired"


def test_stripe_subscriber_cannot_attach_app_store_plan(client, fake_root):
    uid = _signup(client, "iap-stripe@example.com")["id"]
    future = (datetime.now(timezone.utc) + timedelta(days=20)).isoformat()
    users.update_billing(
        uid,
        premium_until=future,
        subscription_status="active",
        billing_provider="stripe",
    )
    r = _submit(client, _tx("600"))
    assert r.status_code == 409 and r.json()["detail"] == "already_premium"


# ── App Store Server Notifications ───────────────────────────────────────


def _notify(client, kind, tx, renewal=None, uuid=None, chain=CHAIN):
    data = {"bundleId": BUNDLE, "environment": "Sandbox"}
    if tx is not None:
        data["signedTransactionInfo"] = chain.sign(tx)
    if renewal is not None:
        data["signedRenewalInfo"] = chain.sign(renewal)
    payload = {
        "notificationType": kind,
        "notificationUUID": uuid or f"{kind}-{time.time_ns()}",
        "data": data,
    }
    return client.post(
        "/api/billing/apple/notifications", json={"signedPayload": chain.sign(payload)}
    )


def test_notifications_renew_cancel_and_refund(client, fake_root, monkeypatch):
    # Reachable without an API key, like the Stripe webhook.
    monkeypatch.setenv("API_KEYS", "k1")
    monkeypatch.setenv("AUTH_EXEMPT_ORIGINS", "")
    uid = _signup(TestClient(app, headers={"X-API-Key": "k1"}), "iap-n@example.com")[
        "id"
    ]
    users.update_billing(
        uid,
        apple_original_transaction_id="700",
        billing_provider="apple",
        premium_until=(datetime.now(timezone.utc) + timedelta(days=1)).isoformat(
            timespec="seconds"
        ),
        subscription_status="active",
    )

    r = _notify(client, "DID_RENEW", _tx("700", days=31), {"autoRenewStatus": 1})
    assert r.status_code == 200, r.text
    row = users.get_user_by_id(uid)
    assert users.is_premium(row)
    assert datetime.fromisoformat(row["premium_until"]) > datetime.now(
        timezone.utc
    ) + timedelta(days=30)
    assert row["cancel_at_period_end"] == 0

    # Auto-renew switched off: still Premium, flagged as ending.
    r = _notify(
        client,
        "DID_CHANGE_RENEWAL_STATUS",
        _tx("700", days=31),
        {"autoRenewStatus": 0},
    )
    row = users.get_user_by_id(uid)
    assert users.is_premium(row) and row["cancel_at_period_end"] == 1

    # Refund: access ends immediately.
    r = _notify(
        client,
        "REFUND",
        _tx("700", days=31, revocationDate=_ms(datetime.now(timezone.utc))),
    )
    assert r.status_code == 200
    assert users.is_premium(users.get_user_by_id(uid)) is False


def test_notification_duplicates_unknown_users_and_forgeries(client, fake_root):
    r = _notify(client, "DID_RENEW", _tx("800"), uuid="dupe-1")
    assert r.status_code == 200 and "duplicate" not in r.json()  # unknown user: ack
    r = _notify(client, "DID_RENEW", _tx("800"), uuid="dupe-1")
    assert r.json().get("duplicate") is True
    assert _notify(client, "TEST", None).status_code == 200

    r = _notify(client, "DID_RENEW", _tx("800"), chain=Chain())
    assert r.status_code == 400 and r.json()["detail"] == "invalid_signature"


def test_grace_period_extends_access(client, fake_root):
    uid = _signup(client, "iap-grace@example.com")["id"]
    assert _submit(client, _tx("900", days=1)).status_code == 200
    grace = _ms(datetime.now(timezone.utc) + timedelta(days=16))
    _notify(
        client,
        "DID_FAIL_TO_RENEW",
        _tx("900", days=1),
        {"autoRenewStatus": 1, "gracePeriodExpiresDate": grace},
    )
    row = users.get_user_by_id(uid)
    assert datetime.fromisoformat(row["premium_until"]) > datetime.now(
        timezone.utc
    ) + timedelta(days=15)


# ── schema migration ─────────────────────────────────────────────────────


def test_migration_upgrades_a_version_1_database(tmp_path, monkeypatch):
    import sqlite3

    path = tmp_path / "old.db"
    conn = sqlite3.connect(path)
    conn.executescript(db.SCHEMA)
    conn.execute(
        "INSERT INTO users (id, email, created_at) VALUES ('u1', 'old@example.com', 'x')"
    )
    conn.execute("PRAGMA user_version=1")
    conn.commit()
    conn.close()

    monkeypatch.setenv("DATABASE_PATH", str(path))
    db.reset_schema_cache()
    row = users.get_user_by_email("old@example.com")
    assert row is not None and row["apple_sub"] is None
    assert row["billing_provider"] is None
    with db.connect() as c:
        assert c.execute("PRAGMA user_version").fetchone()[0] == max(db.MIGRATIONS)
    db.reset_schema_cache()
    assert users.get_user_by_id("u1") is not None  # second open: no re-run
