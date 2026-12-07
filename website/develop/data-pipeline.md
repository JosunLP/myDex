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

The build is deterministic: CI rebuilds everything and fails if the committed packs differ.

## Rules

Derivation rules (how historical values, the International Pokédex and data gaps are computed)
are decisions, not code comments: [ADR 0008](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0008-data-source-and-derivation-rules.md),
[ADR 0016](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0016-international-pokedex.md),
[ADR 0017](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0017-regional-pokedexes.md).
A change to them needs an ADR update.

## Rights

Every source has an entry in `data/license_inventory/`. New sources need one before they are
used – see [Rights and notices](../legal).
