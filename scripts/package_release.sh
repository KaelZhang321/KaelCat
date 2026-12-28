#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-1.3}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

./scripts/build_macos_app.sh
./build/KaelCat.app/Contents/MacOS/KaelCat --test

DIST="$ROOT_DIR/dist"
STAGE="$DIST/dmg_stage"
rm -rf "$DIST"
mkdir -p "$STAGE"

cp -R "$ROOT_DIR/build/KaelCat.app" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

DMG="$DIST/KaelCat-${VERSION}-macOS-arm64.dmg"
ZIP="$DIST/KaelCat-${VERSION}-macOS-arm64.zip"

echo "==> Creating macOS DMG ($DMG)..."
hdiutil create -volname "KaelCat ${VERSION}" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

echo "==> Creating macOS ZIP ($ZIP)..."
ditto -c -k --sequesterRsrc --keepParent "$ROOT_DIR/build/KaelCat.app" "$ZIP"

echo "==> Computing SHA256SUMS.txt..."
(
  cd "$DIST"
  shasum -a 256 "$(basename "$DMG")" "$(basename "$ZIP")" > SHA256SUMS.txt
)

ls -lh "$DIST"
cat "$DIST/SHA256SUMS.txt"
