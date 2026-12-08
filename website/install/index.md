# Install myDex

::: warning Private releases
myDex is a private fan project. Packages are attached to the project's GitHub releases for its
own users; there is no store listing and no public download page.
:::

Every release contains, for each platform, an installable package and a portable one:

| Platform | Install | Portable / manual | Updates |
|---|---|---|---|
| [Windows](./windows) | `.msi` (Start menu, “Installed apps”) | `.zip` | New MSI, or WinGet with the release manifest |
| [macOS](./macos) | `.dmg` (drag to Applications) | `.zip` | Replace the app from the new DMG |
| [Linux](./linux) | `.deb` / APT repository | `.AppImage`, `.tar.gz` | `apt upgrade`, or a new AppImage |
| [Android](./android) | `.apk` (“mydex” offline, “mydex-sync”) | – | New APK, e.g. via Obtainium |

`SHA256SUMS` in each release lists the checksum of every package file (`mydex…`):

```sh
sha256sum --check --ignore-missing SHA256SUMS
```

## Signed or unsigned?

Files ending in **`-unsigned`** are test packages without a code signature: Windows SmartScreen
and macOS Gatekeeper ask before the first start. Signed packages carry no suffix. A release is
only signed when all signing credentials are configured – a partly configured signature stops
the release instead of producing something that looks signed.

## Where your data lives

Installing, updating and uninstalling never touch your personal data (collection, teams,
filter presets, settings, sync connection). It lives in your user profile:

| Platform | Folder |
|---|---|
| Windows | `%APPDATA%\myDex\myDex\mydex` |
| macOS | `~/Library/Containers/io.github.josunlp.mydexApp` |
| Linux (deb, AppImage, tarball) | `~/.local/share/io.github.josunlp.mydex_app/mydex` |
| Android | App storage – removed when you uninstall the app |

To remove it completely, delete that folder after uninstalling. Make a
[backup](../use/backup) first if you might want it back.
