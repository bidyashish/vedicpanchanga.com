"""``/api/billing/apple/*`` - Premium bought in the iOS app (StoreKit 2).

Apple requires in-app purchase for digital subscriptions sold inside an app,
so the iOS client cannot use Stripe Checkout. Entitlement is still written
only from data Apple signed:

1. The app buys an auto-renewable subscription and posts the transaction's
   JWS (``Transaction.jwsRepresentation``) to ``POST /billing/apple/transaction``
   while signed in. We verify the JWS and set ``premium_until`` to its
   ``expiresDate``. The subscription (``originalTransactionId``) belongs to
   one user at a time. When another account that is not Premium presents it
   while it is still running ("Restore purchases" after signing in a
   different way), it moves there and the old account goes back to Free;
   otherwise that account gets 409 ``apple_subscription_in_use``.
2. Apple calls ``POST /billing/apple/notifications`` (App Store Server
   Notifications V2) on renewal, expiry, refund and auto-renew changes. Same
   verification, same update. This is what keeps Premium alive when the app
   is not opened; the URL is set in App Store Connect.

Verification (``verify_jws``): the JWS header carries an ``x5c`` chain
(leaf, intermediate, root). The chain must end at the bundled Apple Root CA
G3 (``AppleRootCA-G3.cer``, fingerprint pinned below), every certificate must
be inside its validity period, the leaf and intermediate must carry Apple's
App Store marker extensions, and the leaf key must have produced the ES256
signature. No call to Apple is needed.

Configuration: ``APPLE_BUNDLE_ID`` (also turns on Sign in with Apple) and
optional ``APPLE_IAP_PRODUCT_IDS`` (comma-separated; defaults to
``<bundle id>.premium.monthly`` and ``.premium.yearly``).

Both the Sandbox and Production environments are accepted: TestFlight and App
Review purchase in Sandbox against the production server. Transactions signed
locally by Xcode's StoreKit testing do not chain to Apple's root and are
rejected, so purchases can only be tested end to end with a sandbox account.

A user with a running Stripe subscription cannot attach an App Store one
(409 ``already_premium``); the app hides the purchase buttons for Premium
users, so this only guards against paying twice.
"""

from __future__ import annotations

import base64
import hashlib
import logging
import os
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Optional

import jwt
from cryptography import x509
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from . import apple_auth, users
from .billing import _ACTIVE_STATUSES, _record_event
from .db import now_iso
from .sessions import require_user

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/billing/apple", tags=["accounts"])

_ROOT_PATH = Path(__file__).with_name("AppleRootCA-G3.cer")
# SHA-256 of the DER file, as published on apple.com/certificateauthority.
_ROOT_SHA256 = "63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179"

# Marker extensions Apple puts on App Store signing certificates.
_LEAF_OID = x509.ObjectIdentifier("1.2.840.113635.100.6.11.1")
_INTERMEDIATE_OID = x509.ObjectIdentifier("1.2.840.113635.100.6.2.1")

_root_cert: Optional[x509.Certificate] = None


def is_configured() -> bool:
    return apple_auth.bundle_id() is not None


def product_ids() -> set[str]:
    raw = os.environ.get("APPLE_IAP_PRODUCT_IDS", "").strip()
    if raw:
        return {p.strip() for p in raw.split(",") if p.strip()}
    bundle = apple_auth.bundle_id()
    if not bundle:
        return set()
    return {f"{bundle}.premium.monthly", f"{bundle}.premium.yearly"}


# ── JWS verification ─────────────────────────────────────────────────────


def _root() -> x509.Certificate:
    """The pinned Apple Root CA G3. Tests replace this with their own root."""
    global _root_cert
    if _root_cert is None:
        der = _ROOT_PATH.read_bytes()
        if hashlib.sha256(der).hexdigest() != _ROOT_SHA256:
            raise RuntimeError("AppleRootCA-G3.cer does not match the pinned hash")
        _root_cert = x509.load_der_x509_certificate(der)
    return _root_cert


