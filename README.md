<p align="center">
  <img src="docs/brand/app-icon.png" alt="" width="112">
</p>

<h1 align="center">myDex</h1>

<p align="center"><strong>Your offline Pokédex for every game.</strong></p>

<p align="center">
  <a href="https://josunlp.github.io/myDex/">Handbook</a> ·
  <a href="https://josunlp.github.io/myDex/status">Project status</a> ·
  <a href="CONTRIBUTING.md">Contributing</a> ·
  <a href="SECURITY.md">Security</a> ·
  <a href="https://josunlp.github.io/myDex/legal">Rights and notices</a>
</p>

myDex is a fast, private Pokémon encyclopedia for Android, Windows, macOS and Linux (iOS builds,
unsigned). One Flutter/Dart codebase, no account, no tracking – and everything below works
**without internet**:

- **International Pokédex** with every Pokémon and its newest data – or any game with exactly its
  values: types, stats, abilities, moves, locations, evolutions.
- **Regional Pokédexes** per game with their own order and numbers.
- **Items, moves, abilities and natures** to look up, a **type calculator** for every era and a
  **comparison** of two Pokémon.
- **Collection** with shiny tracking, favourites and a cross-game checklist; **teams** with stat
  calculation, validation and type analysis.
- Search in eleven languages, sorting by any base stat, UI in five, read-aloud, encrypted backups.
- Optional: **sync** between your devices through your own server (end-to-end encrypted, manual or
  automatic) and a **stream overlay** for OBS.

> Unofficial fan project – not affiliated with Nintendo, Game Freak or The Pokémon Company.
> myDex is a private app; there is no public download. The **code** is licensed under the
> [MIT License](LICENSE); data, images and fonts keep their own licenses – see
> [Rights and notices](https://josunlp.github.io/myDex/legal) and `data/license_inventory/`.

## Where to start

| I want to… | Go to |
|---|---|
| **use myDex** – game selection, data gaps, collection, teams, backup | [Handbook → Use](https://josunlp.github.io/myDex/use/) |
| **install** it on Windows (MSI/WinGet), macOS (DMG), Linux (deb/APT/AppImage), Android | [Handbook → Install](https://josunlp.github.io/myDex/install/) |
| **sync my devices** with my own server | [Handbook → Self-host sync](https://josunlp.github.io/myDex/self-host/) |
| **develop** – from clone to the first green test | [Handbook → Contribute](https://josunlp.github.io/myDex/develop/) and [CONTRIBUTING.md](CONTRIBUTING.md) |

## Platform status

| Platform | Package | State |
|---|---|---|
| Android (incl. GrapheneOS) | APK, offline and sync edition | Released; GrapheneOS acceptance open |
| Windows 10/11 x64 | MSI + WinGet manifest, zip | zip released; MSI from the next release |
| macOS 12+ (universal) | DMG, zip | zip released; DMG from the next release |
| Linux x64 (Ubuntu 22.04+, Debian 12+) | deb, APT, AppImage, tar.gz | tar.gz released; packages from the next release |
| iOS | – | Builds only, needs an Apple developer account |

Details – what is implemented, checked on a device and available as a package – on the
[status page](https://josunlp.github.io/myDex/status). Changes per version: [CHANGELOG.md](CHANGELOG.md).

## Quick start for developers

```sh
git clone https://github.com/JosunLP/myDex.git && cd myDex
flutter pub get                       # Flutter 3.50.4
(cd packages/domain && dart test)     # first green test
cd apps/pokedex && flutter run -d linux
```

Structure, data pipeline, tests and releases: [handbook → Contribute](https://josunlp.github.io/myDex/develop/).
Architecture: `docs/architecture/overview.md` and the decisions in `docs/decisions/`.

## Data source

Catalog data: [PokéAPI](https://github.com/PokeAPI/pokeapi) (BSD-3-Clause), pinned and rebuilt
reproducibly. Privacy: [PRIVACY.md](PRIVACY.md).
