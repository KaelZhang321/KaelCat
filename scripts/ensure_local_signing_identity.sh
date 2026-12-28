#!/usr/bin/env bash
# Ensures a stable self-signed code-signing identity exists in the user's login keychain.
# Unlike ad-hoc signing (whose cdhash changes on every build), a fixed certificate keeps
# the designated requirement stable, so macOS TCC permissions (Input Monitoring / Accessibility)
# survive rebuilds and app updates after a one-time grant.
set -euo pipefail

# Keep the existing certificate CN "PawCursor Local Signing" as default: reusing this exact certificate
# preserves certificate root hash H"fd83..." in the designated requirement (TCC permissions stay valid).
IDENTITY_NAME="${KAELCAT_SIGN_NAME:-${PAWCURSOR_SIGN_NAME:-PawCursor Local Signing}}"

if security find-certificate -c "$IDENTITY_NAME" >/dev/null 2>&1; then
  exit 0
fi

TMP_DIR="$(mktemp -d /tmp/kaelcat-sign.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT

cat > "$TMP_DIR/cert.cnf" << 'EOF'
[ req ]
distinguished_name = dn
x509_extensions = v3
prompt = no

[ dn ]
CN = PawCursor Local Signing
O = PawCursor Local

[ v3 ]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
subjectKeyIdentifier = hash
EOF

openssl req -x509 -newkey rsa:2048 -sha256 -nodes -days 3650 \
  -config "$TMP_DIR/cert.cnf" \
  -keyout "$TMP_DIR/key.pem" -out "$TMP_DIR/cert.pem" 2>/dev/null

PASS="pawcursor-local-p12"
openssl pkcs12 -export -out "$TMP_DIR/identity.p12" \
  -inkey "$TMP_DIR/key.pem" -in "$TMP_DIR/cert.pem" \
  -legacy -name "$IDENTITY_NAME" -passout "pass:$PASS" 2>/dev/null

# -T grants codesign/security access without interactive keychain ACL prompts.
security import "$TMP_DIR/identity.p12" \
  -k "$HOME/Library/Keychains/login.keychain-db" \
  -P "$PASS" -T /usr/bin/codesign -T /usr/bin/security -T /usr/bin/codesign_allocate

# Also allow Apple signing tools in partition list when permitted (non-fatal if keychain locked).
security set-key-partition-list -S apple-tool:,apple: -s "$IDENTITY_NAME" >/dev/null 2>&1 || true

if ! security find-certificate -c "$IDENTITY_NAME" >/dev/null 2>&1; then
  echo "Warning: failed to import code-signing certificate $IDENTITY_NAME" >&2
  exit 1
fi
