#!/usr/bin/env bash
# Build a commercial Universal 2 (arm64 + x86_64) KaelCat release signed with an Apple
# Developer ID certificate, notarized by Apple's Notary service, and stapled.
#
# This script NEVER modifies or replaces your local developer identity ("PawCursor Local
# Signing") and NEVER clobbers build/KaelCat.app or the GitHub Release packages in dist/.
#
# Usage:
#   DEVELOPER_ID_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
#     ./scripts/package_notarized_release.sh 1.3
#
# Credentials (choose ONE method; NOTARY_KEYCHAIN_PROFILE is recommended):
#   Method A — Keychain profile (one-time setup, password never typed in scripts):
#     xcrun notarytool store-credentials KaelCat-Notary \
#       --apple-id "you@example.com" --team-id "TEAMID"   # prompts securely for app-specific password
#     NOTARY_KEYCHAIN_PROFILE defaults to "KaelCat-Notary".
#
#   Method B — Environment variables (app-specific password):
#     APPLE_ID="you@example.com" APPLE_TEAM_ID="TEAMID" APPLE_APP_SPECIFIC_PASSWORD="xxxx-xxxx-xxxx-xxxx"
#
#   Method C — App Store Connect API key:
#     ASC_KEY_PATH="/path/AuthKey_ABC123.p8" ASC_KEY_ID="ABC123..." ASC_ISSUER_ID="uuid..."
#
# Options:
#   --build-only   Compile Universal 2 + Hardened Runtime + sign DMG, but skip Apple notary
#                  submission and stapling (output is NOT for public distribution).
#   --help, -h     Show this help.
#
# Safety testing hook for this script itself (never for distribution):
#   KAELCAT_TEST_LOCAL_IDENTITY=1 --build-only uses the local self-signed identity and writes
#   ONLY into dist/notarized-local-test/ so local self-signed bundles are never mixed with
#   sellable Developer ID artifacts.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

print_help() {
  awk 'NR==1{next} /^set -euo pipefail$/{exit} {print}' "$0"
}

VERSION="1.3"
BUILD_ONLY=0
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) print_help; exit 0 ;;
    --build-only) BUILD_ONLY=1; shift ;;
    -*) echo "Unknown option: $1" >&2; exit 2 ;;
    *) VERSION="$1"; shift ;;
  esac
done

if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
  echo "ERROR: invalid version '$VERSION' (expected X.Y or X.Y.Z)" >&2
  exit 2
fi

LOCAL_TEST=0
if [ "${KAELCAT_TEST_LOCAL_IDENTITY:-0}" = "1" ]; then
  LOCAL_TEST=1
  if [ "$BUILD_ONLY" != "1" ]; then
    echo "ERROR: KAELCAT_TEST_LOCAL_IDENTITY=1 is only allowed with --build-only." >&2
    exit 2
  fi
fi

# Resolve Developer ID identity.
IDENTITY="${DEVELOPER_ID_IDENTITY:-}"
if [ "$LOCAL_TEST" = "1" ]; then
  IDENTITY="PawCursor Local Signing"
fi

