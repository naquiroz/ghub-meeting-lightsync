# AGENTS.md

## Source layout

- `macos/Main.swift` contains desktop meeting detection, the menu bar app, and G HUB profile switching.
- `macos/ChatHuddle.swift` detects active huddles in the Google Chat Safari web app.
- `macos/ControlWindow.swift` contains the native SwiftUI control window.
- `macos/BrowserBridge.swift` receives meeting signals on loopback. `macos/BrowserPairing.swift` stores the release build’s pairing code on first use.
- `extension/meeting.js` detects joined calls, and `extension/bridge.js` forwards their status from the browser service worker.
- `app/` contains the Next.js landing page and privacy notice.
- `scripts/package-extension.sh` builds the unpaired Chrome Web Store package.
- `scripts/build.sh` builds and signs the app and creates a paired extension for local development.
- `scripts/make-dmg.sh` builds a universal disk image with an unpaired extension. The workflow in `.github/workflows/release-dmg.yml` publishes it from `main`. Keep generated files in `.build/` and `dist/`.

## Behavior to preserve

- Opening a meeting site or reaching its pre-join screen should leave G HUB in its previous state. Muting or changing the foreground app during a call should preserve the meeting profile.
- Keep the meeting profile active until every detected call ends. Preserve the previous profile and automatic switching mode when pausing, quitting, or recovering from an interrupted switch.
- Keep the browser bridge bound to loopback. Require a Chrome extension origin and the local pairing token, and limit signals to the supported service identifiers.
- Keep meeting titles, participant names, meeting URLs, local paths, and pairing tokens out of the repository and logs.

## Verification

Run `./scripts/build.sh` on macOS. Run `./scripts/make-dmg.sh` for release packaging changes. Use the app menu's profile-switch test for changes to G HUB integration. For detector changes, check pre-join, joined while muted, and leave behavior on the affected service. Check overlap and restoration when changing how the app tracks active calls.

Run `npm ci` and `npm run build` for site changes. Test separately installed browser packages by pairing from the popup.
