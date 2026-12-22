#!/bin/bash
# Provision a per-user, Colendar-only development identity once.
set -euo pipefail
umask 077
name="Colendar Local Development (app.colendar.mac)"
keychain="$HOME/Library/Keychains/login.keychain-db"
support="$HOME/Library/Application Support/Colendar"
mkdir -p "$support"
pin="$support/signing-identity.sha1"

lookup() {
    security find-identity -p codesigning "$keychain" |
        awk -v name="\"$name\"" 'index($0,name) && !found {print $2; found=1}'
}

identity=$(lookup)
if [[ -z "$identity" && ! -e "$pin" ]]; then
    temp=$(mktemp -d)
    trap 'rm -r "$temp"' EXIT
    cat > "$temp/cert.conf" <<CONF
[req]
prompt = no
distinguished_name = subject
x509_extensions = extensions
[subject]
CN = $name
[extensions]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
subjectKeyIdentifier = hash
CONF
    /usr/bin/openssl req -new -x509 -newkey rsa:3072 -nodes -days 3650 \
        -config "$temp/cert.conf" -keyout "$temp/key.pem" -out "$temp/cert.pem" 2>"$temp/openssl.log" ||
        { cat "$temp/openssl.log" >&2; exit 1; }
    export COLENDAR_IMPORT_PASS=$(/usr/bin/openssl rand -hex 24)
    /usr/bin/openssl pkcs12 -export -name "$name" -inkey "$temp/key.pem" \
        -in "$temp/cert.pem" -out "$temp/identity.p12" -passout env:COLENDAR_IMPORT_PASS
    security import "$temp/identity.p12" -k "$keychain" -P "$COLENDAR_IMPORT_PASS" -x -T /usr/bin/codesign >&2
    identity=$(lookup)
fi
if [[ ! "$identity" =~ ^[A-F0-9]{40}$ ]]; then
    echo "Colendar signing identity unavailable. Check the login keychain." >&2
    exit 1
fi
if [[ -f "$pin" && "$(<"$pin")" != "$identity" ]]; then
    echo "Colendar signing certificate changed. Build stopped to preserve calendar authorization." >&2
    exit 1
fi
printf '%s\n' "$identity" > "$pin"
printf '%s\n' "$identity"
