# Linux

Reference system: **Ubuntu 22.04**. The packages are built there and run on Ubuntu 22.04 or
newer and Debian 12 or newer (x86-64, glibc 2.35+). They need GTK 3, which every desktop
installation has.

Choose one of three ways:

| | AppImage | `.deb` once | APT repository |
|---|---|---|---|
| Root rights | No | Yes | Yes |
| Menu entry | No (unless you add one) | Yes | Yes |
| Updates | Download the new AppImage | Install the new `.deb` | `apt upgrade` |

## AppImage – portable, no installation

```sh
chmod +x mydex-1.3.0-x86_64.AppImage
./mydex-1.3.0-x86_64.AppImage
```

AppImages need FUSE 2 (`sudo apt install libfuse2` on Ubuntu 22.04+, `libfuse2t64` on 24.04).
Without it run `./mydex-…AppImage --appimage-extract-and-run`. The offline Dex works without
any network connection.

## `.deb` – one-time installation

```sh
sudo apt install ./mydex_1.3.0_amd64.deb
```

APT installs the required libraries. myDex then appears once in the application menu; the
command is `mydex`. The program lives in `/opt/mydex`.

## APT repository – automatic updates

A signed APT repository delivers new versions through the normal system updates. myDex has no
public repository; you host one yourself on any static web server (see
[Packages and releases](../develop/release#apt-repository)). With a repository at
`https://apt.example.org/mydex`:

```sh
# Signing key of the repository, used only for this source
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://apt.example.org/mydex/mydex-archive-keyring.gpg \
  | sudo tee /etc/apt/keyrings/mydex.gpg > /dev/null

sudo tee /etc/apt/sources.list.d/mydex.sources > /dev/null <<'SRC'
Types: deb
URIs: https://apt.example.org/mydex
Suites: stable
Components: main
Signed-By: /etc/apt/keyrings/mydex.gpg
SRC

sudo apt update
sudo apt install mydex
```

`Signed-By` restricts the key to this one source. Later updates:

```sh
sudo apt update
sudo apt install --only-upgrade mydex
```

## Uninstall

```sh
sudo apt remove mydex     # or: sudo apt purge mydex
```

Neither removes your data in `~/.local/share/io.github.josunlp.mydex_app`. For the AppImage just
delete the file.

## Tarball

`mydex-<version>-linux-x64.tar.gz` contains the plain Flutter bundle: unpack and start
`./mydex_app`. `share/` holds the desktop entry, AppStream metadata and icons for your own
packaging.
