# From clone to the first green test

At the end of this page the domain tests pass on your machine – the check that your setup works.

## 1. Prerequisites

| Tool | Version | Why |
|---|---|---|
| Git | any | Clone the repository |
| Flutter SDK | **3.47.8** (stable) – the version CI uses | App, Dart SDK and all packages |
| Node.js | 20 or newer | Only for this handbook |

Install Flutter from [flutter.dev](https://docs.flutter.dev/get-started/install) and check:

```sh
flutter --version   # Flutter 3.47.8 • Dart 3.13.x
```

## 2. Clone and fetch dependencies

```sh
git clone https://github.com/JosunLP/myDex.git
cd myDex
flutter pub get      # resolves the whole Dart workspace at once
```

## 3. Run the first test

```sh
cd packages/domain
dart test
```

Expected result: `All tests passed!` – your setup works.

## 4. Run the app

```sh
cd ../../apps/pokedex       # from packages/domain (step 3)
flutter run -d linux        # or: windows, macos, an Android device, ios
flutter run --flavor offline   # Android: "offline" or "sync"
```

On Linux you need `ninja-build` and `libgtk-3-dev` for desktop builds.

## 5. Make a change

1. Create a branch: `git switch -c my-change`.
2. Change code, add or adjust tests next to it.
3. Run the checks from [Tests and checks](./testing) – CI runs the same.
4. Open a pull request. The [contributing guide](https://github.com/JosunLP/myDex/blob/main/CONTRIBUTING.md)
   explains what a PR needs and when a change also needs documentation or an architecture
   decision record.

Next: the [monorepo map](./monorepo).
