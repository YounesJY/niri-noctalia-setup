# Installation

`niri-noctalia-setup` reproduces a minimal PikaOS 4 + niri + Noctalia v5
desktop from a single command. Run it as your regular desktop user (never with
`sudo ./install.sh`); it calls `sudo` only for apt and the optional greeter.

```bash
git clone https://github.com/YounesJY/niri-noctalia-setup.git
cd niri-noctalia-setup
./install.sh --dry-run      # preview every action
./install.sh                # install
```

## Requirements

- **PikaOS 4** (`/etc/os-release` `ID=pika`, Debian trixie base) with the
  PikaOS PPA configured (`ppa.pika-os.com`), which supplies `niri`,
  `noctalia` and the Pika-specific packages in `packages/pikaos.lock`.
  On any other distro the installer stops with an error before changing
  anything; see [troubleshooting.md](troubleshooting.md).
- Regular user with `sudo` rights.
- Network access to:
  - PikaOS APT repo (`ppa.pika-os.com`)
  - GitHub (fonts, cursor and Kora downloads)
- Tools assumed on a normal PikaOS 4 install: `apt-get`, `dpkg-query`, `curl`,
  `tar`, `python3`, `fc-cache`, `git`. No zip binary is needed (Python's
  `zipfile` is used).

## What install.sh does

Phases, in order:

1. **Preflight / packages** (`scripts/packages.sh`) — checks the distro and
   PPA, then installs every package in `packages/pikaos.lock` that is not
   already installed (one `apt-get install`; no `dist-upgrade`).
2. **Assets** (`scripts/assets.sh`) — downloads or unpacks into
   `~/.local/share/`:
   - `fonts/JetBrainsMono` — Nerd Font release (also the source the optional
     greeter copies system-wide)
   - `fonts/Lilex` — kitty's configured font
   - `icons/oreo_spark_orange_cursors` — cursor theme
   - `icons/rami` — vendored in `assets/rami-icons.tar.gz` (no stable
     upstream download found)
   - `icons/kora` — Qt icon theme, Kora `v2.0.6` tag archive
   Existing non-empty directories are kept unless `--force-assets` is given.
3. **Dotfiles** (`scripts/dotfiles.sh`):
   - symlinks individual files from `dotfiles/` into `~/.config/...`,
     `~/.gtkrc-2.0`, `~/.icons/default/index.theme` (with `--copy`, copies
     instead). Directories are created; **directories are never symlinked**,
     so generated and unrelated files in the same folder stay untouched.
   - renders templated files (`__HOME__` → `$HOME`): `qt6ct/qt6ct.conf`,
     `~/.gtkrc-2.0`, and the Noctalia seed.
   - seeds `~/.local/state/noctalia/settings.toml` **only if absent** (or if
     `--force-seed-noctalia`); an existing file is backed up first.
   - writes `~/.config/niri/outputs.kdl` (per-machine monitor layout): by
     default detects outputs with `niri msg -j outputs` when niri is running,
     otherwise writes a comment-only placeholder. Use `--outputs FILE` to
     supply your own blocks or `--outputs none` for the placeholder. Keep
     `--force-outputs` to regenerate an existing file.
   - creates empty placeholder files for the outputs Noctalia's template
     engine generates, so niri/kitty/fuzzel/GTK/Qt/btop/cava do not fail
     before the first template apply:
     - `~/.config/niri/noctalia.kdl`
     - `~/.config/kitty/themes/noctalia.conf`
     - `~/.config/fuzzel/themes/noctalia`
     - `~/.config/btop/themes/noctalia.theme`
     - `~/.config/cava/themes/noctalia`
     - `~/.config/qt6ct/colors/noctalia.conf`
     - `~/.config/gtk-3.0/noctalia.css`
     - `~/.config/gtk-4.0/noctalia.css`
   - creates `~/Pictures/Wallpapers` and `~/Pictures/Screenshots`.
4. **Apply in a live session** (`scripts/apply-noctalia.sh`) — only if
   Noctalia's IPC is reachable (you are already logged into niri/Noctalia):
   reloads config, runs `noctalia msg templates-apply`, enables the four
   plugins if they are installed but disabled, and requests a greeter sync
   when `shell.greeter_sync.auto_sync` is true. On a fresh machine this step
   is a no-op with instructions.
5. **Greeter** (optional, `--with-greeter`) — runs
   `sudo bash scripts/greeter/install.sh`, which installs and configures
   greetd + Noctalia Greeter as the login screen. Safe to skip and add later.
   See [greeter/INSTALL.md](greeter/INSTALL.md).
6. **Verification** (`scripts/verify.sh`) — checks files, rendered templates,
   `niri validate`, fonts, icon themes, cursor, qt6ct path, wlogout action,
   gsettings (if reachable) and live Noctalia plugins/niri outputs if running.
   Empty placeholder files are warnings until the first template apply.

