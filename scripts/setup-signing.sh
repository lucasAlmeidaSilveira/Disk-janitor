#!/bin/bash
# Run once per Mac. Creates the local certificate build-app.sh signs with: macOS ties the permissions it grants
# (Full Disk Access, Finder automation) to the app's signature, and an ad-hoc signature changes on every build.
set -euo pipefail

name="Disk Janitor Local Signing"
keychain="$HOME/Library/Keychains/login.keychain-db"
# LibreSSL from macOS writes PKCS#12 bundles that `security import` can read (OpenSSL 3 needs -legacy)
openssl=/usr/bin/openssl

if ! security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
  key="$("$openssl" genrsa 2048 2>/dev/null)"
  cert="$("$openssl" req -new -x509 -days 7300 -key <(printf '%s\n' "$key") -subj "/CN=$name" \
    -addext "basicConstraints=critical,CA:false" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=critical,codeSigning")"
  # `security import` can't read a pipe, so the bundle touches disk, encrypted with a password that is never stored
  bundle="$(mktemp)"
  password="$("$openssl" rand -hex 16)"
  "$openssl" pkcs12 -export -name "$name" -inkey <(printf '%s\n' "$key") -in <(printf '%s\n' "$cert") \
    -passout "pass:$password" -out "$bundle"
  security import "$bundle" -f pkcs12 -P "$password" -k "$keychain" -T /usr/bin/codesign >/dev/null
  : > "$bundle"
  echo "certificado \"$name\" criado nas Chaves de login"
fi

# codesign ignores identities macOS doesn't trust; changing trust settings asks for your password
if ! security find-identity -v -p codesigning "$keychain" | grep -q "\"$name\""; then
  certificate="$(mktemp)"
  security find-certificate -c "$name" -p "$keychain" > "$certificate"
  security add-trusted-cert -r trustRoot -p codeSign -k "$keychain" "$certificate"
fi

# The first signature asks whether codesign may use the key; "Sempre Permitir" keeps later builds silent
probe="$(mktemp)"
cp /usr/bin/true "$probe"
codesign --force --sign "$name" "$probe"
echo "pronto: scripts/build-app.sh assina com \"$name\""
