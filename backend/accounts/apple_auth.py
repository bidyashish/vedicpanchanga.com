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

Not done here: revoking the Apple refresh token when the account is deleted
(App Review guideline 5.1.1(v)). That needs a Sign in with Apple private key
and the authorization-code exchange, see ``ios/README.md``.
"""

from __future__ import annotations

import os
from typing import Any, Optional

import jwt

ISSUER = "https://appleid.apple.com"
JWKS_URL = "https://appleid.apple.com/auth/keys"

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
