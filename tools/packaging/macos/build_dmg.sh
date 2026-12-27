#!/usr/bin/env bash
# Builds mydex-<version>-macos-<arch>.dmg from a Flutter macOS release build.
#
#   tools/packaging/macos/build_dmg.sh <path/to/myDex.app> <version> <out-dir> [suffix]
#
# The DMG holds myDex.app and a link to /Applications: open it, drag myDex
# to Applications, eject, start from the Finder or Launchpad. No installer
# script, no admin rights beyond what the Finder asks for.
#
# The architectures are read from the app's executable (Flutter release
# builds are universal: arm64 + x86_64) and become part of the file name;
# the script fails if the bundle version does not match <version>.
#
# Personal data lives in the app container
# (~/Library/Containers/io.github.josunlp.mydexApp), not in the app bundle,
# so replacing the app with a newer one keeps it.
set -euo pipefail
app="${1%/}"; version="$2"; out="$3"; suffix="${4:-}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "version must be X.Y.Z, got '$version'" >&2; exit 1
fi
[[ -d "$app/Contents/MacOS" ]] || { echo "not an app bundle: $app" >&2; exit 1; }

plist="$app/Contents/Info.plist"
short="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")"
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")"
exe="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")"
if [[ "$short" != "$version" ]]; then
  echo "bundle version $short does not match $version (use --build-name)" >&2; exit 1
fi
if [[ "$bundle_id" != "io.github.josunlp.mydexApp" ]]; then
  echo "unexpected bundle ID $bundle_id – it must stay stable across releases" >&2; exit 1
fi

archs="$(lipo -archs "$app/Contents/MacOS/$exe")"
case "$archs" in
  *x86_64*arm64* | *arm64*x86_64*) arch_name="universal" ;;
  arm64) arch_name="arm64" ;;
  x86_64) arch_name="x86_64" ;;
  *) echo "unexpected architectures: $archs" >&2; exit 1 ;;
esac
echo "architectures: $archs" >&2

mkdir -p "$out"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
stage="$work/myDex"
mkdir -p "$stage"
ditto "$app" "$stage/myDex.app"
ln -s /Applications "$stage/Applications"

dmg="$out/mydex-$version-macos-$arch_name$suffix.dmg"
rm -f "$dmg"
# hdiutil mounts a temporary image; system services that scan the new volume
# (Spotlight, XProtect) can hold it when hdiutil wants to eject it. Only this
# "Resource busy" is worth another try, every other error is final.
for attempt in 1 2 3 4 5; do
  if log="$(hdiutil create -volname "myDex $version" -srcfolder "$stage" \
    -fs HFS+ -format UDZO -imagekey zlib-level=9 -ov "$dmg" 2>&1)"; then
    break
  fi
  echo "$log" >&2
  if [[ "$log" != *"Resource busy"* || $attempt == 5 ]]; then exit 1; fi
  echo "volume busy, attempt $attempt of 5 – trying again" >&2
  sleep $((attempt * 5))
done
echo "$dmg"
