#!/usr/bin/env bash
set -euo pipefail

if [ -z "${HALO_SIGNING_CERT:-}" ] || [ -z "${HALO_SIGNING_CERT_PASSWORD:-}" ]; then
    echo "No signing certificate configured; the build will be ad-hoc signed."
    exit 0
fi

WORK_DIR="${RUNNER_TEMP:-$(mktemp -d)}"
KEYCHAIN="$WORK_DIR/halo-signing.keychain-db"
KEYCHAIN_PASSWORD="$(uuidgen)"
CERT_FILE="$WORK_DIR/halo-signing.p12"

echo "$HALO_SIGNING_CERT" | base64 --decode > "$CERT_FILE"
security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security set-keychain-settings -lut 21600 "$KEYCHAIN"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security import "$CERT_FILE" -k "$KEYCHAIN" -P "$HALO_SIGNING_CERT_PASSWORD" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN" > /dev/null
security list-keychains -d user -s "$KEYCHAIN" $(security list-keychains -d user | tr -d '"')
rm -f "$CERT_FILE"

IDENTITY="$(security find-identity -p codesigning "$KEYCHAIN" | awk '/\)/ {print $2; exit}')"
if [ -z "$IDENTITY" ]; then
    echo "::error::The signing certificate was imported but no code-signing identity was found."
    exit 1
fi

echo "SIGN_IDENTITY=$IDENTITY" >> "$GITHUB_ENV"
echo "Signing with identity $IDENTITY"