def _signed_by(cert: x509.Certificate, issuer: x509.Certificate) -> bool:
    algorithm = cert.signature_hash_algorithm
    if algorithm is None:
        return False
    try:
        issuer.public_key().verify(  # type: ignore[union-attr,call-arg]
            cert.signature,
            cert.tbs_certificate_bytes,
            ec.ECDSA(algorithm),  # type: ignore[arg-type]
        )
    except (InvalidSignature, TypeError, ValueError):
        return False
    return True


def _has_extension(cert: x509.Certificate, oid: x509.ObjectIdentifier) -> bool:
    try:
        cert.extensions.get_extension_for_oid(oid)
    except x509.ExtensionNotFound:
        return False
    return True


def verify_jws(token: str) -> dict[str, Any]:
    """Return the payload of an App Store-signed JWS.

    Raises ``ValueError`` when the certificate chain or signature is not
    Apple's.
    """
    try:
        header = jwt.get_unverified_header(token)
        chain = [
            x509.load_der_x509_certificate(base64.b64decode(c))
            for c in header.get("x5c") or []
        ]
    except (jwt.PyJWTError, ValueError, TypeError) as exc:
        raise ValueError(f"malformed JWS: {exc}") from exc
    if header.get("alg") != "ES256" or len(chain) != 3:
        raise ValueError("unexpected JWS header")
    leaf, intermediate, _sent_root = chain

    root = _root()
    now = datetime.now(timezone.utc)
    for cert in (leaf, intermediate, root):
        if not cert.not_valid_before_utc <= now <= cert.not_valid_after_utc:
            raise ValueError("certificate outside its validity period")
    # The root the token sent is ignored; only the pinned one is trusted.
    if not _signed_by(intermediate, root) or not _signed_by(leaf, intermediate):
        raise ValueError("certificate chain does not lead to Apple's root")
    if not _has_extension(leaf, _LEAF_OID) or not _has_extension(
        intermediate, _INTERMEDIATE_OID
    ):
        raise ValueError("certificate is not an App Store signing certificate")
    try:
        return jwt.decode(
            token,
            leaf.public_key(),  # type: ignore[arg-type]
            algorithms=["ES256"],
            options={"verify_aud": False, "verify_exp": False, "verify_iat": False},
        )
    except jwt.PyJWTError as exc:
        raise ValueError(f"bad signature: {exc}") from exc


# ── entitlement ──────────────────────────────────────────────────────────


def _ms_to_iso(value: Any) -> Optional[str]:
    try:
        ms = int(value)
    except (TypeError, ValueError):
        return None
    return datetime.fromtimestamp(ms / 1000, tz=timezone.utc).isoformat(
        timespec="seconds"
    )


def _check_transaction(tx: dict[str, Any]) -> str:
    """Validate that the transaction is one of our subscriptions and return
    its ``originalTransactionId``."""
    if tx.get("bundleId") != apple_auth.bundle_id():
        raise ValueError("transaction is for another app")
    if tx.get("productId") not in product_ids():
        raise ValueError("unknown product")
    original_id = str(tx.get("originalTransactionId") or "")
    if not original_id:
        raise ValueError("missing originalTransactionId")
    return original_id


def _is_running(tx: dict[str, Any]) -> bool:
    expires = _ms_to_iso(tx.get("expiresDate"))
    return tx.get("revocationDate") is None and bool(expires) and expires > now_iso()


