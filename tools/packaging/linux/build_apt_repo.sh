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
# The new indices are built and signed in a staging directory and only then
# swapped in, so a failure (e.g. the key is missing) leaves the published
# repository as it was; an interrupted swap puts the previous indices back. The key must be usable without a passphrase prompt
# (a dedicated signing key; see website/develop/release.md).
#
# Serve <repo-dir> with any static web server; see the handbook
# (website/install/linux.md) for the client setup.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/common.sh"

repo="$1"; key="$2"; shift 2
if [[ $# -eq 0 ]]; then echo "no .deb given" >&2; exit 1; fi
for tool in apt-ftparchive gpg dpkg-deb; do
  command -v "$tool" >/dev/null || { echo "$tool missing (apt-utils, gnupg)" >&2; exit 1; }
done

mkdir -p "$repo/pool/main/m/$PKG_NAME"
# A published file never changes: the old indices still list its checksum.
# Adding the identical file again is fine, a different one under the same
# name is refused (build a new version instead).
# All files are checked before the first one is copied, against the pool
# and against each other (two inputs with the same name must be identical).
declare -A seen=()
for deb in "$@"; do
  name="$(basename "$deb")"
  target="$repo/pool/main/m/$PKG_NAME/$name"
  if [[ -e "$target" ]] && ! cmp -s "$deb" "$target"; then
    echo "$target exists with different content – refusing to replace it" >&2
    exit 1
  fi
  if [[ -n "${seen[$name]:-}" ]] && ! cmp -s "$deb" "${seen[$name]}"; then
    echo "$deb and ${seen[$name]} share a name but differ – refusing both" >&2
    exit 1
  fi
  seen[$name]="$deb"
done
for deb in "$@"; do
  target="$repo/pool/main/m/$PKG_NAME/$(basename "$deb")"
  [[ -e "$target" ]] || cp "$deb" "$target"
done

cd "$repo"
stage="$(mktemp -d "$PWD/.dists.XXXXXX")"
# On any exit (also TERM/INT) the published tree is put back if the swap
# below was interrupted, and the staging directory is removed.
restore() {
  if [[ ! -d dists && -d dists.old ]]; then mv dists.old dists; fi
  rm -rf "$stage"
}
trap restore EXIT
trap 'exit 143' TERM INT HUP
archs="$(for d in pool/main/m/"$PKG_NAME"/*.deb; do dpkg-deb -f "$d" Architecture; done | sort -u)"
for a in $archs; do
  dir="$stage/stable/main/binary-$a"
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
  release "$stage/stable" > "$stage/Release"
mv "$stage/Release" "$stage/stable/Release"

gpg --batch --yes --pinentry-mode error --local-user "$key" \
  --clearsign -o "$stage/stable/InRelease" "$stage/stable/Release"
gpg --batch --yes --pinentry-mode error --local-user "$key" \
  -abs -o "$stage/stable/Release.gpg" "$stage/stable/Release"
gpg --batch --yes --export "$key" > "$stage/keyring.gpg"

# Everything generated and signed: publish. The new tree is completed in
# the staging directory first; the swap itself is two renames, and if it is
# interrupted between them the EXIT trap moves the previous tree back.
mkdir "$stage/dists"
mv "$stage/stable" "$stage/dists/stable"
# A leftover dists.old without dists is the last good tree (a run killed
# mid-swap): keep it.
if [[ ! -d dists && -d dists.old ]]; then mv dists.old dists; fi
rm -rf dists.old
if [[ -d dists ]]; then mv dists dists.old; fi
mv "$stage/dists" dists
mv "$stage/keyring.gpg" mydex-archive-keyring.gpg
rm -rf dists.old
echo "$repo"
