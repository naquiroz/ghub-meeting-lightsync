#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
./scripts/build.sh --release

stage="$(mktemp -d "$PWD/.build/disk-image.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
volume="$stage/volume"
mkdir "$volume"

/usr/bin/ditto 'dist/G HUB Meetings.app' "$volume/G HUB Meetings.app"
/usr/bin/ditto 'dist/Extension' "$volume/Browser Extension"
ln -s /Applications "$volume/Applications"

cat > "$volume/Install.txt" <<'INSTALL'
G HUB Meetings

1. Drag G HUB Meetings to Applications and open it from there.
2. Keep Logitech G HUB running with a profile named Meetings.
3. For browser meetings, copy the Browser Extension folder to your Mac.
   Open your browser's extensions page, enable Developer mode, and use
   Load unpacked to select the copied folder. Open the extension popup,
   then paste the pairing code from the Mac app's control window.
4. For desktop Zoom or huddles in the Google Chat Safari web app, enable
   G HUB Meetings under Privacy & Security → Accessibility in System Settings.

macOS 14 or later. Includes Apple silicon and Intel support.
This build uses an ad-hoc signature and has no Apple notarization.

Help: https://github.com/naquiroz/ghub-meeting-lightsync#install-from-github
INSTALL

image="$stage/G-HUB-Meetings.dmg"
/usr/bin/hdiutil create -srcfolder "$volume" -volname "G HUB Meetings" -format UDZO -fs HFS+ "$image"
/usr/bin/hdiutil verify "$image"
mv "$image" 'dist/G-HUB-Meetings.dmg'
printf 'Built %s\n' "$PWD/dist/G-HUB-Meetings.dmg"
