# G HUB Meeting Lightsync

A macOS menu bar app that switches Logitech G HUB to your **Meetings** profile when you join a call. When the last call ends, it restores the previous profile and G HUB's automatic profile-switching setting. You can mute yourself or switch apps during the meeting.

| Service | Detection |
| --- | --- |
| Google Meet | Browser extension |
| Zoom | Browser extension or Zoom Workplace for macOS |
| Microsoft Teams | Browser extension or Teams for macOS |

## Build and install

You need macOS 14 or later, Xcode Command Line Tools, and Logitech G HUB with one profile named **Meetings**.

1. Run `./scripts/build.sh` from the repository root. It creates `dist/G HUB Meetings.app` and `dist/Extension`.
2. Open **G HUB Meetings.app** in Finder. A camera icon appears in the menu bar. Keep Logitech G HUB running and use one copy of the menu bar app at a time.
3. Open `dia://extensions`, `chrome://extensions`, or `edge://extensions` in the browser profile you use for meetings. Enable **Developer mode**, choose **Load unpacked**, and select `dist/Extension`.
4. For desktop Zoom, open **System Settings → Privacy & Security → Accessibility** and enable **G HUB Meetings**. This also gives the Teams desktop detector access to meeting controls. Teams can also report an active call through macOS power management.
5. To start at login, choose **Abrir al iniciar sesión** in the camera menu.

Use the app and extension from the same build. After rebuilding, quit and reopen the app, then reload the extension and refresh any meeting tabs. macOS may ask you to renew the Accessibility grant for the newly signed app.

## Verify it works

Choose **Probar el cambio de perfil** in the camera menu. G HUB should activate **Meetings** for about ten seconds, then restore your previous settings. To check automatic detection, join a test call muted, check the camera menu, and wait a few seconds after leaving. Use **Pausar** to suspend automatic switching.

## How it works

The extension checks for active call controls on the supported meeting sites. It tells the app on `127.0.0.1` which service is in a call. The macOS detector uses Accessibility to recognize the Zoom meeting window and checks for active Teams call controls or a Teams power assertion. The app uses G HUB's local service to change profiles.

The browser sends the service name and connection status locally. The automation depends on the meeting apps' controls and G HUB's internal local protocol, which can change after updates.