### Backups

Before any existing file or symlink is overwritten/removed, it is preserved
under:

```
~/.local/state/niri-noctalia-setup/backups/<YYYYMMDD-HHMMSS>/files/<relative-path>
```

The backup directory is created lazily on the first actual change, so a
clean fresh home or a fully idempotent re-run writes nothing there.

## Options

| Flag | Effect |
|---|---|
| `--dry-run` | Print everything (downloads/links/renders/seeds), change nothing |
| `--no-packages` | Skip apt |
| `--no-assets` | Skip fonts/icons/cursor |
| `--with-greeter` | Also run `scripts/greeter/install.sh` via sudo |
| `--copy` | Copy dotfiles instead of symlinking |
| `--force-seed-noctalia` | Replace existing `~/.local/state/noctalia/settings.toml` |
| `--force-outputs` | Regenerate `~/.config/niri/outputs.kdl` |
| `--force-assets` | Re-download/reinstall all assets |
| `--outputs auto\|none\|FILE` | Source for `outputs.kdl`; `FILE` is copied verbatim |
| `--skip-plugins` | Do not attempt live plugin enabling |
| `-h`, `--help` | Usage |

## Fresh machine vs current machine

- **Fresh PikaOS 4 + niri**: run `./install.sh`, reboot/log into niri, pick a
  wallpaper in Noctalia, then run `./scripts/apply-noctalia.sh` and
  `./scripts/verify.sh` (or simply open Noctalia; it applies templates on
  start). The seeded `settings.toml` falls back to the built-in **Ayu** dark
  palette until a wallpaper is selected.
- **Existing desktop session** (already running niri + Noctalia): the same
  command works live. Active window rules and reload happen through Noctalia's
  config reload; a re-login guarantees everything (cursor, GTK, Qt) picks up
  the new values.

## After installation

1. Reboot or log into niri (needed on a brand-new machine; also required after
   `--with-greeter`).
2. Pick a wallpaper: Noctalia → Wallpaper (no wallpapers are shipped).
3. Run `./scripts/apply-noctalia.sh` to regenerate Noctalia color templates
   and (re)enable plugins if they were not already processed.
4. Run `./scripts/verify.sh`; all checks should be `ok` once templates have
   been applied.
5. Optional: `sudo bash scripts/greeter/verify.sh` and
   `bash scripts/greeter/enable-autosync.sh` for the login screen.

## Keeping the repo in sync with your machine

After you change live configs:

```bash
./scripts/snapshot.sh            # capture live configs back into dotfiles/
./scripts/snapshot.sh --with-rami  # also refresh vendored Rami icons archive
git diff && git commit -am "Update rice"
```

`snapshot.sh` handles the `__HOME__` reverse substitution, re-sanitizes the
Noctalia settings seed (dropping wallpapers/lockscreen widgets/avatar path),
skips symlinks that already point at the repo, and warns if absolute home
paths leaked into `dotfiles/`.

Generated files (`~/.config/niri/noctalia.kdl`, kitty/fuzzel/btop/cava/qt6ct
template outputs, `gtk-*/noctalia.css`) are intentionally **not** captured —
Noctalia recreates them from the settings seed.

## Uninstalling

```bash
./scripts/uninstall.sh                         # remove symlinks into this repo
./scripts/uninstall.sh --restore <backup-dir>  # also restore backed-up files
```

Left in place: downloaded fonts/icons/cursor, the seeded Noctalia settings and
generated files, installed packages. Greeter rollback is separate:
`sudo bash scripts/greeter/rollback.sh` from a TTY (read
[greeter/](../docs/greeter/) first).

## Repo layout

```
install.sh
dotfiles/
  niri/config.kdl, outputs.example.kdl
  kitty/kitty.conf
  gtk-3.0/{gtk.css,gtk-persistant.css,settings.ini}
  gtk-4.0/{gtk.css,gtk-persistant.css,settings.ini}
  qt6ct/qt6ct.conf
  xsettingsd/xsettingsd.conf
  nwg-look/config
  wlogout/{layout,style.css}
  fuzzel/fuzzel.ini
  btop/btop.conf
  cava/config
  home/gtkrc-2.0, home/icons/default/index.theme
  noctalia/{settings.toml.tmpl,colors.json,colorschemes/*/*.json}
assets/rami-icons.tar.gz
packages/pikaos.lock
versions.lock
scripts/{packages,assets,dotfiles,apply-noctalia,verify,snapshot,uninstall}.sh
scripts/lib/{common.sh,sanitize_noctalia.py}
scripts/greeter/{install,verify,rollback,enable-autosync}.sh
docs/{install,theming,keybindings,packages,troubleshooting}.md
docs/greeter/{INSTALL,MAINTENANCE,STATUS,TROUBLESHOOTING}.md
```
