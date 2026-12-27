# Data pipeline

The catalog is built reproducibly from a **pinned PokéAPI snapshot**
(`data/source_manifests/pokeapi.json`, with checksums). Nobody edits the SQLite pack by hand.

```sh
dart run tools/data_pipeline/bin/data_pipeline.dart build   # catalog + test fixture
dart run tools/data_pipeline/bin/data_pipeline.dart media   # sprite/artwork packs
```

The first run downloads the snapshot once into `.dart_tool/`. Outputs:

- `apps/pokedex/assets/catalog/catalog.sqlite.gz` + manifest
- `apps/pokedex/assets/media/media.sqlite.gz` + manifest
- `data/fixtures/` – a small test catalog used by the tests
- `website/.vitepress/data/` – [coverage numbers](../use/coverage) and type charts of this handbook

The build is deterministic: CI rebuilds everything and fails if the committed packs differ.

## From source to app

| Step | What happens | Where |
|---|---|---|
| 1. Fetch | Download the CSV tables, compare SHA-256 with the manifest | `source.dart` |
| 2. Derive | Values per game, availability of every form, evolutions, locations | `builder.dart` |
| 3. Clean | Remove screen line breaks and placeholders from texts | `game_text.dart` |
| 4. Check | Any contradiction found stops the build; the tests read the result with the app's own reader | `builder.dart`, `packages/catalog_store/test` |
| 5. Pack | Compress deterministically, write manifest and sequence number | `pack.dart` |
| 6. Media | Choose, shrink and pack the images the catalog needs | `media.dart` |

## Update the data

1. Set the new commit and its time in `tools/data_pipeline/lib/src/source.dart`.
2. `dart run tools/data_pipeline/bin/data_pipeline.dart fetch --update-manifest`
3. Run `build` and `media`. The build prints new gaps and unknown values as warnings.
4. Compare `git diff website/.vitepress/data/coverage.json`: which numbers changed, and why?
5. Run the tests of `catalog_store` and the app; commit the packs, fixtures and numbers together.

A new game takes the rules of its generation. If it has its own, like Legends: Arceus, it needs
an entry in `_rulesetFor` (`builder.dart`).

### Sprite rosters

`data/source_manifests/sprite_rosters.json` lists which forms the sprite sets of newer games
contain. That proves whether a form exists in a game where learnsets and encounters say nothing.

## Rules

Derivation rules (how historical values, the International Pokédex and data gaps are computed)
are decisions, not code comments: [ADR 0008](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0008-data-source-and-derivation-rules.md),
[ADR 0016](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0016-international-pokedex.md),
[ADR 0017](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0017-regional-pokedexes.md).
A change to them needs an ADR update.

## Rights

Every source has an entry in `data/license_inventory/`. New sources need one before they are
used – see [Rights and notices](../legal).
