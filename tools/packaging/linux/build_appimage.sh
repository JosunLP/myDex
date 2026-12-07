#!/usr/bin/env bash
# Builds mydex-<version>-<arch>.AppImage from a Flutter Linux release bundle.
#
#   tools/packaging/linux/build_appimage.sh <bundle-dir> <version> <x64|arm64> <out-dir>
#
# Needs appimagetool (APPIMAGETOOL=/path/to/appimagetool, or on PATH). The
# AppImage runs without installation and without root; personal data lives
# in ~/.local/share/io.github.josunlp.mydex_app like with the .deb, so both
# can be used one after the other.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/common.sh"

bundle="$(cd "$1" && pwd)"; version="$2"; arch="$(appimage_arch "$3")"; out="$4"
check_version "$version"
check_bundle "$bundle"
tool="${APPIMAGETOOL:-$(command -v appimagetool || true)}"
if [[ -z "$tool" ]]; then
  echo "appimagetool not found (set APPIMAGETOOL)" >&2
  exit 1
fi
mkdir -p "$out"
out="$(cd "$out" && pwd)"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/myDex.AppDir"

install -d "$app/usr/lib/$PKG_NAME" "$app/usr/share"
(cd "$bundle" && tar --exclude=./share -cf - .) | tar -C "$app/usr/lib/$PKG_NAME" -xf -
cp -r "$bundle/share/." "$app/usr/share/"

desktop="$app/usr/share/applications/$APP_ID.desktop"
sed -i "s|^Exec=.*|Exec=$BINARY|" "$desktop"
cp "$desktop" "$app/$APP_ID.desktop"
cp "$app/usr/share/icons/hicolor/256x256/apps/$APP_ID.png" "$app/$APP_ID.png"
ln -s "$APP_ID.png" "$app/.DirIcon"

cat > "$app/AppRun" <<'RUN'
#!/bin/sh
here="$(dirname "$(readlink -f "$0")")"
exec "$here/usr/lib/mydex/mydex_app" "$@"
RUN
chmod 0755 "$app/AppRun"

image="$out/$PKG_NAME-$version-$arch.AppImage"
ARCH="$arch" "$tool" --no-appstream "$app" "$image" >/dev/null
chmod 0755 "$image"
echo "$image"
