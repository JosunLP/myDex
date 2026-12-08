# Tests and checks

These are the checks of the **Analysis and tests** job in CI (`.github/workflows/ci.yml`); run
them **from the repository root** before opening a PR. CI additionally rebuilds the catalog and
media packs (job “Reproducible catalog”) and builds the app for every platform.

```sh
flutter pub get
dart format --output=none --set-exit-if-changed packages tools apps/pokedex/lib apps/pokedex/test
dart analyze --fatal-infos packages tools
(cd apps/pokedex && flutter analyze --fatal-infos)

for p in packages/domain packages/game_rules packages/application packages/catalog_store \
         packages/user_store packages/sync tools/data_pipeline tools/sync_server; do
  (cd $p && dart test)
done
(cd apps/pokedex && flutter test)
```

## What the tests cover

- **Pure Dart packages** – rules, search, storage, sync protocol and encryption.
- **Sync scheduler** (`packages/sync/test/auto_sync_test.dart`) – bundling, interval, back-off,
  pause and disabling with simulated time (`fake_async`), no real waiting.
- **App** (`apps/pokedex/test`) – widget tests of the real app against the test catalog,
  including two-device sync, and automatic accessibility checks (tap targets, labels, contrast in
  light and dark, phone and desktop).

## Screenshots for design reviews

```sh
cd apps/pokedex
flutter test tool/screenshots/screenshots_test.dart --dart-define=OUT=/tmp/shots
```

They are not committed because they contain Pokémon artwork.

## Packages

Pull requests that touch `tools/packaging` or the platform folders also run the package
workflow: it builds and **installs** the packages on fresh runners – see
[Packages and releases](./release).

## Handbook

```sh
cd website
npm ci
npm run dev      # local preview with hot reload
npm run build    # production build; fails on broken internal links
npm run preview  # serve the build under /myDex/
```
