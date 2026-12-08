# Packages and releases

A tag `vX.Y.Z` starts `.github/workflows/release.yml`. It checks the version, runs all tests,
builds every package and creates a **draft release** that is published by hand after acceptance.
The step-by-step checklist lives in [`docs/release/README.md`](https://github.com/JosunLP/myDex/blob/main/docs/release/README.md).

## Desktop packages

`.github/workflows/packages.yml` builds and tests the desktop packages – for releases and for
pull requests that touch packaging. Every package is installed on a fresh runner:

| Platform | Built | Tested in CI |
|---|---|---|
| Linux (Ubuntu 22.04) | tarball, `.deb`, AppImage, APT repo (with key) | Offline start of bundle and AppImage without network; APT install, `apt update` finds N+1, `--only-upgrade`, data kept, one menu entry, clean purge |
| Windows (2025) | zip, MSI, WinGet manifest | Unattended install, Start menu, “Installed apps”, start, upgrade N→N+1 with data kept, uninstall; manifest against the official schemas, `winget validate`, `winget install --manifest` |
| macOS | zip, DMG (universal) | Mount, install by copying, start after eject, replace with data kept; with secrets also `codesign`, Gatekeeper and stapled notarization |

The scripts live in `tools/packaging/` and run locally as well, e.g.:

```sh
(cd apps/pokedex && flutter build linux --release --build-name 1.3.0 --build-number 103000)
tools/packaging/linux/build_deb.sh apps/pokedex/build/linux/x64/release/bundle 1.3.0 x64 dist
sudo tools/packaging/linux/test_apt_upgrade.sh apps/pokedex/build/linux/x64/release/bundle 1.3.0
```

### Stable identities

Never change these between releases – updates would install a second app instead:

| | Value |
|---|---|
| Windows MSI UpgradeCode | `{B7E9B203-2EE0-46FE-8A64-0D4BD7EC4BC4}` |
| WinGet package ID | `JosunLP.myDex` |
| macOS bundle ID | `io.github.josunlp.mydexApp` |
| Linux app ID / package | `io.github.josunlp.mydex_app` / `mydex` |
| Android application ID | `io.github.josunlp.mydex_app` |

### Signing secrets

| Secret | Used for |
|---|---|
| `MYDEX_KEYSTORE_*` | Android (required for releases) |
| `WINDOWS_CERTIFICATE_PFX_BASE64`, `WINDOWS_CERTIFICATE_PASSWORD` | Windows `.exe` and `.msi` |
| `MACOS_CERTIFICATE_P12_BASE64`, `MACOS_CERTIFICATE_PASSWORD`, `MACOS_SIGNING_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD` | macOS signing and notarization |
| `MYDEX_APT_SIGNING_KEY` | Armoured private GPG key for the APT repository |
| `MYDEX_CATALOG_SIGNING_KEY`, `MYDEX_CATALOG_PUBLIC_KEY` | Signed catalog updates |

Windows and macOS: all secrets of a platform or none. Partly configured signing fails the
release; without any the files are named `…-unsigned` and the release notes say so.

## APT repository

The release attaches `mydex-apt-repo-X.Y.Z.tar.gz` when `MYDEX_APT_SIGNING_KEY` is set. To keep a
repository on your own web server that also holds older versions, refresh it with each release:

```sh
# once: a dedicated signing key WITHOUT passphrase (CI signs unattended and
# cannot answer a prompt; protect the key through the secret store instead)
gpg --batch --passphrase '' --quick-gen-key 'myDex APT <apt@example.org>' ed25519 sign never
gpg --armor --export-secret-keys apt@example.org   # → secret MYDEX_APT_SIGNING_KEY

# each release: add the new .deb and re-sign the indices
tools/packaging/linux/build_apt_repo.sh /srv/www/apt/mydex apt@example.org mydex_1.3.0_amd64.deb
```

The script keeps older packages in `pool/`, regenerates `Packages` and `Release`, signs
`InRelease` and `Release.gpg` and exports the public key as `mydex-archive-keyring.gpg` for
`Signed-By`. The client setup is in [Install → Linux](../install/linux#apt-repository-automatic-updates).

## Handbook

`.github/workflows/docs.yml` builds this handbook on every pull request that touches it – a broken
internal link fails the check – and publishes it to GitHub Pages only from `main`.
