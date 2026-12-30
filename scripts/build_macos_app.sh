#!/usr/bin/env bash
# Build and sign KaelCat.app.
#
# Default (no env overrides): identical to legacy local developer build:
#   arm64 native build -> build/KaelCat.app -> "PawCursor Local Signing" identity.
#
# Optional environment overrides (used by package_notarized_release.sh):
#   KAELCAT_VERSION          CFBundleShortVersionString / CFBundleVersion (default: 1.3)
#   KAELCAT_ARCHS            Space-separated arch list, e.g. "arm64 x86_64" for Universal 2
#                            (default: native host arch via plain `swift build -c release`)
#   KAELCAT_APP_BUNDLE       Output .app path (default: "$ROOT_DIR/build/KaelCat.app")
#   KAELCAT_SIGN_IDENTITY    Codesign identity (default: PawCursor Local Signing)
#   KAELCAT_HARDENED_RUNTIME 1 to force Hardened Runtime (--options runtime) (auto=1 for Developer ID)
#   KAELCAT_TIMESTAMP        1 for Apple timestamp server, 0 for --timestamp=none (default: 1 for Developer ID, 0 for local)
#   KAELCAT_KEYCHAIN         Optional keychain path passed to codesign --keychain
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${KAELCAT_VERSION:-1.3}"
APP="${KAELCAT_APP_BUNDLE:-$ROOT_DIR/build/KaelCat.app}"
SIGN_IDENTITY="${KAELCAT_SIGN_IDENTITY:-${PAWCURSOR_SIGN_IDENTITY:-PawCursor Local Signing}}"
ARCHS="${KAELCAT_ARCHS:-}"

UNI_TMP=""
cleanup_tmp() {
  if [ -n "$UNI_TMP" ] && [ -d "$UNI_TMP" ]; then
    rm -rf "$UNI_TMP"
  fi
}
trap cleanup_tmp EXIT

if [ "$APP" = "$ROOT_DIR/build/KaelCat.app" ]; then
  echo "==> 0. Cleaning previous local build outputs and caches (keep only latest version)..."
  rm -rf "$ROOT_DIR/build" "$ROOT_DIR/.build" "$ROOT_DIR/.swiftpm/build"
fi

if [ -n "$ARCHS" ]; then
  echo "==> 1. Building KaelCat universal/multi-arch ($ARCHS) release..."
  UNI_TMP="$(mktemp -d "${TMPDIR:-/tmp}/kaelcat-universal.XXXXXX")"
  LIPO_INPUTS=()
  for arch in $ARCHS; do
    swift build -c release --arch "$arch"
    BIN_DIR="$(swift build -c release --arch "$arch" --show-bin-path)"
    if [ ! -f "$BIN_DIR/KaelCat" ]; then
      echo "ERROR: expected binary not found at $BIN_DIR/KaelCat" >&2
      exit 1
    fi
    cp -f "$BIN_DIR/KaelCat" "$UNI_TMP/KaelCat.$arch"
    LIPO_INPUTS+=("$UNI_TMP/KaelCat.$arch")
  done
  lipo -create -output "$UNI_TMP/KaelCat-universal" "${LIPO_INPUTS[@]}"
  BIN="$UNI_TMP/KaelCat-universal"
else
  echo "==> 1. Building KaelCat (native Swift release)..."
  swift build -c release
  BIN="$ROOT_DIR/.build/release/KaelCat"
fi

echo "==> 2. Assembling macOS bundle at $APP..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp -f "$BIN" "$APP/Contents/MacOS/KaelCat"
chmod 755 "$APP/Contents/MacOS/KaelCat"
cp -R "$ROOT_DIR/Resources/assets" "$APP/Contents/Resources/"
cp -R "$ROOT_DIR/Resources/sounds" "$APP/Contents/Resources/"
cp -f "$ROOT_DIR/LICENSE" "$ROOT_DIR/NOTICE.txt" "$ROOT_DIR/EULA.txt" "$APP/Contents/Resources/"
# Bundle full English legal texts as well so international buyers can open them offline.
for extra_doc in EULA.en.txt PRIVACY_POLICY.en.txt REFUND_POLICY.en.txt; do
  if [ -f "$ROOT_DIR/legal/$extra_doc" ]; then
    cp -f "$ROOT_DIR/legal/$extra_doc" "$APP/Contents/Resources/$extra_doc"
  fi
