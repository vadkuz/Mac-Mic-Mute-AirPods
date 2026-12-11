#!/bin/zsh
# Creates a local self-signed code-signing identity in a dedicated keychain.
# A stable identity keeps macOS TCC permissions (microphone) across rebuilds;
# ad-hoc signatures change on every build and macOS asks again.
set -euo pipefail

KEYCHAIN="${SIGN_KEYCHAIN:-$HOME/Library/Keychains/macmicmute-signing.keychain-db}"
PASS="${SIGN_KEYCHAIN_PASS:-macmicmute}"
IDENTITY="Mac-Mic-Mute-AirPods Dev"

# No -v: a self-signed identity is reported as untrusted, and -v would hide it,
# making the script mint a duplicate certificate on every run.
if security find-identity -p codesigning "$KEYCHAIN" 2>/dev/null | grep -q "$IDENTITY"; then
  echo "Signing identity already exists in $KEYCHAIN"
  exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/openssl.cnf" <<'EOF'
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = Mac-Mic-Mute-AirPods Dev
[ ext ]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
subjectKeyIdentifier = hash
EOF

openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -config "$TMP/openssl.cnf" >/dev/null 2>&1
# -legacy: macOS `security import` cannot read OpenSSL 3 PBES2/AES blobs.
openssl pkcs12 -export -legacy -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
  -out "$TMP/id.p12" -passout pass:macmicmute >/dev/null 2>&1

if [ ! -f "$KEYCHAIN" ]; then
  security create-keychain -p "$PASS" "$KEYCHAIN"
fi
security set-keychain-settings -lut 21600 "$KEYCHAIN"
security unlock-keychain -p "$PASS" "$KEYCHAIN"
security import "$TMP/id.p12" -k "$KEYCHAIN" -P macmicmute \
  -T /usr/bin/codesign -T /usr/bin/security >/dev/null
security set-key-partition-list -S apple-tool:,apple: -s -k "$PASS" "$KEYCHAIN" >/dev/null

# Rebuild the user search list without duplicates. Reading it back and
# splitting on newlines keeps paths with spaces intact.
typeset -a existing
existing=("${(@f)$(security list-keychains -d user | sed -e 's/^[[:space:]]*//' -e 's/^"//' -e 's/"$//')}")
existing=(${existing:#})
if (( ${existing[(Ie)$KEYCHAIN]} == 0 )); then
  security list-keychains -d user -s "$KEYCHAIN" "${existing[@]}"
fi

echo "Created signing identity '$IDENTITY' in $KEYCHAIN"
