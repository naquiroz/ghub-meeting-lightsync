#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
root="$PWD"
mkdir -p .build dist
stage="$(mktemp -d "$root/.build/extension.XXXXXX")"
trap 'rm -rf "$stage"' EXIT

cp extension/{build-config.js,bridge.js,meeting.js,popup.css,popup.html,popup.js} "$stage/"
mkdir "$stage/icons"
cp extension/icons/icon-{16,32,48,128}.png "$stage/icons/"
version="$(node -e '
  const fs = require("node:fs");
  const manifest = JSON.parse(fs.readFileSync("extension/manifest.json", "utf8"));
  delete manifest.key;
  fs.writeFileSync(process.argv[1], JSON.stringify(manifest, null, 2) + "\n");
  process.stdout.write(manifest.version);
' "$stage/manifest.json")"

(
  cd "$stage"
  /usr/bin/zip -q -X -r "$stage/package.zip" manifest.json build-config.js bridge.js meeting.js popup.css popup.html popup.js icons
)
mv "$stage/package.zip" "$root/dist/G-HUB-Meetings-$version.zip"
printf 'Packaged %s\n' "$root/dist/G-HUB-Meetings-$version.zip"
