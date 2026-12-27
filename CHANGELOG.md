# Changelog

Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), versions follow
[Semantic Versioning](https://semver.org/). Before a release, “Unreleased” is renamed to the new
version; the release workflow takes that section as release notes.

## [Unreleased]

## [1.5.0] – 2026-12-27

A new look: lists, cards and pages take the colour of the Pokémon, and its page is sorted into
tabs. New to look up are items, a type calculator, natures and a comparison of two Pokémon. For
every game myDex now knows for every form whether it exists there. The handbook was redesigned
and extended.

Upgrade notes:
- The catalog format changed (schema 8). The new catalog comes with the app; your collection,
  teams and settings are untouched. If you run your own sync server with catalog updates, publish
  a new update for 1.5 – older apps reject it and keep their catalog.
- The app is about 4 MB larger because of the new data.
- Favourites: update all synced devices. If an older version changes the seen or caught mark of
  the same Pokémon in the International list, its favourite is lost (ADR 0024).

### Added
- **Items**: a page for every item with description, recorded prices, wild holders, evolutions
  and forms it triggers, and the move of a machine. Items also appear in the search.
- **Reference** (book icon in the Dex): searchable lists of items, moves and abilities, a **type
  calculator** with the rules of the selected game, **natures**, and a **comparison** of two
  Pokémon.
- **Favourites**: long-press in the list or the heart on the page; valid in every game, with
  their own filter, in backups and sync.
- **Sorting** of the Dex by number, name, total or a single base stat, in both directions.
- **Teams tab** on the Pokémon page: the teams it is in, add it to an existing or a new team.
- **Lowest and highest stats** at level 50 and 100, by the formula of the selected game.
- **Effect in detail** on move pages: target, status effects with their chance, hits, recoil,
  healing, critical hits and stat changes.
- **How a form comes about** (item, move, ability, Mega Evolution, Gigantamax) and **held items**
  of wild Pokémon with their chance.
- Growth rate and experience, and the chance to catch a Pokémon with a normal Poké Ball.
- Pokédex entries of single forms where the source has them (English).
- Handbook: new pages on the Pokémon page, search, reference, coverage per game, accessibility
  and frequent questions; an interactive type calculator, stat range and app sketch; a colour for
  each section.

### Changed
- **New design** of list, grid, Pokémon page, game picker, filters and moves. The Pokémon page has
  the tabs Info, Moves, Gallery and Teams; a tab stays open when you go to the next Pokémon.
- Type matchups are grouped by strength and lead to the type calculator.
- The gallery shows normal and shiny images side by side.
- Data: **no unresearched forms** are left in any game (before: 7 games with up to 78). The sprite
  sets of the games now prove which forms exist (ADR 0008).
- Flutter 3.50 with the packages `material_ui` and `cupertino_ui`; all Dart packages, GitHub
  Actions, Android build tools and the handbook's dependencies updated.

### Fixed
- Labels of the bottom navigation, such as “Sammlung”, no longer break into two lines on narrow
  phones.
- **Expansions** (The Isle of Armor, The Crown Tundra, The Teal Mask, The Indigo Disk, Mega
  Dimension) show the learnsets of their base game instead of “no data”.

### Known gaps
- Pokémon Pokopia is not available: the data source does not contain the game.
- Held items are recorded only for Generation 3 to 7 without Let's Go, prices only for 24 items.

## [1.4.0] – 2026-12-22

The Pokémon page now has the text a Pokédex is known for: the entry of your game, or the newest
one that exists. Read-aloud speaks it right after name and category, like the Pokédex in the
games. A profile, descriptions of moves and abilities and a newer data snapshot close many gaps.

Upgrade notes:
- The catalog format changed (schema 7). The new catalog comes with the app; your collection,
  teams and settings are untouched. If you run your own sync server with catalog updates, publish
  a new update for 1.4 – older apps reject it and keep their catalog.
- The app is about 7 MB larger because of the texts.

### Added
- **Pokédex entry** on the Pokémon page, for all 1025 species in all five app languages. In a game
  its own text, otherwise the newest existing one with a note; the source game is always named,
  and the entries of all games can be opened (ADR 0021).
- **Category** under the name (e.g. “Mouse Pokémon”) and a **profile**: height, weight, gender
  ratio, egg groups; in the International Pokédex also catch rate, base friendship, egg cycles and
  EV yield.
- **Descriptions** of moves and abilities on their pages, matching the selected game.
- The data status counts the Pokédex entries of each game.

### Changed
- **Read-aloud** starts with name, category and Pokédex entry, followed by number, availability,
  types, abilities and evolutions.
- **Newer data snapshot:** learnsets for Legends: Z-A and Mega Dimension, more of them for Legends:
  Arceus, more encounters in Omega Ruby/Alpha Sapphire, more confirmed Pokémon in Champions. Forms
  with unclear availability: Legends: Z-A 157 → 25, Mega Dimension 155 → 25, Brilliant
  Diamond/Shining Pearl 76 → 59, Legends: Arceus 70 → 57, Scarlet/Violet 13 → 10. In Champions
  open cases rise from 69 to 78 because the source now knows more forms.
- German names and categories exist for all species, including the newest generation.

### Fixed
- Evolutions in Legends: Arceus and Legends: Z-A no longer show ways that only work in other
  games, and Feebas no longer evolves with a Meteorite (an error in the source).
- Installed apps replace the image pack when only its list of forms changed.

## [1.3.0] – 2026-12-08

myDex can now keep your devices in sync by itself, and it installs like any other desktop app:
an MSI with WinGet on Windows, a DMG on macOS and a `.deb`, AppImage or APT repository on Linux.
The code is now MIT-licensed, and a handbook explains using, installing and self-hosting.

Upgrade notes:
- Sync connections made with 1.2 or earlier keep sending changes automatically and now also
  fetch changes at start, when you return to the app and every minute while it is open. Switch
  this off under More → Sync → “Sync automatically”. New connections start with it off.
- The desktop packages install next to an unpacked zip or tarball and use the same data, so your
  collection, teams and settings carry over. Remove the old folder by hand once the package works.
- The catalog is unchanged (schema 6); catalog updates for 1.2 keep working.

### Added
- **Automatic sync (optional):** “Sync automatically” sends your changes shortly after you make
  them and fetches changes from your other devices at start, when you return to the app and
  every minute while it is open. One run at a time, longer pauses after network errors, and a
  pause with a clear message when the access key or sync password is rejected. The sync page
  shows the last sync, waiting changes, problems and whether everything was sent and received
  (a run can stop early, e.g. in the background) – or how many records from the server it
  cannot read, e.g. uploaded with an old sync password; the desktop sidebar shows the state.
  Off for new connections; existing connections keep automatic sending and also get the new
  start, foreground and once-a-minute fetches (ADR 0019).
- **Desktop packages:** Windows MSI with Start menu entry and a WinGet manifest; macOS DMG
  (universal); Linux `.deb`, AppImage and – when the release has an APT signing key – a signed
  APT repository. CI checks: MSI install, start, upgrade with data kept and uninstall, plus
  WinGet install and uninstall; `.deb` install, APT upgrade with data kept and purge; AppImage
  offline start; DMG install, start, and restart with data kept after replacing the app.
  Windows and macOS signing is all or nothing; unsigned Windows and macOS files are named
  `…-unsigned`. AppImages are not signed (ADR 0020).
- **MIT License** for the code (`LICENSE`, also shown in the app's licence page); data, images
  and fonts keep their own licences.
- **Handbook** at https://josunlp.github.io/myDex/ – using myDex, installing, self-hosting sync,
  contributing – with search; plus project status, contributing guide and issue templates.

### Changed
- Dex list rows carry a soft wash in the artwork colour; the selected Pokémon on computers is
  highlighted calmly with an accent bar instead of a solid block. The collection list uses
  quieter numbers and marks caught Pokémon.
- The Linux desktop entry lists one main category, so myDex appears exactly once in menus.

## [1.2.0] – 2026-12-01

Every game now has its own Pokédex: the Dex follows the game's regional order and numbers, and
games with several Pokédexes let you switch between them. For streamers, the desktop app can
show one of your teams live in OBS.

Upgrade notes:
- In a game the Dex now opens on its first regional Pokédex. The previous list with every
  Pokémon of the game (including HOME-only ones) is the chip "All in game"; your choice is
  remembered per game. The International Pokédex is unchanged.
- The bundled catalog moves to schema 6 and replaces the old one on first start. Signed catalog
  updates from your own sync server are now built for 1.2; apps up to 1.1 report them as
  incompatible and keep their catalog – update all devices that use catalog updates.
- Collection, teams, filter presets, settings and backups of 1.1 carry over unchanged; the new
  settings (shown Pokédex per game, overlay) are ignored by older versions.
- The stream overlay is off until you switch it on. On macOS the app may now open a local
  server (`com.apple.security.network.server`), used only by the overlay on `127.0.0.1`.

### Added
- **Regional Pokédexes:** in a game the Dex now shows the game's own Pokédex with its order and
  numbers (e.g. Pikachu is #074 in Paldea). Games with several Pokédexes offer them as chips –
  Central/Coastal/Mountain Kalos, Alola and its islands, Galar with Isle of Armor and Crown
  Tundra, Paldea with Kitakami and Blueberry, Lumiose City and Hyperspace. "All in game" shows
  every Pokémon you can have there, including HOME-only ones, as before. The choice is
  remembered per game; the Pokémon page shows national and regional numbers (ADR 0017).
- **Stream overlay for OBS** (desktop): More → Stream overlay starts a page that only this
  computer can reach; add it to OBS as a browser source to show one of your teams live with
  sprites, levels and types. Edits – also from a phone via sync – appear within a second.
  Layout, names and more via URL parameters (ADR 0018).

### Changed
- Catalog schema 6 with regional Pokédexes; the source manifest includes `pokedexes` and
  `pokedex_prose`.

## [1.1.0] – 2026-11-26

The International Pokédex and a new look: myDex now opens on every Pokémon with its newest data,
independent of a single game, and has been redesigned from the ground up – with its own logo,
app icons, motion and a faster, clearer flow.

Upgrade notes:
- Without a chosen game the app now opens on the International Pokédex. A game you chose before
  stays selected; if you never chose one but marked Pokémon in the newest game, that game stays
  selected so your marks remain in view.
- Collection, teams, filter presets, settings and backups of 1.0 carry over unchanged.
- With sync, update all devices: teams created for the International Pokédex need 1.1.
- On macOS the app is now called `myDex.app`.

### Added
- **International Pokédex** as the new default: every Pokémon with its newest data, independent
  of a single game – types, base stats and abilities from the newest game that confirms the
  form, evolutions with their newest conditions, moves from the newest core-series learnset.
  The source game is shown. Locations list the games with encounters; one tap switches to a
  game (with undo). Its collection marks are the game-independent list.
- New game picker: searchable sheet (phones) or dialog (desktops) with the International
  Pokédex, recently used games and all games by generation.
- Dex grid view with artwork cards; list or grid is remembered.
- Pokémon page: colour header from the artwork, artwork flies in from the list, swipe to the
  previous/next Pokémon (buttons next to the list on desktops), type matchups (weaknesses,
  resistances, immunities), evolution chain with pictures, other forms as a strip.
- Setting "Reduce motion" in addition to the system setting.
- Own logo and app icons for Android (adaptive, round and themed), iOS, macOS, Windows and
  Linux; branded splash screens (light and dark) and an animated loading screen.
- Linux desktop entry, AppStream metadata and window icon; Windows version information.

### Changed
- Complete visual overhaul: bundled typefaces (Plus Jakarta Sans, JetBrains Mono), calm neutral
  surfaces, cards and rounded shapes, redesigned navigation, collection, teams and settings.
- Motion throughout: fade-through between sections, staggered entrances, animated stat bars,
  progress ring and header colours, confirmation pop with haptics when marking Pokémon.
- The collection list builds lazily (faster with all 1351 forms).
- Without a chosen game the app now opens on the International Pokédex instead of the newest
  game; an explicitly chosen game stays selected.
- macOS: the app bundle is now called `myDex.app`.

### Fixed
- Encounter methods and conditions (e.g. “Super Rod”, “Morning”, “Helix Fossil in the Bag”)
  now appear in all five app languages; before, most of them were English (all in Spanish and
  Italian, three quarters in German) because the source data lacks translations.
- A newer catalog that could not be installed is now reported; before, the app silently kept
  the previous one.
- Locations and encounter conditions without a name in the data showed “?”; they now show a
  readable name.
- The Japanese first editions had the same names as Red and Blue (“Red” twice in the game
  picker); they are now marked “(JP)”.
- A team for a game the catalog does not know (e.g. from a backup of a newer version) no longer
  breaks the team list; it is checked against the International Pokédex instead.

### Security and privacy
- No new permissions; the offline flavor still has no internet permission. Typefaces are bundled
  with the app – nothing is loaded from the internet.

## [1.0.0] – 2026-10-27

First version.

### Added
- Pokémon Dex covering all games: forms, types, base stats and abilities per game, evolutions
  with conditions, moves with learnsets and change history.
- Locations per game version; acquisition via evolution, breeding, trading between games and
  events (mythical Pokémon). Data gaps are shown as such, never as “not catchable”.
- Which Pokémon are missing from newer games is derived from complete game data, regional
  Pokédexes and game mechanics (Let's Go to Champions); expansions inherit their base game.
  This reduces data gaps in these games by more than 90 % overall.
- Collection per game and across games, with shiny and catch date; combinable filters and
  presets.
- Teams with stat calculation, validation (valid / partial / insufficient data / invalid), type
  analysis and move suggestions.
- Backup to a file, optionally password-encrypted.
- UI in German, English, French, Spanish and Italian; names in eleven languages.
- Read-aloud via the system's text-to-speech; offline help.
- Optional sync via a self-hosted server, end-to-end encrypted with a sync passphrase; Android
  flavor “sync”.
- Catalog updates via your own sync server, signed with Ed25519 and verified against the key
  built into the app; older snapshots are never installed.
- Gallery with official artwork and images per game: sprites for Gen 1–6 with shiny, from Gen 7
  still images or box icons up to Champions; thumbnails in Dex, collection and teams – fully
  offline.
- Pokédex-style design: muted red casing, lens with signal LEDs, screen with the artwork in
  front of the Pokémon's own colour (derived from the artwork) and a digital number; Dex list,
  collection and teams with small screens in the Pokémon's colour; dark variant.
- Accessibility checked automatically (tap targets, labels, contrast).

### Security and privacy
- No accounts, no analytics, no ads. The default Android flavor has no internet permission
  (checked in CI).
