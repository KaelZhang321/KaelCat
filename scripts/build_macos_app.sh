#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> 1. Building KaelCat (arm64 native Swift release)..."
swift build -c release

BIN="$ROOT_DIR/.build/release/KaelCat"
APP="$ROOT_DIR/build/KaelCat.app"
rm -rf "$ROOT_DIR/build/PawCursor.app" # clean up pre-rename bundle output

echo "==> 2. Assembling macOS bundle at $APP..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp -f "$BIN" "$APP/Contents/MacOS/KaelCat"
cp -R "$ROOT_DIR/Resources/assets" "$APP/Contents/Resources/"
cp -R "$ROOT_DIR/Resources/sounds" "$APP/Contents/Resources/"
cp -f "$ROOT_DIR/LICENSE" "$ROOT_DIR/NOTICE.txt" "$ROOT_DIR/EULA.txt" "$APP/Contents/Resources/"

echo "==> 3. Generating AppIcon.icns from cat1.png..."
ICONSET="$ROOT_DIR/build/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
SRC_PNG="$ROOT_DIR/Resources/assets/cat1.png"
for sz in 16 32 64 128 256 512; do
  sips -z "$sz" "$sz" "$SRC_PNG" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null 2>&1
  sz2=$((sz * 2))
  sips -z "$sz2" "$sz2" "$SRC_PNG" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null 2>&1
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

echo "==> 4. Writing Info.plist..."
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>KaelCat</string>
  <key>CFBundleDisplayName</key>
  <string>KaelCat</string>
  <key>CFBundleIdentifier</key>
  <string>com.pawcursor.macos</string>
  <key>CFBundleVersion</key>
  <string>1.3</string>
  <key>CFBundleShortVersionString</key>
  <string>1.3</string>
  <key>CFBundleExecutable</key>
  <string>KaelCat</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
</dict>
</plist>
PLIST

# Bundle ID stays com.pawcursor.macos and cert CN stays "PawCursor Local Signing" intentionally:
# the designated requirement stays byte-identical so Input Monitoring TCC grants survive the rename.
echo "==> 5. Code signing KaelCat.app with stable local identity..."
SIGN_IDENTITY="${KAELCAT_SIGN_IDENTITY:-${PAWCURSOR_SIGN_IDENTITY:-PawCursor Local Signing}}"
if [ "${KAELCAT_ADHOC:-${PAWCURSOR_ADHOC:-0}}" != "1" ]; then
  if "$ROOT_DIR/scripts/ensure_local_signing_identity.sh" && \
     codesign --force --deep --timestamp=none --sign "$SIGN_IDENTITY" "$APP"; then
    echo "Signed with fixed identity: $SIGN_IDENTITY"
  else
    echo "WARNING: fixed identity unavailable; falling back to ad-hoc signing."
    codesign --force --deep --sign - "$APP"
  fi
else
  codesign --force --deep --sign - "$APP"
fi
codesign --verify --deep --strict "$APP"
codesign -d -r- "$APP" 2>&1 | grep "designated" || true

echo "Built runnable macOS app successfully:"
echo "  $APP"
du -sh "$APP"
