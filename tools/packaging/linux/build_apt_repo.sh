#!/usr/bin/env bash
# Builds (or refreshes) a signed APT repository from .deb files.
#
#   tools/packaging/linux/build_apt_repo.sh <repo-dir> <gpg-key-id> <deb>...
#
# The .debs are added to <repo-dir>/pool; packages already there stay, so
# older versions remain installable. Then the indices for the suite
# "stable", component "main" are regenerated and signed (InRelease and
# Release.gpg). The public key is exported as
# <repo-dir>/mydex-archive-keyring.gpg for `Signed-By`.
#
# Serve <repo-dir> with any static web server; see the handbook
# (docs/handbook/install/linux.md) for the client setup.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/common.sh"

repo="$1"; key="$2"; shift 2
if [[ $# -eq 0 ]]; then echo "no .deb given" >&2; exit 1; fi
for tool in apt-ftparchive gpg dpkg-deb; do
  command -v "$tool" >/dev/null || { echo "$tool missing (apt-utils, gnupg)" >&2; exit 1; }
done

mkdir -p "$repo/pool/main/m/$PKG_NAME"
for deb in "$@"; do
  cp "$deb" "$repo/pool/main/m/$PKG_NAME/"
done

cd "$repo"
rm -rf dists
archs="$(for d in pool/main/m/"$PKG_NAME"/*.deb; do dpkg-deb -f "$d" Architecture; done | sort -u)"
for a in $archs; do
  dir="dists/stable/main/binary-$a"
  mkdir -p "$dir"
  apt-ftparchive --arch "$a" packages pool > "$dir/Packages"
  gzip -9n < "$dir/Packages" > "$dir/Packages.gz"
done

apt-ftparchive \
  -o APT::FTPArchive::Release::Origin=myDex \
  -o APT::FTPArchive::Release::Label=myDex \
  -o APT::FTPArchive::Release::Suite=stable \
  -o APT::FTPArchive::Release::Codename=stable \
  -o APT::FTPArchive::Release::Components=main \
  -o "APT::FTPArchive::Release::Architectures=$(echo $archs)" \
  -o "APT::FTPArchive::Release::Description=myDex (private releases)" \
  release dists/stable > dists/stable/Release

rm -f dists/stable/InRelease dists/stable/Release.gpg
gpg --batch --yes --local-user "$key" --clearsign -o dists/stable/InRelease dists/stable/Release
gpg --batch --yes --local-user "$key" -abs -o dists/stable/Release.gpg dists/stable/Release
gpg --batch --yes --export "$key" > mydex-archive-keyring.gpg
echo "$repo"
