# AGENTS.md

## Source layout

- `macos/Main.swift` contains desktop meeting detection, the menu bar app, and G HUB profile switching.
- `macos/BrowserBridge.swift` receives meeting signals on loopback.
- `extension/meeting.js` detects joined calls, and `extension/bridge.js` forwards their status from the browser service worker.
- `scripts/build.sh` builds and signs the app and pairs it with the unpacked extension. It generates the pairing token locally for each build. Keep generated files in `.build/` and `dist/`.

## Behavior to preserve

- Opening a meeting site or reaching its pre-join screen should leave G HUB in its previous state. Muting or changing the foreground app during a call should preserve the meeting profile.
- Keep the meeting profile active until every detected call ends. Preserve the previous profile and automatic switching mode when pausing, quitting, or recovering from an interrupted switch.
- Keep the browser bridge bound to loopback. Validate the extension origin and pairing token, and limit signals to the supported service identifiers.
- Keep meeting titles, participant names, meeting URLs, local paths, and pairing tokens out of the repository and logs.

## Verification

Run `./scripts/build.sh` on macOS. Use the app menu's profile-switch test for changes to G HUB integration. For detector changes, check pre-join, joined while muted, and leave behavior on the affected service. Check overlap and restoration when changing how the app tracks active calls.
