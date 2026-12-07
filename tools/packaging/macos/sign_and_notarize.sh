#!/usr/bin/env bash
# Signs myDex.app (hardened runtime), builds the DMG, signs, notarizes and
# staples it, then verifies signature and Gatekeeper on the finished DMG.
#
#   tools/packaging/macos/sign_and_notarize.sh <myDex.app> <version> <out-dir>
#
# Needs, as environment variables (GitHub secrets in the release workflow):
#   MACOS_CERTIFICATE_P12_BASE64  Developer ID Application certificate (.p12, Base64)
#   MACOS_CERTIFICATE_PASSWORD    its password
#   MACOS_SIGNING_IDENTITY        e.g. "Developer ID Application: Name (TEAMID)"
#   APPLE_ID, APPLE_TEAM_ID, APPLE_APP_PASSWORD   for notarytool
#
# All of them or none: with some missing the script fails instead of
# producing something that looks signed. Without any, use build_dmg.sh with
# the suffix "-unsigned".
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="${1%/}"; version="$2"; out="$3"

vars=(MACOS_CERTIFICATE_P12_BASE64 MACOS_CERTIFICATE_PASSWORD MACOS_SIGNING_IDENTITY
      APPLE_ID APPLE_TEAM_ID APPLE_APP_PASSWORD)
missing=()
for v in "${vars[@]}"; do [[ -n "${!v:-}" ]] || missing+=("$v"); done
if (( ${#missing[@]} > 0 )); then
  echo "::error::Signing secrets missing: ${missing[*]}" >&2
  exit 1
fi

work="$(mktemp -d)"
keychain="$work/signing.keychain-db"
kc_pass="$(uuidgen)"
cleanup() {
  security delete-keychain "$keychain" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

echo "$MACOS_CERTIFICATE_P12_BASE64" | base64 --decode > "$work/cert.p12"
security create-keychain -p "$kc_pass" "$keychain"
security set-keychain-settings -lut 3600 "$keychain"
security unlock-keychain -p "$kc_pass" "$keychain"
security import "$work/cert.p12" -k "$keychain" -P "$MACOS_CERTIFICATE_PASSWORD" \
  -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple: -s -k "$kc_pass" "$keychain" >/dev/null
security list-keychains -d user -s "$keychain" $(security list-keychains -d user | tr -d '"')

entitlements="$here/../../../apps/pokedex/macos/Runner/Release.entitlements"
codesign --force --deep --options runtime --timestamp \
  --entitlements "$entitlements" --keychain "$keychain" \
  --sign "$MACOS_SIGNING_IDENTITY" "$app"
codesign --verify --deep --strict --verbose=2 "$app"

dmg="$("$here/build_dmg.sh" "$app" "$version" "$out")"
codesign --force --timestamp --keychain "$keychain" --sign "$MACOS_SIGNING_IDENTITY" "$dmg"

xcrun notarytool submit "$dmg" --apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" \
  --password "$APPLE_APP_PASSWORD" --wait --timeout 30m
xcrun stapler staple "$dmg"

"$here/verify_dmg.sh" "$dmg" signed
echo "$dmg"
