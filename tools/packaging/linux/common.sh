# Shared values for the Linux packages (sourced, not run).
# Stable identities: never change them between releases.
APP_ID="io.github.josunlp.mydex_app"
PKG_NAME="mydex"
BINARY="mydex_app"
MAINTAINER="The myDex authors <noreply@users.noreply.github.com>"
HOMEPAGE="https://github.com/JosunLP/myDex"

# Debian architecture name for a Flutter bundle architecture.
deb_arch() {
  case "$1" in
    x64 | amd64 | x86_64) echo amd64 ;;
    arm64 | aarch64) echo arm64 ;;
    *) echo "unsupported architecture: $1" >&2; return 1 ;;
  esac
}

# AppImage architecture name.
appimage_arch() {
  case "$1" in
    x64 | amd64 | x86_64) echo x86_64 ;;
    arm64 | aarch64) echo aarch64 ;;
    *) echo "unsupported architecture: $1" >&2; return 1 ;;
  esac
}

check_version() {
  if [[ ! "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "version must be X.Y.Z, got '$1'" >&2
    return 1
  fi
}

check_bundle() {
  if [[ ! -x "$1/$BINARY" || ! -d "$1/data/flutter_assets" ]]; then
    echo "not a Flutter release bundle: $1 (run 'flutter build linux --release')" >&2
    return 1
  fi
}