if [ -z "$IDENTITY" ]; then
  MATCHES="$(security find-identity -v -p codesigning | grep "Developer ID Application:" || true)"
  COUNT="$(printf '%s\n' "$MATCHES" | sed '/^$/d' | wc -l | tr -d ' ')"
  if [ "$COUNT" = "1" ]; then
    # Strip leading index and surrounding quotes from `security` output line.
    IDENTITY="$(printf '%s\n' "$MATCHES" | sed -E 's/^[[:space:]]*[0-9]+\) "([^"]+)".*/\1/')"
    echo "Auto-detected single Developer ID identity: $IDENTITY"
  else
    cat >&2 <<'EOF'
ERROR: Could not auto-select a single "Developer ID Application:" certificate.

Before running this script you must:
  1. Enroll in the paid Apple Developer Program (US$99/year) with an Individual or Organization account.
  2. Create a "Developer ID Application" certificate in Xcode (Settings -> Accounts -> Manage Certificates)
     or at https://developer.apple.com/account/resources/certificates/add.
  3. Confirm it is installed by running: security find-identity -v -p codesigning
  4. Pass it explicitly if multiple exist, e.g.:
     DEVELOPER_ID_IDENTITY="Developer ID Application: Jane Zhang (ABCDE12345)" ./scripts/package_notarized_release.sh 1.3

For a local Universal 2 pipeline test without a paid Apple account, run:
  KAELCAT_TEST_LOCAL_IDENTITY=1 ./scripts/package_notarized_release.sh 1.3 --build-only
EOF
    exit 1
  fi
fi

if [ "$LOCAL_TEST" != "1" ] && [[ "$IDENTITY" != "Developer ID Application:"* ]]; then
  echo "ERROR: DEVELOPER_ID_IDENTITY must start with 'Developer ID Application: ' (got: $IDENTITY)." >&2
  exit 1
fi

if [ "$LOCAL_TEST" != "1" ]; then
  if ! security find-identity -v -p codesigning | grep -F "$IDENTITY" >/dev/null; then
    echo "ERROR: signing identity not found in keychain: $IDENTITY" >&2
    exit 1
  fi
fi

# Assemble notarytool credentials arguments (empty when BUILD_ONLY=1 or LOCAL_TEST=1).
NOTARY_ARGS=()
if [ "$BUILD_ONLY" != "1" ]; then
  xcrun --find notarytool >/dev/null
  if [ -n "${ASC_KEY_PATH:-}" ]; then
    if [ -z "${ASC_KEY_ID:-}" ] || [ -z "${ASC_ISSUER_ID:-}" ] || [ ! -f "$ASC_KEY_PATH" ]; then
      echo "ERROR: ASC_KEY_PATH, ASC_KEY_ID, and ASC_ISSUER_ID must all be set and the .p8 key file must exist." >&2
      exit 2
    fi
    NOTARY_ARGS=(--key "$ASC_KEY_PATH" --key-id "$ASC_KEY_ID" --issuer "$ASC_ISSUER_ID")
  elif [ -n "${APPLE_ID:-}" ]; then
    if [ -z "${APPLE_TEAM_ID:-}" ]; then
      echo "ERROR: APPLE_TEAM_ID is required when using APPLE_ID." >&2
      exit 2
    fi
    NOTARY_ARGS=(--apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID")
    if [ -n "${APPLE_APP_SPECIFIC_PASSWORD:-}" ]; then
      NOTARY_ARGS+=(--password "$APPLE_APP_SPECIFIC_PASSWORD")
    fi
  else
    PROFILE="${NOTARY_KEYCHAIN_PROFILE:-KaelCat-Notary}"
    NOTARY_ARGS=(--keychain-profile "$PROFILE")
  fi

  echo "==> 0. Preflight check of Apple Notary credentials (network)..."
  if ! xcrun notarytool history "${NOTARY_ARGS[@]}" --output-format json >/dev/null 2>&1; then
    cat >&2 <<EOF
ERROR: Apple Notary credential check failed with: ${NOTARY_ARGS[*]}

If you are using the recommended keychain profile ("${NOTARY_KEYCHAIN_PROFILE:-KaelCat-Notary}"), create it once with:
  xcrun notarytool store-credentials ${NOTARY_KEYCHAIN_PROFILE:-KaelCat-Notary} \\
    --apple-id "YOUR_APPLE_ID_EMAIL" --team-id "YOUR_TEAM_ID"
It will prompt you securely for an App-Specific Password (generate at https://appleid.apple.com -> Sign-In and Security -> App-Specific Passwords).
EOF
    exit 1
  fi
  echo "Notary credentials verified OK."
fi

# Work inside dedicated directories; keep local dev build and GitHub dist/ untouched.
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/kaelcat-notary-build.XXXXXX")"
cleanup() { rm -rf "$WORK_DIR"; }
trap cleanup EXIT

APP="$WORK_DIR/KaelCat.app"

if [ "$LOCAL_TEST" = "1" ]; then
  DIST_DIR="$ROOT_DIR/dist/notarized-local-test"
else
  DIST_DIR="${KAELCAT_NOTARY_DIST_DIR:-$ROOT_DIR/dist/notarized}"
fi

echo "==> 1. Building Universal 2 (arm64 + x86_64) signed app bundle..."
TS_VAL=1
if [ "$LOCAL_TEST" = "1" ]; then TS_VAL=0; fi
KAELCAT_ARCHS="arm64 x86_64" \
KAELCAT_VERSION="$VERSION" \
KAELCAT_APP_BUNDLE="$APP" \
KAELCAT_SIGN_IDENTITY="$IDENTITY" \
KAELCAT_HARDENED_RUNTIME=1 \
KAELCAT_TIMESTAMP="$TS_VAL" \
  "$ROOT_DIR/scripts/build_macos_app.sh"

BIN="$APP/Contents/MacOS/KaelCat"

echo "==> 2. Verifying architecture slices, Hardened Runtime, and bundle contents..."
if ! python3 - "$BIN" <<'PY'
import subprocess, sys
archs = subprocess.check_output(["lipo", "-archs", sys.argv[1]], text=True).split()
if not {"arm64", "x86_64"}.issubset(set(archs)):
    sys.exit(f"missing universal slices: got {archs}")
PY
then
  echo "ERROR: universal binary does not contain both arm64 and x86_64 slices." >&2
  exit 1
fi
lipo -info "$BIN"

# Verify each architecture slice retains macOS 13.0 minimum deployment target (not host SDK 27.x).
for arch in arm64 x86_64; do
  lipo -thin "$arch" "$BIN" -output "$WORK_DIR/KaelCat-$arch"
  MINOS="$(vtool -show-build "$WORK_DIR/KaelCat-$arch" 2>/dev/null | awk '/minos/{print $2; exit}')"
  echo "Slice $arch minos=$MINOS"
  if [ "$MINOS" != "13.0" ]; then
    echo "ERROR: slice $arch has unexpected deployment target '$MINOS' (expected 13.0). Pass -target explicitly." >&2
    exit 1
  fi
done

FLAGS_LINE="$(codesign -dvv "$APP" 2>&1 | grep "flags=" || true)"
echo "Codesign flags: $FLAGS_LINE"
if [ "$LOCAL_TEST" != "1" ] && ! printf '%s' "$FLAGS_LINE" | grep -q "runtime"; then
  echo "ERROR: Hardened Runtime flag missing from signature (required for notarization)." >&2
  exit 1
fi

# IOHIDManager hardware keyboard monitoring is blocked under App Sandbox; verify sandbox is off.
ENT="$(codesign -d --entitlements :- "$APP" 2>/dev/null || true)"
if printf '%s' "$ENT" | grep -q "com.apple.security.app-sandbox"; then
  echo "ERROR: App Sandbox entitlement detected. Developer ID direct-distribution builds must not enable App Sandbox (it blocks IOHIDManager)." >&2
  exit 1
fi

for req in LICENSE NOTICE.txt EULA.txt EULA.en.txt PRIVACY_POLICY.en.txt REFUND_POLICY.en.txt; do
  if [ ! -f "$APP/Contents/Resources/$req" ]; then
    echo "ERROR: required bundled resource missing: $req" >&2
    exit 1
  fi
done

echo "==> 3. Running full self-tests on the Universal build..."
"$BIN" --test

notarize_or_die() {
  local archive="$1"
  local label="$2"
  local result_json="$WORK_DIR/notary-${label}.json"
  echo "==> Submitting $label to Apple Notary service (this usually takes 1–10 minutes)..."
  local rc=0
  xcrun notarytool submit "$archive" "${NOTARY_ARGS[@]}" --wait --output-format json >"$result_json" 2>&1 || rc=$?
  cat "$result_json"
  local parsed status sid
  parsed="$(python3 - "$result_json" <<'PY'
import json, sys
p = sys.argv[1]
try:
    text = open(p, encoding='utf-8').read()
    start = text.find('{')
    data = json.loads(text[start:] if start >= 0 else text)
    print(str(data.get('id', '')) + ' ' + str(data.get('status', 'unknown')))
except Exception as e:
    print('unknown unknown')
PY
)"
  status="${parsed##* }"
  sid="${parsed%% *}"
  if [ "$rc" != "0" ] || [ "$status" != "Accepted" ]; then
    echo "ERROR: Notarization failed for $label (status=$status, submission id=$sid)." >&2
    if [ "$sid" != "unknown" ] && [ -n "$sid" ]; then
      echo "---- Apple notarytool log ----" >&2
      xcrun notarytool log "$sid" "${NOTARY_ARGS[@]}" >&2 || true
    fi
    exit 1
  fi
  echo "Notarization Accepted for $label (submission id: $sid)."
}

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"
DMG="$DIST_DIR/KaelCat-${VERSION}-macOS-universal.dmg"
ZIP="$DIST_DIR/KaelCat-${VERSION}-macOS-universal.zip"
STAGE="$WORK_DIR/dmg_stage"
mkdir -p "$STAGE"

if [ "$BUILD_ONLY" != "1" ]; then
  echo "==> 4. Notarizing and stapling KaelCat.app..."
  APP_ZIP="$WORK_DIR/KaelCat-app-for-notary.zip"
  ditto -c -k --keepParent "$APP" "$APP_ZIP"
  notarize_or_die "$APP_ZIP" "app"
  xcrun stapler staple "$APP"
  xcrun stapler validate "$APP"
fi

echo "==> 5. Creating and signing DMG..."
cp -R "$APP" "$STAGE/KaelCat.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "KaelCat ${VERSION}" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
if [ "$LOCAL_TEST" = "1" ]; then
  codesign --force --timestamp=none --sign "$IDENTITY" "$DMG" || true
else
  codesign --force --sign "$IDENTITY" --timestamp "$DMG"
  codesign --verify --verbose "$DMG"
fi

if [ "$BUILD_ONLY" != "1" ]; then
  echo "==> 6. Notarizing and stapling DMG container..."
  notarize_or_die "$DMG" "dmg"
  xcrun stapler staple "$DMG"
  xcrun stapler validate "$DMG"

  echo "==> 7. Gatekeeper assessment (spctl)..."
  spctl -a -vv -t exec "$APP" 2>&1 || spctl -a -vv "$APP"
  spctl -a -vv -t open --context context:primary-signature "$DMG" || true
fi

echo "==> 8. Packaging stapled .app into ZIP and computing SHA256..."
ditto -c -k --keepParent "$APP" "$ZIP"
(
  cd "$DIST_DIR"
  shasum -a 256 "$(basename "$DMG")" "$(basename "$ZIP")" > SHA256SUMS.txt
)

echo ""
if [ "$BUILD_ONLY" = "1" ]; then
  echo "BUILD-ONLY COMPLETE (NOT NOTARIZED — do NOT sell or distribute these files)."
  echo "For sellable packages, run without --build-only using a Developer ID certificate and configured notary profile."
else
  echo "SUCCESS: Notarized & stapled Universal 2 commercial release is ready for Dodo / Waffo / Paddle upload!"
fi
echo "  Output dir: $DIST_DIR"
ls -lh "$DIST_DIR"
cat "$DIST_DIR/SHA256SUMS.txt"
