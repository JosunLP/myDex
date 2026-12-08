# Contributing to myDex

Thanks for helping! This page gets you from a fresh clone to a pull request. The
[developer handbook](https://josunlp.github.io/myDex/develop/) has the details.

## Local setup

1. Install Flutter **3.47.8** (stable) – the version CI uses. On Linux also `ninja-build` and
   `libgtk-3-dev` for desktop builds.
2. Clone and resolve the workspace:

   ```sh
   git clone https://github.com/JosunLP/myDex.git && cd myDex
   flutter pub get
   ```

3. First test run – this must pass before you change anything:

   ```sh
   (cd packages/domain && dart test)
   ```

4. Run the app: `cd apps/pokedex && flutter run -d linux` (or `windows`, `macos`, an Android
   device with `--flavor offline`).

## Before you open a pull request

Run what CI runs ([Tests and checks](https://josunlp.github.io/myDex/develop/testing)):

```sh
dart format --output=none --set-exit-if-changed packages tools apps/pokedex/lib apps/pokedex/test
dart analyze --fatal-infos packages tools
(cd apps/pokedex && flutter analyze --fatal-infos && flutter test)
```

and `dart test` in every package you touched.

## Pull request flow

1. Branch from `main`, keep the change focused on one topic.
2. Add or update tests next to the code you change.
3. Open the PR with the template; CI must be green. Packaging changes also run the package
   workflow, handbook changes the handbook build.
4. A maintainer reviews and merges.

## When a change needs more than code

| Your change… | Also update |
|---|---|
| changes what users see or do | the handbook page in `website/` and, for UI texts, all five `app_*.arb` files |
| adds or changes a feature, fixes a visible bug | `CHANGELOG.md` under “Unreleased” |
| makes a long-lived choice – dependency, data rule, storage or sync format, protocol, platform packaging | an ADR in `docs/decisions/` (new, or update the existing one) |
| uses a new data source, image or font | an entry in `data/license_inventory/` **before** using it |
| touches personal data, sync or backups | `PRIVACY.md` if what leaves the device changes |

## Rights

The code is licensed under the [MIT License](LICENSE). By opening a pull request you agree that
your contribution is licensed under it as well. That covers code and documentation only – data,
images and fonts keep their own licenses.

Do not add game artwork, screenshots with Pokémon images or copied texts to the repository or
the handbook. Images exist only inside the private app (`data/license_inventory/`).

## Reporting bugs and security issues

Bugs and ideas: use the issue templates. Vulnerabilities: privately, as described in
[SECURITY.md](SECURITY.md) – never in a public issue.
