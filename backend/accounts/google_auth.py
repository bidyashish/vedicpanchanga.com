"""Verify Google Identity Services ID tokens.

The browser renders Google's button (``accounts.google.com/gsi/client``) and
receives a signed ID token (JWT). We verify it server-side with
``google-auth``, which checks the RS256 signature against Google's published
certificates (cached), the audience (our ``GOOGLE_CLIENT_ID``), expiry and
issuer. Only verified emails are accepted so an attacker cannot claim an
address they do not control.

Module named ``google_auth`` on purpose: ``google.py`` would shadow the
``google`` namespace package the library lives in.
"""

from __future__ import annotations

import os
from typing import Any, Optional

from google.auth.transport import requests as google_requests
from google.oauth2 import id_token

_ISSUERS = {"accounts.google.com", "https://accounts.google.com"}


def client_id() -> Optional[str]:
    cid = os.environ.get("GOOGLE_CLIENT_ID", "").strip()
    return cid or None


def audiences() -> list[str]:
    """Every client id a token may be issued for: the web client plus the
    comma-separated ``GOOGLE_CLIENT_IDS`` (the iOS app has its own OAuth
    client id, so its tokens carry a different ``aud``)."""
    cid = client_id()
    extra = [
        a.strip()
        for a in os.environ.get("GOOGLE_CLIENT_IDS", "").split(",")
        if a.strip()
    ]
    return ([cid] if cid else []) + [a for a in extra if a != cid]


def enabled() -> bool:
    return client_id() is not None


def verify_credential(credential: str) -> dict[str, Any]:
    """Return the token claims (``sub``, ``email``, ``name``, ``picture``).

    Raises ``ValueError`` on any verification failure.
    """
    cid = client_id()
    if not cid:
        raise ValueError("GOOGLE_CLIENT_ID not configured")
    allowed = audiences()
    info = id_token.verify_oauth2_token(
        credential,
        google_requests.Request(),
        allowed if len(allowed) > 1 else cid,
    )
    if info.get("iss") not in _ISSUERS:
        raise ValueError("wrong issuer")
    if not info.get("email") or not info.get("email_verified"):
        raise ValueError("email not verified")
    return info
