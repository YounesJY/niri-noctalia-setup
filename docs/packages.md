# Packages and downloadable assets

## APT packages — `packages/pikaos.lock`

Captured from PikaOS 4 (`ID=pika`, Debian trixie base) on 2026-12-17. The
installer reads only the package names; versions are informational (APT may
install newer builds from PikaOS).

```
niri, noctalia, noctalia-qs, noctalia-shell, swww, kitty, wlogout,
pamixer, brightnessctl, xwayland-satellite, mate-polkit, mate-polkit-bin,
qt6ct, qt6-wayland, nwg-look, adw-gtk3-theme, adwaita-icon-theme, fish,
fuzzel, btop, cava, nautilus, playerctl, xdg-desktop-portal,
xdg-desktop-portal-gtk, xdg-desktop-portal-gnome, wl-clipboard, cliphist,
grim, slurp, gnome-keyring, libpam-gnome-keyring, pipewire, pipewire-bin,
wireplumber, pipewire-pulse, upower, network-manager, bluez, blueman,
fontconfig, gtk-update-icon-cache, dconf-cli, libglib2.0-bin
```

| Group | Packages |
|---|---|
| Compositor & shell | `niri`, `noctalia` (+ `noctalia-qs`, `noctalia-shell`), `swww`, `xwayland-satellite` |
| Desktop apps | `kitty`, `nautilus`, `fuzzel`, `wlogout`, `btop`, `cava`, `fish` |
| Controls / hardware | `pamixer`, `brightnessctl`, `playerctl`, `upower`, `network-manager`, `bluez`, `blueman` |
| Theming tools | `qt6ct`, `qt6-wayland`, `nwg-look`, `adw-gtk3-theme`, `adwaita-icon-theme`, `fontconfig`, `gtk-update-icon-cache`, `dconf-cli`, `libglib2.0-bin` |
| Portals / clipboard / screenshots | `xdg-desktop-portal*`, `wl-clipboard`, `cliphist`, `grim`, `slurp` |
| Secrets / polkit / audio | `gnome-keyring`, `libpam-gnome-keyring`, `mate-polkit*`, `pipewire*`, `wireplumber` |

`niri`, `noctalia` and Pika-specific packages come from the PikaOS PPA
(`ppa.pika-os.com`, `pika/cockatiel` suite). On a machine without that repo the
installer aborts during preflight.

Note: `xsettingsd` is **not** in the lock (the binary is absent on the
original machine although the config file is installed); gsettings/dconf
drive the GTK settings in practice. The config is shipped for compatibility.

### Packages not in the lock

- **Greeter**: `greetd`, `noctalia-greeter`, `fonts-noctalia-tabler` are
  installed by `scripts/greeter/install.sh` from the PikaOS repo and the
  Noctalia APT repo (`pkg.noctalia.dev`, `trixie` +
  `trixie-backports`). See [greeter/INSTALL.md](greeter/INSTALL.md).
- **cli / fonts / icons** are handled as assets below, not apt packages.

### Updating packages

When PikaOS or your rice needs new packages, edit
`packages/pikaos.lock`, or regenerate it from a live machine:

```bash
./scripts/snapshot.sh   # dotfiles only; packages are edited by hand
```

## Downloadable assets — `versions.lock`

`scripts/assets.sh` installs these under `~/.local/share/`:

| Key | Asset | Installed to | Pinned URL |
|---|---|---|---|
| `nerd_fonts_jetbrains_mono` | JetBrainsMono Nerd Font | `fonts/JetBrainsMono` | `https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip` |
| `lilex` | Lilex 2.630 | `fonts/Lilex` | `https://github.com/mishamyrt/Lilex/releases/download/2.630/Lilex.zip` |
| `oreo_cursors` | Oreo Spark Orange cursors | `icons/oreo_spark_orange_cursors` | `https://github.com/milkmadedev/oreo-cursors-compiled/archive/refs/heads/main.tar.gz` |
| `kora` | Kora icon theme v2.0.6 | `icons/kora` | `https://github.com/bikass/kora/archive/refs/tags/v2.0.6.tar.gz` |
| `rami` | Rami icon theme (vendored) | `icons/rami` | `vendored:assets/rami-icons.tar.gz` |

### Why Rami is vendored

No stable upstream download/source repository for the Rami icon theme could
be found; the theme was captured from the original machine and stored as a
5.2 MB compressed tarball (`assets/rami-icons.tar.gz`). It unpacks to
`~/.local/share/icons/rami` (~42 MB).

Kora is fetched from its upstream GitHub tag archive (v2.0.6, matching what
was installed locally). The Oreo compiled cursor repo provides the
`oreo_spark_orange_cursors` directory inside its tarball; the script locates
and copies it.

### Updating an asset URL

Edit the URL in `versions.lock`, then run:

```bash
./install.sh --no-packages --force-assets
```

The download sizes are non-trivial (~130 MB for the Nerd Font zip, ~40 MB for
Kora icons); the assets script skips already-populated destination directories
unless `--force-assets` is passed.

### Requirements of the asset script

`curl`, `tar`, `python3` (for zip extraction), and `fc-cache`. `gzip`/`tar`
support is standard on PikaOS. No `zstd`, `unzip` or `rsync` is required.
