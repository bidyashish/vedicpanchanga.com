# Vedic Panchanga for iOS

Native SwiftUI client for vedicpanchanga.com. It does no astronomy of its own:
every screen calls the same `/api/*` endpoints as the website, so the two
always agree.

- iOS 26 or later, Swift 6, SwiftUI only, no third-party packages.
- Five tabs: Panchang, Calendar, Kundali, Festivals, More (Muhurta, Transits,
  Frequency, the seven Learn articles, Account, language, theme).
- All 15 languages of the website (generated from the web sources), RTL for
  Arabic, Persian and Hebrew, in-app language picker.
- Accounts: email + password, Google, Sign in with Apple, saved charts.
  Premium through an App Store subscription (StoreKit 2).

## Run it

```bash
make dev                      # backend on 127.0.0.1:8001 (from the repo root)
open ios/VedicPanchanga.xcodeproj
```

Pick an iPhone simulator and Run. A Debug build talks to
`http://127.0.0.1:8001`; a Release build talks to `https://vedicpanchanga.com`.

```bash
make ios-build                # xcodebuild for the simulator
make ios-test                 # unit tests (model decoding, dasha maths)
make ios-i18n                 # regenerate translations after a web locale change
```

`IOS_SIMULATOR="iPhone 18 Pro"` overrides the simulator name.

## Credentials

Nothing secret is in the repository. Copy `Config/Secrets.example.xcconfig` to
`Config/Secrets.xcconfig` (gitignored) and fill in what you need:

| Setting | What it is | Without it |
| --- | --- | --- |
| `API_KEY` | One of the server's `API_KEYS`, issued for the app. Sent as `X-API-Key`. | Production answers 401. A local backend with no `API_KEYS` works. |
| `GOOGLE_IOS_CLIENT_ID` + `GOOGLE_REVERSED_CLIENT_ID` | "iOS" OAuth client id from Google Cloud Console (same project as the web client). | The Google button is hidden. |
| `DEVELOPMENT_TEAM` | Apple developer team id. | Simulator only. |

The API key ships inside the app binary, so treat it as an identifier that can
be rotated, not as a secret: it separates the app's traffic from anonymous
scraping and can be revoked on the server without touching the website.

## Server setup for the app

In `backend/.env.local` on the server (see `backend/.env.example`):

```
API_KEYS=<existing keys>,<new key for the app>
APPLE_BUNDLE_ID=com.vedicpanchanga.app
GOOGLE_CLIENT_IDS=<the iOS OAuth client id>
APPLE_TEAM_ID=<team id>
APPLE_KEY_ID=<id of a Sign in with Apple key>
APPLE_PRIVATE_KEY="<its .p8 file on one line, \n for line breaks>"
```

The last three revoke the user's Apple authorization when they delete their
account (App Review guideline 5.1.1(v)). Without them deletion still works but
skips that step, so set them before submitting for review.

`APPLE_BUNDLE_ID` turns on `POST /api/auth/apple` and
`POST /api/billing/apple/*`; `GET /api/auth/config` then reports `apple: true`
and `apple_billing: true` and the app shows the matching buttons. The
website's Apple button is separate (`APPLE_SERVICES_ID`, see
`backend/.env.example`).

## App Store Connect checklist

Not done yet, and nothing below can be tested without an Apple developer
account:

1. Register the bundle id `com.vedicpanchanga.app` with the **Sign in with
   Apple** capability (the entitlement file is already in `Config/`).
2. Create one subscription group with two auto-renewable subscriptions:
   `com.vedicpanchanga.app.premium.monthly` and `.premium.yearly`. The prices
   in `Config/Premium.storekit` (1.99 / 14.99) are placeholders for local
   StoreKit testing only; the real prices are whatever App Store Connect says.
3. Set the **App Store Server Notifications** URL (Version 2, production and
   sandbox) to `https://vedicpanchanga.com/api/billing/apple/notifications`.
4. Test a purchase with a sandbox account on a device. Purchases made with
   Xcode's local StoreKit configuration are signed by Xcode, not Apple, so the
   server rejects them (`apple_transaction_invalid`); that is expected.

## How Premium works here

The website sells Premium through Stripe; Apple requires in-app purchase
inside an app. Both write the same `premium_until` on the user row, so Premium
bought in either place removes ads in both.

- The app posts the StoreKit transaction (a JWS signed by Apple) to
  `POST /api/billing/apple/transaction`. The server checks the certificate
  chain against the bundled Apple Root CA G3 and binds the subscription to the
  signed-in user. It belongs to one account at a time: "Restore purchases" in
  another, non-Premium account moves it there and the first goes back to Free.
- Apple's server notifications keep it current (renewal, expiry, refund).
- A user with a running Stripe plan cannot also buy in the app (409
  `already_premium`); the app hides the purchase buttons for Premium users.

## Ads

Not shown yet. `AdSlot` (`Core/Design/Components.swift`) is already placed
where the website has its two units (mid-page on Panchang, end of each main
screen) and renders nothing while `AdSlot.enabled` is false, and never for
Premium users. Adding an ad SDK means filling in that one view. Follow the
website's rule: few, unobtrusive units, no new placements without asking.

## Layout

```
ios/
  Config/                 xcconfig build settings, Info.plist, entitlements, StoreKit test file
  scripts/gen-i18n.mjs    web locales / articles / festival themes -> Resources/i18n/*.json
  VedicPanchanga/
    App/                  app entry, tab bar, AppRouter (tab + deep links)
    Core/                 Networking (APIClient), Models, I18n, Auth, Location, Design, Support
    Features/<Name>/      one folder per screen group
    Resources/            generated i18n JSON + app-strings.json (strings only the app has)
  VedicPanchangaTests/    Swift Testing; Fixtures/ are captured API responses
```

The Xcode project uses file-system-synchronized groups: a file added under
`VedicPanchanga/` or `VedicPanchangaTests/` is part of the target without
editing the project file.

Translations: `Resources/i18n/` is generated, never edit it. Add a UI string to
the web locale files (all 15) and run `make ios-i18n`. Strings that exist only
in the app go in `Resources/app-strings.json`, also in all 15 languages.

Test fixtures were captured from a local backend for New Delhi
(`curl 'http://127.0.0.1:8001/api/get-panchang?...' > Fixtures/panchang.json`).
Re-capture one when its endpoint gains fields the app starts using.

## Known gaps

- Deleting an account cannot cancel an App Store subscription (only the user
  can, in Settings); the account screen links to subscription management.
- Not ported from the website: the auspicious-hours heatmap, editing a saved
  chart in place (it can be opened, saved again or deleted) and the search
  landing pages.
- Muhurta reasons and cautions are English text from the backend, as on the web.
- Not verified on a device: audio output of the Frequency screen, Google and
  Apple sign-in, purchases.
