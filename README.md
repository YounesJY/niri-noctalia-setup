# niri + Noctalia setup (PikaOS 4)

One-command, reproducible **minimal** desktop setup for **PikaOS 4** (Debian
trixie base): the [niri](https://github.com/YaLTeR/niri) scrollable-tiling
compositor with the [Noctalia v5](https://docs.noctalia.dev/) shell, plus the
fonts, icon/cursor themes and app configs that make the whole desktop match.

Optionally it also installs the **Noctalia Greeter** (greetd) as the login
screen — see [docs/greeter/](docs/greeter/) for that stack.

```bash
git clone https://github.com/YounesJY/niri-noctalia-setup.git
cd niri-noctalia-setup

./install.sh --dry-run          # preview everything, change nothing
./install.sh                    # packages + fonts/icons/cursor + dotfiles
./install.sh --with-greeter     # ...and Noctalia Greeter as login screen

# log out / reboot into niri, then:
./scripts/apply-noctalia.sh     # apply Noctalia color templates + enable plugins
./scripts/verify.sh
```

No wallpapers are shipped: pick one in Noctalia after logging in. Until then
the shell uses the built-in **Ayu dark** palette.

## What you get

| Piece | What's configured |
|---|---|
| **niri** | Scrollable tiling, `Mod+D` overview, `Mod+W` tabbed columns, consume/expel windows, screenshots, hot corner, focus-follows-mouse, per-output config in a separate `outputs.kdl` |
| **Noctalia v5** | Bar capsule groups, dock, idle/lock, nightlight, control center shortcuts, icon color, wallpaper-derived palette (`wallpaper` / `faithful` or `soft`) once a wallpaper is picked; fallback `builtin` / `Ayu` |
| **Noctalia plugins** | `nightwatch75/file-search`, `noctalia/wallhaven`, `conqazht/share-wifi`, `ycf/mawaqit` (installed from the plugin store by Noctalia) |
| **GTK 3 / 4** | `adw-gtk3-dark`, `noctalia.css` imported after `gtk-persistant.css`, dark preference, `JetBrainsMono Nerd Font Semi-Bold 10` |
| **Qt 6** | `qt6ct` with Noctalia's generated color scheme, `kora` icon theme, `Oxygen` style, forced Wayland DPI |
| **kitty** | `Lilex` 15pt, 0.6 opacity + blur, Noctalia color theme |
| **Extras** | `fuzzel` (Noctalia theme), `wlogout` (uses `noctalia-lock`), `btop` and `cava` (Noctalia themes), `nwg-look` / `xsettingsd` / `~/.gtkrc-2.0` |
| **Fonts** | JetBrainsMono Nerd Font (shell, GTK, greeter source) and Lilex (kitty) |
| **Icons / cursor** | GTK4: **rami**, Qt: **kora**, GTK3: **Adwaita** (kept as-is on purpose), cursor: **oreo_spark_orange_cursors** everywhere |
| **Greeter** (optional) | greetd + Noctalia Greeter on VT7, GDM kept disabled as rollback, GNOME Keyring unlock, appearance auto-sync — see [docs/greeter/](docs/greeter/) |

## Requirements

- **PikaOS 4** (Debian trixie base, `/etc/os-release` `ID=pika`) with the PikaOS
  PPA (`ppa.pika-os.com`) configured, which is where `niri` and `noctalia` come
  from. Other distros are not supported by the installer (see
  [docs/install.md](docs/install.md)).
- A normal user with `sudo`; network access for packages and downloadable
  assets.
- Run `./install.sh` as **your user**, not root. `sudo` is used internally only
  where needed.

## Repository layout

```
install.sh                 # orchestrator (see --help)
dotfiles/                  # symlinked into ~/.config (and ~/.icons) — edit here
  niri/                    # config.kdl + outputs.example.kdl (per-machine outputs NOT tracked)
  kitty/  gtk-3.0/  gtk-4.0/  qt6ct/  xsettingsd/  nwg-look/  wlogout/  fuzzel/  btop/  cava/
  noctalia/                # settings.toml.tmpl (sanitized seed), colors.json, colorschemes/
  home/                    # ~/.gtkrc-2.0, ~/.icons/default/index.theme
assets/                    # vendored rami-icons.tar.gz (no stable upstream found)
scripts/                   # install steps, verify, snapshot, uninstall
  greeter/                 # Noctalia Greeter install / verify / rollback / auto-sync
docs/                      # install, theming, keybindings, packages, troubleshooting
  greeter/                 # greeter docs (INSTALL, MAINTENANCE, STATUS, TROUBLESHOOTING)
packages/pikaos.lock       # apt packages + versions captured on the original machine
versions.lock              # pinned download URLs for fonts / cursor / icons
```

## Installer options

| Flag | Effect |
|---|---|
| `--dry-run` | Print every action; change nothing |
| `--no-packages` | Skip apt |
| `--no-assets` | Skip font / icon / cursor downloads |
| `--with-greeter` | Also run `scripts/greeter/install.sh` (via sudo) |
| `--copy` | Copy dotfiles instead of symlinking |
| `--force-seed-noctalia` | Replace an existing `~/.local/state/noctalia/settings.toml` (backed up) |
| `--force-outputs` | Regenerate `~/.config/niri/outputs.kdl` |
| `--force-assets` | Re-download/reinstall fonts, cursor, icons |
| `--outputs auto\|none\|FILE` | How to build niri `outputs.kdl` (default: detect with `niri msg outputs`) |
| `--skip-plugins` | Don't try to enable Noctalia plugins live |

Every overwritten file is backed up first under
`~/.local/state/niri-noctalia-setup/backups/<timestamp>/files/`.

## How it works

1. **Packages** — installs the 44 packages in [packages/pikaos.lock](packages/pikaos.lock).
2. **Assets** — downloads JetBrainsMono Nerd Font, Lilex, Oreo Spark Orange
   cursors, Kora icons from URLs in [versions.lock](versions.lock); unpacks the
   vendored Rami icons from `assets/`.
3. **Dotfiles** — symlinks config files individually (never directories), so
   generated files and unrelated app configs are untouched.
4. **Noctalia seed** — writes `~/.local/state/noctalia/settings.toml` only if
   absent, from the sanitized template (no monitor-specific lockscreen widget
   placement, no avatar path, no wallpaper paths, `__HOME__` rendered).
5. **Placeholders** — creates empty stubs for files Noctalia's template
   processor normally generates (`niri/noctalia.kdl`, `kitty/themes/noctalia.conf`,
   `fuzzel/themes/noctalia`, `btop/themes/noctalia.theme`, `cava/themes/noctalia`,
   `qt6ct/colors/noctalia.conf`, `gtk-*/noctalia.css`) so nothing breaks before
   the first apply.
6. **niri outputs** — writes `~/.config/niri/outputs.kdl` from detected outputs
   (empty per-output blocks = niri defaults) or from a file you pass.
7. **Apply (live session only)** — reloads Noctalia, runs `templates-apply`,
   enables the four plugins above if they are listed but disabled, and requests a
   greeter sync if greeter auto-sync is on.
8. **Verify** — `./scripts/verify.sh` checks files, `niri validate`, fonts,
   icons, generated templates, gsettings, plugins.

More detail: [docs/install.md](docs/install.md) ·
[docs/theming.md](docs/theming.md) · [docs/keybindings.md](docs/keybindings.md) ·
[docs/packages.md](docs/packages.md) · [docs/troubleshooting.md](docs/troubleshooting.md).

## Updating the repo from your live machine

The repo is a snapshot of this machine. After you tweak your desktop, capture it
back (sanitizing private data automatically):

```bash
./scripts/snapshot.sh          # copies live configs back into dotfiles/
git diff                       # review
git commit -am "Update rice" && git push
```

`snapshot.sh` re-renders `__HOME__` in templated files, re-sanitizes Noctalia
settings, skips generated files, and warns if any home path leaked.
`--with-rami` also refreshes the vendored Rami icons archive.

## Removing / restoring

```bash
./scripts/uninstall.sh                         # remove symlinks pointing into this repo
./scripts/uninstall.sh --restore <backup-dir>  # ...and restore files from a backup
```

Downloaded assets, seeded state, generated files and apt packages are left in
place. Greeter rollback is separate: `sudo bash scripts/greeter/rollback.sh`
(never from the live niri session; read the rules in [docs/greeter/](docs/greeter/) first).

## Greeter

The login-screen stack was the original content of this repo and lives on,
unchanged in behavior, under [docs/greeter/](docs/greeter/) and
`scripts/greeter/`:

```bash
sudo bash scripts/greeter/install.sh     # or: ./install.sh --with-greeter
sudo bash scripts/greeter/verify.sh
sudo bash scripts/greeter/rollback.sh    # from a TTY, restores GDM
```

Key facts: uses `noctalia-greeter` from the Noctalia `trixie-backports` repo
(the sid build needs `libjxl0.13`, unavailable on PikaOS), pins the Noctalia
repo below Pika's own, keeps GDM installed/disabled for rollback, and enables
passwordless greeter appearance sync for your user.

## Not included

- **Wallpapers** (1.7 GB on the original machine) — add your own.
- Browser profiles, SSH/GPG keys, `gh`/git credentials, `~/.config/opencode`,
  shell history, `~/.local/state/noctalia/{state.toml,clipboard,notification_history*,wallhaven,patches}`,
  plugin data/sources.
- Noctalia plugin patches from the original machine (`mawaqit`/`wallhaven`
  CPU-budget fixes) — optional, described in
  [docs/troubleshooting.md](docs/troubleshooting.md).
- `fish` config and autostart entries (machine-specific paths; add your own or
  extend `dotfiles/` + `scripts/dotfiles.sh`).

## License

MIT — see [LICENSE](LICENSE). Third-party assets keep their own licenses
(JetBrainsMono Nerd Font: OFL; Lilex: OFL; Rami/Kora: see their upstream
licenses; Oreo cursors: GPL, by varlesh).
