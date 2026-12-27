# Architecture decisions

Binding decisions are recorded as ADRs in
[`docs/decisions/`](https://github.com/JosunLP/myDex/tree/main/docs/decisions). A change that
alters one of them – or makes a new long-lived choice (a dependency, a data rule, a protocol,
a storage format) – comes with a new or updated ADR in the same pull request.

| ADR | Decision |
|---|---|
| [0001](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0001-flutter-dart.md) | Flutter/Dart for one client codebase |
| [0002](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0002-modular-monolith.md) | Local modular monolith, no lookup backend |
| [0003](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0003-separate-catalog-and-user-data.md) | Catalog and personal data stored separately |
| [0004](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0004-game-context.md) | Game context passed explicitly |
| [0005](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0005-availability-states.md) | Five availability states instead of yes/no |
| [0006](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0006-declarative-evolution-conditions.md) | Declarative evolution conditions |
| [0007](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0007-sqlite-catalog.md) | Read-only SQLite catalog |
| [0008](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0008-data-source-and-derivation-rules.md) | Pinned data source and derivation rules |
| [0009](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0009-team-validation.md) | Team validation with four results |
| [0010](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0010-backup.md) | Versioned, optionally encrypted backup |
| [0011](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0011-speech-and-languages.md) | Read-aloud via the system, five UI languages |
| [0012](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0012-sync.md) | Optional sync via a self-hosted server |
| [0013](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0013-media-pack.md) | Sprites as a separate media pack |
| [0014](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0014-sync-end-to-end-encryption.md) | End-to-end encrypted sync |
| [0015](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0015-catalog-updates.md) | Signed catalog updates |
| [0016](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0016-international-pokedex.md) | International Pokédex as default |
| [0017](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0017-regional-pokedexes.md) | Regional Pokédexes per game |
| [0018](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0018-stream-overlay.md) | Stream overlay for OBS |
| [0019](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0019-auto-sync.md) | Optional automatic sync while the app is active |
| [0020](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0020-desktop-packages.md) | Native desktop packages |
| [0021](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0021-in-game-texts.md) | Texts from the games: Pokédex entries and descriptions |
| [0022](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0022-material-ui-package-and-type-colours.md) | Material as a package, pages in type colours |
| [0023](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0023-items-and-move-mechanics.md) | Items, move mechanics and form triggers |
| [0024](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0024-favourites.md) | Favourites in the global collection entry |
