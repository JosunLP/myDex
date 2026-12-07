#!/usr/bin/env bash
# Acceptance test for the .deb and the APT repository (issue #19). Run as
# root on a disposable machine (CI runner or container):
#
#   tools/packaging/linux/test_apt_upgrade.sh <bundle-dir> <version>
#
# 1. builds the .deb for <version> and for the next patch version,
# 2. serves version N from a signed local repository (Signed-By),
# 3. installs it with APT, checks the menu entry, and starts it offline as a
#    test user, which creates that user's real profile; a marker is added,
# 4. publishes N+1, checks that `apt update` finds it and that
#    `apt install --only-upgrade mydex` installs it; the user starts it again
#    and the profile with the marker is still there,
# 5. removes and purges the package; the user's profile stays.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/common.sh"

bundle="$1"; version="$2"
check_version "$version"
IFS=. read -r major minor patch <<< "$version"
next="$major.$minor.$((patch + 1))"
arch="$(dpkg --print-architecture)"

work="$(mktemp -d)"
export GNUPGHOME="$work/gnupg"
mkdir -m 700 "$GNUPGHOME"
list=/etc/apt/sources.list.d/mydex-test.sources
keyring=/etc/apt/keyrings/mydex-test.gpg
user=mydex-apt-test
cleanup() {
  rm -f "$list" "$keyring"
  rm -rf "$work"
  if id "$user" >/dev/null 2>&1; then userdel -r "$user" 2>/dev/null || true; fi
}
trap cleanup EXIT

step() { printf '\n== %s\n' "$*"; }
fail() { echo "FAILED: $*" >&2; exit 1; }

step "Packages $version and $next"
"$here/build_deb.sh" "$bundle" "$version" "$arch" "$work/n"
"$here/build_deb.sh" "$bundle" "$next" "$arch" "$work/n1"

step "Signing key (test only)"
gpg --batch --pinentry-mode loopback --passphrase '' \
  --quick-gen-key 'myDex test repository <test@invalid>' ed25519 sign never
key="$(gpg --list-keys --with-colons | awk -F: '/^fpr/ {print $10; exit}')"

step "Repository with $version"
"$here/build_apt_repo.sh" "$work/repo" "$key" "$work/n/"*.deb
install -d -m 0755 /etc/apt/keyrings
cp "$work/repo/mydex-archive-keyring.gpg" "$keyring"
cat > "$list" <<SRC
Types: deb
URIs: file://$work/repo
Suites: stable
Components: main
Signed-By: $keyring
SRC
chmod -R a+rX "$work"
apt-get update -o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=/etc/apt/sources.list.d

step "Install"
DEBIAN_FRONTEND=noninteractive apt-get install -y "$PKG_NAME"
[[ "$(dpkg-query -W -f='${Version}' "$PKG_NAME")" == "$version" ]] || fail "version after install"
command -v "$PKG_NAME" >/dev/null || fail "command $PKG_NAME missing"
entries="$(grep -l "^Exec=$PKG_NAME\$" /usr/share/applications/*.desktop | wc -l)"
[[ "$entries" == 1 ]] || fail "expected one menu entry, found $entries"
if command -v desktop-file-validate >/dev/null; then
  desktop-file-validate "/usr/share/applications/$APP_ID.desktop"
fi

step "Start as a user (offline), personal data"
id "$user" >/dev/null 2>&1 || useradd --create-home --shell /bin/bash "$user"
uhome="$(getent passwd "$user" | cut -d: -f6)"
data_home="$uhome/.local/share/$APP_ID"
# The checkout may not be readable for other users (e.g. /home/runner):
# give the test user its own copy of the smoke script.
install -m 0755 "$here/smoke_run.sh" "$work/smoke_run.sh"
chmod a+x "$work"
start_as_user() {
  runuser -u "$user" -- env SMOKE_HOME="$uhome" "$work/smoke_run.sh" "$(command -v "$PKG_NAME")" 12
}
start_as_user
[[ -d "$data_home" ]] || fail "the app did not create $data_home"
runuser -u "$user" -- sh -c "echo 'keep me' > '$data_home/upgrade-marker.txt'"
before="$(cd "$data_home" && find . -type f | sort)"

step "Repository with $next"
"$here/build_apt_repo.sh" "$work/repo" "$key" "$work/n1/"*.deb
apt-get update -o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=/etc/apt/sources.list.d
apt list --upgradable 2>/dev/null | grep -q "^$PKG_NAME/.* $next " || fail "apt update did not find $next"

step "Upgrade"
DEBIAN_FRONTEND=noninteractive apt-get install -y --only-upgrade "$PKG_NAME"
[[ "$(dpkg-query -W -f='${Version}' "$PKG_NAME")" == "$next" ]] || fail "version after upgrade"
start_as_user
grep -q 'keep me' "$data_home/upgrade-marker.txt" || fail "personal data lost on upgrade"
after="$(cd "$data_home" && find . -type f | sort)"
missing="$(comm -23 <(echo "$before") <(echo "$after"))"
[[ -z "$missing" ]] || fail "files of the profile gone after upgrade: $missing"
entries="$(grep -l "^Exec=$PKG_NAME\$" /usr/share/applications/*.desktop | wc -l)"
[[ "$entries" == 1 ]] || fail "expected one menu entry after upgrade, found $entries"

step "Remove and purge"
DEBIAN_FRONTEND=noninteractive apt-get purge -y "$PKG_NAME"
[[ ! -e "/opt/$PKG_NAME" ]] || fail "/opt/$PKG_NAME left behind"
[[ ! -e "/usr/share/applications/$APP_ID.desktop" ]] || fail "menu entry left behind"
grep -q 'keep me' "$data_home/upgrade-marker.txt" || fail "personal data removed by purge"

echo
echo "OK: install, apt update, --only-upgrade, data kept, clean removal."
