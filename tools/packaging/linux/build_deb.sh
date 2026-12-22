#!/usr/bin/env bash
# Builds mydex_<version>_<arch>.deb from a Flutter Linux release bundle.
#
#   tools/packaging/linux/build_deb.sh <bundle-dir> <version> <x64|arm64> <out-dir>
#
# Layout: the bundle in /opt/mydex, the command /usr/bin/mydex, and the
# desktop entry, AppStream metadata and icons from linux/packaging in
# /usr/share. Personal data lives in the user's home
# (~/.local/share/io.github.josunlp.mydex_app) and is never touched by the
# package – not on upgrade, not on removal, not on purge.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/common.sh"

bundle="$(cd "$1" && pwd)"; version="$2"; arch="$(deb_arch "$3")"; out="$4"
check_version "$version"
check_bundle "$bundle"
mkdir -p "$out"
out="$(cd "$out" && pwd)"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
root="$work/root"

install -d "$root/opt/$PKG_NAME" "$root/usr/bin" "$root/DEBIAN"
# Everything but share/, which goes to the system prefix.
(cd "$bundle" && tar --exclude=./share -cf - .) | tar -C "$root/opt/$PKG_NAME" -xf -
ln -s "/opt/$PKG_NAME/$BINARY" "$root/usr/bin/$PKG_NAME"

install -d "$root/usr/share"
cp -r "$bundle/share/." "$root/usr/share/"
desktop="$root/usr/share/applications/$APP_ID.desktop"
sed -i "s|^Exec=.*|Exec=$PKG_NAME|" "$desktop"

install -d "$root/usr/share/doc/$PKG_NAME"
cat > "$root/usr/share/doc/$PKG_NAME/copyright" <<COPY
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: myDex
Source: $HOMEPAGE
Comment: Unofficial fan project. Pokémon and all related names are trademarks
 of their respective owners. Licences of code, data and images per source:
 $HOMEPAGE/tree/main/data/license_inventory

Files: *
Copyright: 2026 The myDex authors
License: Expat
 Permission is hereby granted, free of charge, to any person obtaining a copy
 of this software and associated documentation files (the "Software"), to deal
 in the Software without restriction, including without limitation the rights
 to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 copies of the Software, and to permit persons to whom the Software is
 furnished to do so, subject to the following conditions:
 .
 The above copyright notice and this permission notice shall be included in all
 copies or substantial portions of the Software.
 .
 THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
 SOFTWARE.
Comment: Covers the code written for myDex only. The third-party material
 below keeps its own licence; the full texts are installed in
 /opt/$PKG_NAME/data/flutter_assets/assets/licenses/.

Files: opt/$PKG_NAME/data/flutter_assets/assets/catalog/*
Copyright: 2013-2023 Paul Hallett and PokéAPI contributors
 Nintendo, Game Freak, The Pokémon Company (texts from the games)
License: BSD-3-Clause and other
 Catalog data derived from PokéAPI: BSD-3-Clause. Full licence text:
 pokeapi.txt in the licence directory named above. The texts from the games
 (Pokédex entries, move and ability descriptions) belong to their owners and
 are not licensed by the myDex authors or PokéAPI. Pokémon and Pokémon character names are
 trademarks of Nintendo.

Files: opt/$PKG_NAME/data/flutter_assets/assets/media/*
Copyright: Nintendo, Game Freak, The Pokémon Company
License: other
 Pokémon images from PokeAPI/sprites; not licensed by the myDex authors.
 Terms of use: sprites.txt in the licence directory named above.

Files: opt/$PKG_NAME/data/flutter_assets/assets/fonts/*
Copyright: 2020 The Plus Jakarta Sans Project Authors
 2020 The JetBrains Mono Project Authors
License: OFL-1.1
 SIL Open Font License 1.1. Full texts: plus_jakarta_sans.txt and
 jetbrains_mono.txt in the licence directory named above.
COPY

# Permissions as Debian expects them.
find "$root" -type d -exec chmod 0755 {} +
find "$root" -type f -exec chmod 0644 {} +
chmod 0755 "$root/opt/$PKG_NAME/$BINARY"
find "$root/opt/$PKG_NAME/lib" -name '*.so*' -exec chmod 0644 {} +

# Runtime libraries from the ELF files (falls back to a known list).
depends=""
if command -v dpkg-shlibdeps >/dev/null; then
  mkdir -p "$work/debian"
  printf 'Source: %s\n\nPackage: %s\nArchitecture: any\n' "$PKG_NAME" "$PKG_NAME" > "$work/debian/control"
  mapfile -t elves < <(find "$root/opt/$PKG_NAME" -type f \( -name '*.so*' -o -name "$BINARY" \))
  depends="$(cd "$work" && dpkg-shlibdeps -O --ignore-missing-info \
    -l"$root/opt/$PKG_NAME/lib" "${elves[@]}" | sed -n 's/^shlibs:Depends=//p')" ||
    { echo "dpkg-shlibdeps failed; using the fallback dependency list" >&2; depends=""; }
fi
if [[ -z "$depends" ]]; then
  depends="libc6 (>= 2.35), libgtk-3-0t64 | libgtk-3-0, libglib2.0-0t64 | libglib2.0-0, libstdc++6"
fi

size="$(du -sk "$root" | cut -f1)"
cat > "$root/DEBIAN/control" <<CONTROL
Package: $PKG_NAME
Version: $version
Architecture: $arch
Maintainer: $MAINTAINER
Installed-Size: $size
Depends: $depends
Section: games
Priority: optional
Homepage: $HOMEPAGE
Description: Offline Pokémon encyclopedia for every game
 myDex is a fast, private Pokémon encyclopedia that works completely offline:
 types, stats, abilities, evolutions, moves and locations per game, a
 collection with shiny tracking, and teams with type analysis.
 .
 Unofficial fan project, not affiliated with Nintendo, Game Freak or
 The Pokémon Company.
CONTROL

deb="$out/${PKG_NAME}_${version}_${arch}.deb"
dpkg-deb --root-owner-group -Zxz --build "$root" "$deb" >/dev/null
echo "$deb"