done

echo "==> 3. Generating AppIcon.icns from cat1.png..."
ICONSET="$APP/Contents/Resources/.tmp_AppIcon.iconset"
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
cat > "$APP/Contents/Info.plist" <<PLIST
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
  <string>${VERSION}</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleExecutable</key>
  <string>KaelCat</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleLocalizations</key>
  <array>
    <string>en</string>
    <string>zh-Hans</string>
    <string>zh-Hant</string>
    <string>ja</string>
    <string>ko</string>
  </array>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.entertainment</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
  <key>NSInputMonitoringUsageDescription</key>
  <string>KaelCat senses keyboard activity rhythm (and Return key presses when Return-triggered quips are enabled) to move your companion above your text. It never reads, records, or transmits what you type.</string>
  <key>NSHumanReadableCopyright</key>
  <string>Copyright (c) 2026 KaelCat contributors. Includes MIT-licensed code Copyright (c) 2026 miniongk.</string>
</dict>
</plist>
PLIST
plutil -lint "$APP/Contents/Info.plist" >/dev/null

IS_DEV_ID=0
if [[ "$SIGN_IDENTITY" == "Developer ID Application:"* ]]; then
  IS_DEV_ID=1
fi

TIMESTAMP_OPT="--timestamp=none"
if [ "$IS_DEV_ID" = "1" ] || [ "${KAELCAT_TIMESTAMP:-0}" = "1" ]; then
  TIMESTAMP_OPT="--timestamp"
fi
if [ "${KAELCAT_TIMESTAMP:-1}" = "0" ]; then
  TIMESTAMP_OPT="--timestamp=none"
fi

HARDENED=0
if [ "$IS_DEV_ID" = "1" ] || [ "${KAELCAT_HARDENED_RUNTIME:-0}" = "1" ]; then
  HARDENED=1
fi

KEYCHAIN_ARGS=()
if [ -n "${KAELCAT_KEYCHAIN:-}" ]; then
  KEYCHAIN_ARGS=(--keychain "$KAELCAT_KEYCHAIN")
fi

echo "==> 5. Code signing KaelCat.app ($SIGN_IDENTITY)..."
if [ "$IS_DEV_ID" = "1" ]; then
  # Strict Developer ID path: never fall back to ad-hoc signing.
  SEC_KC=()
  if [ -n "${KAELCAT_KEYCHAIN:-}" ]; then SEC_KC=("$KAELCAT_KEYCHAIN"); fi
  if ! security find-identity -v -p codesigning "${SEC_KC[@]}" 2>/dev/null | grep -F "$SIGN_IDENTITY" >/dev/null; then
    echo "ERROR: Developer ID signing identity not found in keychains: $SIGN_IDENTITY" >&2
    echo "Available identities:" >&2
    security find-identity -v -p codesigning >&2 || true
    exit 1
  fi
  HARDENED_FLAGS=(--options runtime)
  codesign --force "${HARDENED_FLAGS[@]}" "$TIMESTAMP_OPT" --sign "$SIGN_IDENTITY" "${KEYCHAIN_ARGS[@]}" "$APP/Contents/MacOS/KaelCat"
  codesign --force "${HARDENED_FLAGS[@]}" "$TIMESTAMP_OPT" --sign "$SIGN_IDENTITY" "${KEYCHAIN_ARGS[@]}" "$APP"
  echo "Signed with Developer ID (Hardened Runtime=$HARDENED): $SIGN_IDENTITY"
elif [ "${KAELCAT_ADHOC:-${PAWCURSOR_ADHOC:-0}}" != "1" ]; then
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

if [ "${KAELCAT_KEEP_BUILD_CACHE:-0}" != "1" ]; then
  echo "==> 6. Cleaning intermediate local build cache (retaining only the latest bundle)..."
  rm -rf "$ROOT_DIR/.build" "$ROOT_DIR/.swiftpm/build" "$ROOT_DIR/build/.DS_Store"
fi

echo "Built runnable macOS app successfully:"
echo "  $APP"
lipo -archs "$APP/Contents/MacOS/KaelCat" | sed 's/^/Architectures: /'
du -sh "$APP"
