#!/usr/bin/env bash
# Checks a finished DMG (issue #20):
#
#   tools/packaging/macos/verify_dmg.sh <dmg> signed|unsigned
#
# Always: the DMG mounts, holds myDex.app and an Applications link, the app
# installs by copying, starts after the DMG is ejected and is still running
# after a few seconds; after replacing it with the same DMG (as an update
# does) it starts again with its personal data still there.
# "signed": additionally codesign --verify and Gatekeeper (spctl) on the
# DMG and on the installed app, and a stapled notarization ticket.
set -euo pipefail
dmg="$1"; mode="$2"
fail() { echo "FAILED: $*" >&2; exit 1; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
log="$tmp/smoke.log"

mnt="$(mktemp -d)"
hdiutil attach -nobrowse -readonly -mountpoint "$mnt" "$dmg" >/dev/null
[[ -d "$mnt/myDex.app" ]] || fail "myDex.app missing in DMG"
[[ "$(readlink "$mnt/Applications")" == "/Applications" ]] || fail "Applications link missing"

dest="${INSTALL_DIR:-/Applications}"
rm -rf "$dest/myDex.app"
ditto "$mnt/myDex.app" "$dest/myDex.app"
hdiutil detach "$mnt" >/dev/null

app="$dest/myDex.app"
if [[ "$mode" == signed ]]; then
  codesign --verify --deep --strict --verbose=2 "$dmg"
  codesign --verify --deep --strict --verbose=2 "$app"
  spctl --assess --type open --context context:primary-signature --verbose "$dmg"
  spctl --assess --type execute --verbose "$app"
  xcrun stapler validate "$dmg"
else
  # Unsigned test builds: still must not be damaged; Gatekeeper asks on
  # first launch on real Macs (documented in the handbook).
  codesign --verify --deep --verbose=2 "$app" 2>/dev/null || echo "note: app is ad-hoc/unsigned"
fi

exe="$app/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")"
container="$HOME/Library/Containers/io.github.josunlp.mydexApp"
start_app() {
  "$exe" >"$log" 2>&1 &
  local pid=$!
  sleep 15
  kill -0 "$pid" 2>/dev/null || { cat "$log"; fail "app exited early ($1)"; }
  kill "$pid"; wait "$pid" 2>/dev/null || true
}
start_app "first start"

# Replace the installed app (as an update would) and check the data stays.
# Sandboxed app: Application Support inside its container.
data="$container/Data/Library/Application Support/io.github.josunlp.mydexApp/mydex"
[[ -d "$data" ]] || fail "no data folder at $data – the app did not get far"
echo 'keep me' > "$data/upgrade-marker.txt"
mnt="$(mktemp -d)"
hdiutil attach -nobrowse -readonly -mountpoint "$mnt" "$dmg" >/dev/null
rm -rf "$app"
ditto "$mnt/myDex.app" "$app"
hdiutil detach "$mnt" >/dev/null
before="$(cd "$data" && find . -type f | sort)"
start_app "after replacing the app"
grep -q 'keep me' "$data/upgrade-marker.txt" || fail "personal data lost when replacing the app"
after="$(cd "$data" && find . -type f | sort)"
missing="$(comm -23 <(echo "$before") <(echo "$after"))"
[[ -z "$missing" ]] || fail "files of the profile gone after replacing the app: $missing"

echo "OK: $dmg ($mode) installs, starts after eject, starts again with its data after replace."
