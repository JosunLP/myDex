# Project status

What exists, what has been checked on a real device and what you can install as a package. A
feature listed as implemented is in the code with automated tests; “checked on device” means a
person used it on the platform; “available as package” means a published release contains it.

<Status kind="done" /> <Status kind="verified" /> <Status kind="package" /> <Status kind="open" />

## Features

| Area | Implemented | Checked on device | In a release |
|---|---|---|---|
| International Pokédex, game context, regional Pokédexes | Yes | Desktop | 1.2.0 |
| Search, filters, presets | Yes | Desktop | 1.0.0 |
| Locations and acquisition | Yes | Desktop | 1.0.0 |
| Collection, global checklist | Yes | Desktop | 1.0.0 |
| Teams with validation and type analysis | Yes | Desktop | 1.0.0 |
| Backup (encrypted) | Yes | Desktop | 1.0.0 |
| Five UI languages, read-aloud | Yes | Desktop | 1.0.0 |
| Sync, end-to-end encrypted | Yes | Desktop | 1.0.0 |
| Signed catalog updates | Yes | – | 1.0.0 (needs a key in the build) |
| Stream overlay | Yes | Desktop | 1.2.0 |
| **Pokédex entries, profile, descriptions** | Yes | <Status kind="open" /> | 1.4.0 |
| **Automatic sync** (#21) | Yes | <Status kind="open" /> | 1.3.0 |

## Platforms and packages

| Platform | Package | Built and installed in CI | Signed | In a release |
|---|---|---|---|---|
| Android | APK (offline, sync) | Built, permissions checked | Release key | Yes |
| GrapheneOS | same APK | – | – | Acceptance open ([checklist](https://github.com/JosunLP/myDex/blob/main/docs/release/grapheneos-acceptance.md)) |
| Windows | zip | Built | No | Yes |
| Windows | **MSI + WinGet manifest** (#18) | Install, upgrade, uninstall | When configured | 1.3.0 |
| macOS | zip | Built | No | Yes |
| macOS | **DMG** (#20) | Install, start, replace | When configured | 1.3.0 |
| Linux | tar.gz | Built | – | Yes |
| Linux | **.deb, AppImage, APT** (#19) | Install, APT upgrade, offline start | APT: when configured | 1.3.0 |
| iOS | – | Debug build only | Needs Apple account | No |

“When configured” means the signing secrets are not set in the repository yet; until then
packages are named `…-unsigned`. Detailed history: [`CHANGELOG.md`](https://github.com/JosunLP/myDex/blob/main/CHANGELOG.md).