def apply_transaction(
    user: dict[str, Any],
    tx: dict[str, Any],
    renewal: Optional[dict[str, Any]] = None,
) -> None:
    """Write the user's Premium state from a verified transaction (and, from a
    server notification, its renewal info)."""
    original_id = _check_transaction(tx)
    revoked = tx.get("revocationDate") is not None
    expires = _ms_to_iso(tx.get("expiresDate"))
    if renewal:
        # Billing grace period: Apple is retrying the charge, keep access.
        grace = _ms_to_iso(renewal.get("gracePeriodExpiresDate"))
        if grace and (not expires or grace > expires):
            expires = grace
    if revoked or not expires:
        premium_until, status = now_iso(), "canceled"
    else:
        premium_until = expires
        status = "active" if expires > now_iso() else "expired"

    # The app replays older renewals of the same subscription on launch; they
    # must not shorten a later period already recorded.
    same_subscription = user.get("apple_original_transaction_id") == original_id
    current = user.get("premium_until")
    if same_subscription and not revoked and current and premium_until < current:
        return

    cancel: Optional[bool] = None
    if renewal and renewal.get("autoRenewStatus") is not None:
        cancel = int(renewal["autoRenewStatus"]) == 0
    elif not same_subscription:
        cancel = False
    users.update_billing(
        user["id"],
        apple_original_transaction_id=original_id,
        billing_provider="apple",
        subscription_status=status,
        premium_until=premium_until,
        cancel_at_period_end=cancel,
    )


class TransactionBody(BaseModel):
    signed_transaction: str = Field(max_length=16384)


@router.post("/transaction")
def apple_transaction(
    body: TransactionBody, user: dict[str, Any] = Depends(require_user)
) -> dict[str, Any]:
    if not is_configured():
        raise HTTPException(status_code=503, detail="billing_disabled")
    try:
        tx = verify_jws(body.signed_transaction)
        original_id = _check_transaction(tx)
    except ValueError as exc:
        logger.info("App Store transaction rejected: %s", exc)
        raise HTTPException(status_code=400, detail="apple_transaction_invalid")

    if (
        user.get("billing_provider") != "apple"
        and users.is_premium(user)
        and user.get("subscription_status") in _ACTIVE_STATUSES
    ):
        raise HTTPException(status_code=409, detail="already_premium")
    owner = users.get_user_by_apple_transaction(original_id)
    if owner is not None and owner["id"] != user["id"]:
        # The signed transaction only exists on devices of the Apple Account
        # that pays, so whoever presents a running one may choose the account.
        if users.is_premium(user) or not _is_running(tx):
            raise HTTPException(status_code=409, detail="apple_subscription_in_use")
        users.move_apple_subscription(original_id, user["id"])
        user = users.get_user_by_id(user["id"]) or user

    apply_transaction(user, tx)
    refreshed = users.get_user_by_id(user["id"])
    return {"user": users.public_user(refreshed or user)}


# ── App Store Server Notifications V2 ────────────────────────────────────


class NotificationBody(BaseModel):
    signedPayload: str = Field(max_length=65536)


@router.post("/notifications")
def apple_notifications(body: NotificationBody) -> dict[str, Any]:
    if not is_configured():
        raise HTTPException(status_code=503, detail="billing_disabled")
    try:
        payload = verify_jws(body.signedPayload)
        data = payload.get("data") or {}
        signed_tx = data.get("signedTransactionInfo")
        # Notifications without a transaction (TEST, summaries) are just acked.
        tx = verify_jws(signed_tx) if signed_tx else None
        signed_renewal = data.get("signedRenewalInfo")
        renewal = verify_jws(signed_renewal) if signed_renewal else None
    except ValueError as exc:
        logger.info("App Store notification rejected: %s", exc)
        raise HTTPException(status_code=400, detail="invalid_signature")

    event_id = str(payload.get("notificationUUID") or "")
    event_type = f"apple.{payload.get('notificationType') or 'unknown'}"
    if event_id and not _record_event(event_id, event_type):
        return {"received": True, "duplicate": True}
    if tx is None:
        return {"received": True}
    try:
        original_id = _check_transaction(tx)
    except ValueError as exc:
        logger.info("App Store notification ignored: %s", exc)
        return {"received": True}
    user = users.get_user_by_apple_transaction(original_id)
    if user is None:
        # Bought but not yet delivered by the app (signed out, crash). The app
        # resubmits unfinished transactions on its next launch, which binds
        # the subscription to a user through /transaction.
        logger.warning("App Store subscription %s has no matching user", original_id)
        return {"received": True}
    apply_transaction(user, tx, renewal)
    return {"received": True}
