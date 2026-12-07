#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
root="$PWD"
build="$root/.build"
dist="$root/dist"
mkdir -p "$build/module-cache" "$dist"

stage="$(mktemp -d "$build/package.XXXXXX")"
trap 'rm -rf "$stage"' EXIT

app="$stage/G HUB Meetings.app"
ext="$stage/Extension"
mkdir -p "$app/Contents/MacOS" "$ext"
cp macos/Info.plist "$app/Contents/Info.plist"
cp extension/{bridge.js,manifest.json,meeting.js} "$ext/"

token="$(/usr/bin/openssl rand -hex 24)"
(
  umask 077
  printf 'let buildBridgeToken = "%s"\n' "$token" > "$stage/BuildConfig.swift"
  printf 'const BRIDGE_PROTOCOL = "ghub-meetings-%s";\n' "$token" > "$ext/build-config.js"
)

target="$(uname -m)-apple-macosx14.0"
/usr/bin/xcrun swiftc -parse-as-library -O -target "$target" \
  -module-cache-path "$build/module-cache" \
  macos/Main.swift macos/BrowserBridge.swift "$stage/BuildConfig.swift" \
  -o "$app/Contents/MacOS/GHubMeetings"

/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
/usr/bin/ditto "$app" "$dist/G HUB Meetings.app"
/usr/bin/ditto "$ext" "$dist/Extension"

printf 'Built %s and %s\n' "$dist/G HUB Meetings.app" "$dist/Extension"
