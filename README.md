# G HUB Meeting Lightsync

A macOS menu bar app that switches Logitech G HUB to your **Meetings** profile when you join a call. When the last call ends, it restores the previous profile and G HUB's automatic profile-switching setting. You can mute yourself or switch apps during the meeting.

| Service | Detection |
| --- | --- |
| Google Meet | Browser extension |
| Google Chat huddles | Safari web app with Accessibility, or Chromium with the browser extension |
| Zoom | Browser extension or Zoom Workplace for macOS |
| Microsoft Teams | Browser extension or Teams for macOS |

## Install from GitHub

Download [G-HUB-Meetings.dmg](https://github.com/naquiroz/ghub-meeting-lightsync/releases/latest/download/G-HUB-Meetings.dmg) from GitHub Releases. Open it, drag the app to Applications, and follow the included installation instructions for the browser extension. The app supports Apple silicon and Intel on macOS 14 or later. Release builds use an ad-hoc signature and are not notarized.

Every push to `main` builds a disk image and publishes a release tagged with the pushed commit. The app generates a pairing code on first use and keeps it on your Mac. Paste it into the extension popup to pair the two.

## Build and install

You need macOS 14 or later, Xcode Command Line Tools, and Logitech G HUB with one profile named **Meetings**.

1. Run `./scripts/build.sh` from the repository root. It creates `dist/G HUB Meetings.app` and `dist/Extension`.
2. Open **G HUB Meetings.app** in Finder. The control window opens on first launch. Use the camera menu’s **Open Control Window** command to bring it back. Keep Logitech G HUB running and use one copy of the menu bar app at a time.
3. Open `dia://extensions`, `chrome://extensions`, or `edge://extensions` in the browser profile you use for meetings. Enable **Developer mode**, choose **Load unpacked**, and select `dist/Extension`.
4. For desktop Zoom or the Google Chat app added to the Dock from Safari, open **System Settings → Privacy & Security → Accessibility** and enable **G HUB Meetings**. This also gives the Teams desktop detector access to meeting controls. Teams can also report an active call through macOS power management.
5. To start at login, turn on **Open at login** in the control window.

The unpacked extension from the same build pairs automatically. To pair an extension installed separately, click **Copy pairing code** in the Mac app, then paste it into the extension popup and select **Connect to Mac app**. After rebuilding, quit and reopen the Mac app and reload or reconnect the extension. macOS may ask you to renew the Accessibility grant for the newly signed app.

## Verify it works

Choose **Test profile** in the control window. G HUB should activate **Meetings** for about ten seconds, then restore your previous settings. To check automatic detection, join a test call muted, check the camera menu, and wait a few seconds after leaving. Turn off **Automatic switching** to pause the automation.

## How it works

The extension checks for active call controls on the supported meeting sites. It tells the app on `127.0.0.1` which service is in a call. The macOS detector uses Accessibility for Zoom meeting windows, huddle controls in the Google Chat Safari web app, and Teams call controls. It also checks for a Teams power assertion. The app uses G HUB's local service to change profiles.

The browser sends the service name and connection status locally. The automation depends on the meeting apps' controls and G HUB's internal local protocol, which can change after updates.


## Website and Chrome package

Run `npm ci` and `npm run dev` to preview the Next.js site. Run `npm run build` to check the production build.

Run `./scripts/package-extension.sh` to build the Chrome Web Store ZIP in `dist/`. It starts unpaired, so it works with the pairing code from any local Mac build.
