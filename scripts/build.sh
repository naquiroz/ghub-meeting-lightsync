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
cp -R extension/. "$ext/"

case "${1:-}" in
  "")
    architectures=("$(uname -m)")
    token="$(/usr/bin/openssl rand -hex 24)"
    (
      umask 077
      printf 'let buildBridgeToken: String? = "%s"\n' "$token" > "$stage/BuildConfig.swift"
      printf 'const BRIDGE_PROTOCOL = "ghub-meetings-%s";\n' "$token" > "$ext/build-config.js"
    )
    ;;
  --release)
    architectures=(arm64 x86_64)
    printf 'let buildBridgeToken: String? = nil\n' > "$stage/BuildConfig.swift"
    ;;
  *)
    printf 'Usage: %s [--release]\n' "$0" >&2
    exit 2
    ;;
esac

slices=()
for arch in "${architectures[@]}"; do
  slice="$stage/GHubMeetings-$arch"
  /usr/bin/xcrun swiftc -parse-as-library -O -target "$arch-apple-macosx14.0" \
    -module-cache-path "$build/module-cache" \
    macos/Main.swift macos/BrowserBridge.swift macos/BrowserPairing.swift \
    macos/ChatHuddle.swift macos/ControlWindow.swift "$stage/BuildConfig.swift" -o "$slice"
  slices+=("$slice")
done

executable="$app/Contents/MacOS/GHubMeetings"
if [ "${#slices[@]}" -eq 1 ]; then
  mv "${slices[0]}" "$executable"
else
  /usr/bin/xcrun lipo -create "${slices[@]}" -output "$executable"
  actual_architectures="$(/usr/bin/xcrun lipo -archs "$executable")"
  if [[ " $actual_architectures " != *" arm64 "* || " $actual_architectures " != *" x86_64 "* ]]; then
    printf 'Expected a universal executable. Found: %s\n' "$actual_architectures" >&2
    exit 1
  fi
fi

/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
/usr/bin/ditto "$app" "$dist/G HUB Meetings.app"
/usr/bin/ditto "$ext" "$dist/Extension"

printf 'Built %s and %s\n' "$dist/G HUB Meetings.app" "$dist/Extension"
