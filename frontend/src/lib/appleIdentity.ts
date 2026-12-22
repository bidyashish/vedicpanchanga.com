// Sign in with Apple JS loader + popup.
//
// Like the Google loader, Apple's script is only injected when the visitor
// actually presses the Apple button, and only when the backend reports an
// APPLE_SERVICES_ID (`apple_client_id` in /api/auth/config). The popup returns
// an identity token (JWT) that we POST to /api/auth/apple; the backend
// verifies it against Apple's keys, so nothing here is security-relevant.
//
// Apple needs the page's domain and the redirect URI registered on the
// Services ID, and refuses localhost - the button only works on the real site.

const APPLE_SRC =
  "https://appleid.cdn-apple.com/appleauth/static/jsapi/appleid/1/en_US/appleid.auth.js";

interface AppleSignInResponse {
  authorization: { id_token: string; code: string; state?: string };
  // Only present the first time this Apple ID authorizes the site.
  user?: { email?: string; name?: { firstName?: string; lastName?: string } };
}

interface AppleAuthApi {
  init(cfg: {
    clientId: string;
    scope: string;
    redirectURI: string;
    state?: string;
    usePopup: boolean;
  }): void;
  signIn(): Promise<AppleSignInResponse>;
}

declare global {
  interface Window {
    AppleID?: { auth?: AppleAuthApi };
  }
}

let loading: Promise<AppleAuthApi> | null = null;

function loadAppleIdentity(): Promise<AppleAuthApi> {
  if (window.AppleID?.auth) return Promise.resolve(window.AppleID.auth);
  if (loading) return loading;
  loading = new Promise<AppleAuthApi>((resolve, reject) => {
    const s = document.createElement("script");
    s.src = APPLE_SRC;
    s.async = true;
    s.addEventListener(
      "load",
      () => {
        const api = window.AppleID?.auth;
        if (api) resolve(api);
        else reject(new Error("apple identity unavailable"));
      },
      { once: true },
    );
    s.addEventListener(
      "error",
      () => {
        loading = null;
        reject(new Error("apple identity failed to load"));
      },
      { once: true },
    );
    document.head.appendChild(s);
  });
  return loading;
}

export interface AppleCredential {
  identityToken: string;
  /** One-time code the backend trades for the token it revokes on deletion. */
  code: string;
  name?: string;
}

/** Thrown when the visitor closes the popup; callers stay silent on it. */
export class AppleSignInCancelled extends Error {}

export async function signInWithApplePopup(clientId: string): Promise<AppleCredential> {
  const api = await loadAppleIdentity();
  api.init({
    clientId,
    scope: "name email",
    // Must be one of the Return URLs registered on the Services ID. With
    // usePopup the browser never navigates there.
    redirectURI: `${window.location.origin}/account`,
    usePopup: true,
  });
  try {
    const res = await api.signIn();
    const n = res.user?.name;
    const name = [n?.firstName, n?.lastName].filter(Boolean).join(" ");
    const { id_token: identityToken, code: authCode } = res.authorization;
    return { identityToken, code: authCode, name: name || undefined };
  } catch (e) {
    const code = (e as { error?: string } | null)?.error;
    if (code === "popup_closed_by_user" || code === "user_cancelled_authorize") {
      throw new AppleSignInCancelled();
    }
    throw e;
  }
}
