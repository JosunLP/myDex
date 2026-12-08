# Monorepo map

One Dart workspace (`pubspec.yaml` at the root) with one app, six packages and two tools.

```text
apps/pokedex/           Flutter app (presentation)
packages/domain/        Domain models, IDs, game context – pure Dart
packages/game_rules/    Type charts, stat formulas, team analysis – pure Dart
packages/application/   Use cases, repository interfaces, search
packages/catalog_store/ SQLite catalog: schema, reading, validation, installation
packages/user_store/    Personal data: collection, teams, presets, backup
packages/sync/          Optional sync: protocol, client, auto-sync scheduler, server core
tools/data_pipeline/    Fetch, normalise, validate the source; build catalog and media packs
tools/sync_server/      Self-hosted sync server (SQLite)
tools/packaging/        Desktop packages: MSI/WinGet, deb/AppImage/APT, DMG
data/                   Pinned source manifest, test fixtures, licence inventory
docs/                   Architecture overview, ADRs, parity matrix, brand, release checklists
website/                This handbook (VitePress)
```

## Dependency direction

```text
apps/pokedex → application → domain, game_rules
catalog_store, user_store, sync → implement interfaces from application
```

The domain knows neither Flutter nor a database. Inner layers never import outer ones.

## Where do I change…

| I want to… | Look in |
|---|---|
| fix a game rule (type chart, stat formula) | `packages/game_rules` |
| change how Pokémon are listed or searched | `packages/application` |
| add a screen or change the design | `apps/pokedex/lib/features`, `apps/pokedex/lib/widgets`, `lib/app/theme.dart` |
| add a UI text | `apps/pokedex/lib/l10n/app_*.arb` – all five languages |
| change the catalog content | `tools/data_pipeline` (never edit the packs by hand) |
| change sync behaviour | `packages/sync`, `apps/pokedex/lib/app/sync_controller.dart` |

Architecture overview: [`docs/architecture/overview.md`](https://github.com/JosunLP/myDex/blob/main/docs/architecture/overview.md).
