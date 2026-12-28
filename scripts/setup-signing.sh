#!/bin/zsh
# Creates a local self-signed code-signing identity in a dedicated keychain.
# A stable identity keeps macOS TCC permissions (microphone) across rebuilds;
# ad-hoc signatures change on every build and macOS asks again.
#
# The keychain password is never hardcoded or committed: pass it once via
# SIGN_KEYCHAIN_PASS, or let the script generate a random one. Either way it is
# stored in a 0600 file next to the keychain so build.sh can unlock it.
# (`security` itself only accepts the password as a command-line argument, so
# it is briefly visible in this machine's process list while the script runs;
# the old fixed default, which was public in the repository, is gone.)
set -euo pipefail

KEYCHAIN="${SIGN_KEYCHAIN:-$HOME/Library/Keychains/macmicmute-signing.keychain-db}"
PASS_FILE="${SIGN_KEYCHAIN_PASS_FILE:-$HOME/Library/Keychains/macmicmute-signing.password}"
IDENTITY="Mac-Mic-Mute-AirPods Dev"

store_pass() {
  (umask 077 && printf '%s' "$PASS" > "$PASS_FILE")
  chmod 600 "$PASS_FILE"
}

PASS="${SIGN_KEYCHAIN_PASS:-}"
if [[ -n "$PASS" ]]; then
  store_pass
elif [[ -f "$PASS_FILE" ]]; then
  PASS="$(cat "$PASS_FILE")"
fi

# No -v: a self-signed identity is reported as untrusted, and -v would hide it,
# making the script mint a duplicate certificate on every run.
if security find-identity -p codesigning "$KEYCHAIN" 2>/dev/null | grep -q "$IDENTITY"; then
  if [[ -z "$PASS" && -t 0 ]]; then
    read -s "PASS?Enter the existing signing keychain password: "
    echo
    store_pass
  fi
  echo "Signing identity already exists in $KEYCHAIN"
  exit 0
fi

if [[ -z "$PASS" ]]; then
  # LibreSSL's `openssl rand` has no -hex flag; fall back to hex-encoding
  # random bytes with od. Same output shape either way (48 hex chars).
  PASS="$(openssl rand -hex 24 2>/dev/null || od -An -tx1 -N24 /dev/urandom | tr -d ' \n')"
  store_pass
  echo "Generated a new signing keychain password (stored in $PASS_FILE, mode 0600)"
fi
export MACMICMUTE_SIGN_PASS="$PASS"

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
# -passout env: keeps the PKCS#12 password out of argv.
openssl pkcs12 -export -legacy -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
  -out "$TMP/id.p12" -passout env:MACMICMUTE_SIGN_PASS >/dev/null 2>&1

if [ ! -f "$KEYCHAIN" ]; then
  security create-keychain -p "$PASS" "$KEYCHAIN"
fi
security set-keychain-settings -lut 21600 "$KEYCHAIN"
security unlock-keychain -p "$PASS" "$KEYCHAIN"
security import "$TMP/id.p12" -k "$KEYCHAIN" -P "$PASS" \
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
