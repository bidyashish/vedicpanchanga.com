"""Verify Sign in with Apple identity tokens (iOS app and website).

The client gets an identity token (RS256 JWT) from Apple and posts it to
``POST /api/auth/apple``: the iOS app from ``ASAuthorizationController``, the
website from Apple's JS popup (``lib/appleIdentity.ts``). We check the
signature against Apple's published keys
(``https://appleid.apple.com/auth/keys``, cached by PyJWT), the issuer, expiry
and the audience. The audience differs per client: the app's bundle id
(``APPLE_BUNDLE_ID``) for the native app, the Services ID
(``APPLE_SERVICES_ID``) for the website. Either can be set alone.

Apple only sends the user's name to the app on the very first authorization
and never puts it in the token, so the name arrives as a separate, untrusted
request field. The email claim is verified by Apple (it may be a
``privaterelay.appleid.com`` address when the user hides theirs).

Deleting an account must also revoke the app's Apple authorization (App Review
guideline 5.1.1(v)). With ``APPLE_TEAM_ID``, ``APPLE_KEY_ID`` and
``APPLE_PRIVATE_KEY`` set, sign-in trades the client's one-time authorization
code for a refresh token (``exchange_code``), which is kept on the user row and
revoked on deletion (``revoke``). Both are best effort: an Apple outage never
blocks a sign-in or a deletion.
"""

from __future__ import annotations

import logging
import os
import time
from typing import Any, Optional

import jwt
import requests

from .mailer import public_url

logger = logging.getLogger(__name__)

ISSUER = "https://appleid.apple.com"
JWKS_URL = "https://appleid.apple.com/auth/keys"
TOKEN_URL = "https://appleid.apple.com/auth/token"
REVOKE_URL = "https://appleid.apple.com/auth/revoke"

_jwks: Optional[jwt.PyJWKClient] = None


def bundle_id() -> Optional[str]:
    return os.environ.get("APPLE_BUNDLE_ID", "").strip() or None


def services_id() -> Optional[str]:
    """The Services ID the website signs in with (its OAuth client id)."""
    return os.environ.get("APPLE_SERVICES_ID", "").strip() or None


def audiences() -> list[str]:
    return [a for a in (bundle_id(), services_id()) if a]


def enabled() -> bool:
    return bool(audiences())


def _signing_key(token: str) -> Any:
    """Apple's public key for this token's ``kid``. Tests replace this."""
    global _jwks
    if _jwks is None:
        _jwks = jwt.PyJWKClient(JWKS_URL, cache_keys=True, timeout=10)
    return _jwks.get_signing_key_from_jwt(token).key


def verify_identity_token(token: str) -> dict[str, Any]:
    """Return the token claims (``sub``, ``email``, ``email_verified``).

    Raises ``ValueError`` on any verification failure.
    """
    aud = audiences()
    if not aud:
        raise ValueError("Sign in with Apple not configured")
    try:
        claims = jwt.decode(
            token,
            _signing_key(token),
            algorithms=["RS256"],
            audience=aud,
            issuer=ISSUER,
            options={"require": ["exp", "iat", "sub"]},
        )
    except jwt.PyJWTError as exc:
        raise ValueError(str(exc)) from exc
    return claims


def email_verified(claims: dict[str, Any]) -> bool:
    # Apple sends this claim as the string "true" in some tokens.
    return str(claims.get("email_verified")).lower() == "true"


# ── token revocation ─────────────────────────────────────────────────────


def _key_config() -> Optional[tuple[str, str, str]]:
    """(team id, key id, private key PEM), or None unless all three are set."""
    team, kid, key = (
        os.environ.get(name, "").strip()
        for name in ("APPLE_TEAM_ID", "APPLE_KEY_ID", "APPLE_PRIVATE_KEY")
    )
    if not (team and kid and key):
        return None
    # The .p8 file is multi-line; an env file usually holds it with literal \n.
    return team, kid, key.replace("\\n", "\n")


def _post(url: str, client_id: str, fields: dict[str, str]) -> Optional[dict[str, Any]]:
    """POST to Apple as ``client_id``. None when unconfigured or on failure."""
    config = _key_config()
    if config is None:
        return None
    team, kid, key = config
    now = int(time.time())
    try:
        secret = jwt.encode(
            {
                "iss": team,
                "iat": now,
                "exp": now + 300,
                "aud": ISSUER,
                "sub": client_id,
            },
            key,
            algorithm="ES256",
            headers={"kid": kid},
        )
        resp = requests.post(
            url,
            data={"client_id": client_id, "client_secret": secret, **fields},
            timeout=10,
        )
        if resp.status_code != 200:
            logger.error("Apple %s answered %s: %s", url, resp.status_code, resp.text)
            return None
        # A successful revoke has an empty body.
        return resp.json() if resp.content else {}
    except (requests.RequestException, jwt.PyJWTError, ValueError) as exc:
        logger.error("Apple %s failed: %s", url, exc)
        return None


def exchange_code(code: str, client_id: str) -> Optional[str]:
    """Trade a one-time authorization code for a refresh token."""
    fields = {"code": code, "grant_type": "authorization_code"}
    if client_id == services_id():
        # Must repeat the redirect URI of the web popup (lib/appleIdentity.ts).
        fields["redirect_uri"] = f"{public_url()}/account"
    return (_post(TOKEN_URL, client_id, fields) or {}).get("refresh_token")


def revoke(user: dict[str, Any]) -> None:
    """Withdraw our Apple authorization for an account being deleted."""
    token, client_id = user.get("apple_refresh_token"), user.get("apple_client_id")
    if token and client_id:
        fields = {"token": token, "token_type_hint": "refresh_token"}
        _post(REVOKE_URL, client_id, fields)
