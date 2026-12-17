# Troubleshooting

## Installer aborts on a non-PikaOS system

```
ERROR: This installer targets PikaOS 4 (ID=pika). Detected: ...
```

The setup depends on PikaOS-specific packages (`niri`, `noctalia`,
`noctalia-qs`, `xwayland-satellite`, Pika builds of `swww`, `nwg-look`,
`adw-gtk3-theme`, etc.) and the PikaOS PPA. Only PikaOS 4 (Debian trixie
base) is supported. See [install.md](install.md#requirements).

## "The PikaOS PPA (ppa.pika-os.com) is not configured"

The installer checks `apt-cache policy niri` for `ppa.pika-os.com`. Add the
PikaOS repo/PPA first (see PikaOS docs / `/etc/apt/sources.list.d/`), run
`sudo apt update`, then re-run `./install.sh`.

## `niri validate` fails after install

- `~/.config/niri/outputs.kdl` must exist and be included by
  `config.kdl`; `install.sh` writes it. Run `niri validate` for the exact
  error.
- If you supplied a custom `--outputs FILE`, make sure its output blocks use
  valid output names (`niri msg outputs` lists them).
- `~/.config/niri/noctalia.kdl` is a placeholder comment until Noctalia runs;
  it is still valid KDL. If Noctalia is running, re-apply templates:
  `noctalia msg templates-apply`.

## Verification warns about empty generated files

Expected before the first Noctalia template apply:

```
WARN placeholder/empty .config/kitty/themes/noctalia.conf
...
```

Log into niri (or run `./scripts/apply-noctalia.sh` in a live Noctalia
session), then re-run `./scripts/verify.sh`. If files stay empty while
Noctalia is running, inspect `~/.cache/noctalia/noctalia.log` for template
errors and confirm `[theme.templates] builtin_ids` includes
`btop cava kitty niri qt gtk3 gtk4` in
`~/.local/state/noctalia/settings.toml`.

## "Noctalia is not running in this session"

`apply-noctalia.sh` / `verify.sh` detect Noctalia by IPC
(`noctalia msg color-scheme-get`). From a TTY or a plain terminal without
Noctalia running, live checks are skipped by design. Log into niri, then run:

```bash
./scripts/apply-noctalia.sh
./scripts/verify.sh
```

On a brand-new install, Noctalia applies its templates automatically on first
login; the manual command is only needed if something was skipped.

## Plugins are not enabled (warnings in verify)

`apply-noctalia.sh` enables a plugin only if it is already present in
`noctalia msg plugins list` (from the plugin store). Install
`nightwatch75/file-search`, `noctalia/wallhaven`, `conqazht/share-wifi` and
`ycf/mawaqit` in the Noctalia plugin store, then re-run
`./scripts/apply-noctalia.sh`. There is no CLI install subcommand in
Noctalia 5.8.0.

### Mawaqit / Wallhaven CPU-budget timeouts (optional patches)

On the original workstation, two Noctalia plugins were patched to avoid
Noctalia's Lua CPU-budget timeouts:

- Wallhaven: coalesce renders and run decode/filter/render/thumbnail queue as
  separate frame-tick stages.
- Mawaqit: use the ~1 KB daily timings endpoint instead of the ~39 KB month
  calendar (no offline month cache).

These patches live only on the original machine (`~/.local/state/noctalia/patches/`)
and are **not** shipped in the repo. If you see `exceeded its CPU budget` in
`~/.cache/noctalia/noctalia.log`, update the plugins or recreate the patches
against the current plugin versions.

## Noctalia looks like Ayu / no wallpaper after install

Wallpapers are intentionally not included. The sanitized seed sets
`theme.source = "builtin"` and `builtin = "Ayu"` so the shell has a valid
palette. Pick a wallpaper in Noctalia (or copy your own into
`~/Pictures/Wallpapers`); Noctalia derives the palette from it and regenerates
`noctalia.kdl` / GTK / Qt / kitty / btop / cava themes.

## `outputs.kdl` has no monitor blocks / wrong layout

`install.sh` only detects monitors when niri is live (`niri msg -j outputs`).
If installed from a TTY, it writes a placeholder. Either:

- copy `dotfiles/niri/outputs.example.kdl` (the original laptop + external
  layout) as a template, or
- run `niri msg outputs` inside niri and add `output "NAME" { ... }` blocks.

Then `./install.sh --force-outputs` (or edit the file directly) and run
`niri validate`. In an active session, `niri msg` reloads config
automatically when the file changes.

## Fonts missing or wrong in kitty/GTK

- Check registration: `fc-list | grep -iE 'Lilex|JetBrainsMono Nerd Font'`.
- Both fonts live in `~/.local/share/fonts/{JetBrainsMono,Lilex}`. Refresh
  with `fc-cache -f ~/.local/share/fonts` and re-login if apps were already
  running.
- kitty uses `Lilex`; it is installed by `scripts/assets.sh`. If Lilex is
  missing, kitty silently falls back to a default sans.
- If `fc-list` already finds them but gsettings still shows old values, the
  `gsettings` block in `verify.sh` reflects the live session; log out/in or
  apply via dconf/gsettings.

## Cursor or icon theme not applied

- Verify symlinks/config: `./scripts/verify.sh` checks icon dirs, qt6ct
  path, wlogout lock action and gsettings.
- Cursor: configured in niri (`cursor { xcursor-theme
  "oreo_spark_orange_cursors" }`), `~/.icons/default/index.theme`,
  GTK3/4 `settings.ini`, `~/.gtkrc-2.0`, `xsettingsd.conf`. Some clients
  cache cursor at startup — log out/in.
- Icons: GTK3 uses `Adwaita` (system), GTK4 uses `rami`, Qt uses `kora`.
  This mapping is intentional, not a bug.
- Noctalia's own gsettings icon key may show `rami` even though GTK3's
  `settings.ini` says `Adwaita`.

## `qt6ct` colors are wrong / path points to another user

`qt6ct.conf` is rendered from a template with `__HOME__`. If you see
`__HOME__` in `~/.config/qt6ct/qt6ct.conf` or `~/.gtkrc-2.0`, re-run
`./install.sh` (or `./scripts/dotfiles.sh`). `verify.sh` flags unrendered
templates.

## wlogout lock button does nothing / uses pikabar-lock

The repo's `dotfiles/wlogout/layout` uses `"action": "noctalia-lock"`.
`scripts/snapshot.sh` would overwrite it if the live file still contains the
old `pikabar-lock`; update the live file before snapshotting (or fix it in the
repo after review).

## `verify.sh` reports gsettings as warnings from a TTY

Not every session bus is reachable from a TTY; gsettings checks are
best-effort. Run `./scripts/verify.sh` from a niri terminal for the full
picture.

## `apply-noctalia.sh` says "templates-apply failed"

Look at `~/.cache/noctalia/noctalia.log`. Common causes: Noctalia just
started and is still loading; a malformed `settings.toml` (re-check with
`python3 -c "import tomllib;tomllib.load(open('$HOME/.local/state/noctalia/settings.toml','rb'))"`);
or the theme template list was changed in the settings UI. Re-run
`noctalia msg templates-apply` after login.

## Greeter problems (black screen, wrong session, keyring, sync)

The greeter is optional and has its own deep troubleshooting guide in
[greeter/TROUBLESHOOTING.md](greeter/TROUBLESHOOTING.md). Hard rules before
touching it:

- Never `systemctl stop` / `disable --now gdm` or `systemctl start greetd`
  from the live niri session. Use a TTY (`Ctrl+Alt+F2`) or reboot.
- Never remove the APT pin `/etc/apt/preferences.d/50-noctalia-greeter`;
  it stops the Noctalia repo from replacing Pika's `noctalia` package.
- Roll back from a TTY with `sudo bash scripts/greeter/rollback.sh` then
  `sudo reboot`.

## After a fresh install, some apps still use old colors

GTK/Qt/kitty caches and the shell theme apply on startup; a re-login (or
`noctalia msg config-reload` + `noctalia msg templates-apply`) fixes it. On a
fresh machine, reboot so greetd/gdm, niri, portals and the user session are
all clean.

## Inspecting the installer without changing anything

```bash
./install.sh --dry-run --with-greeter
./scripts/snapshot.sh --dry-run
./scripts/uninstall.sh --dry-run
```

Backups from real runs live under
`~/.local/state/niri-noctalia-setup/backups/<timestamp>/files/`; restore with
`./scripts/uninstall.sh --restore ~/.local/state/niri-noctalia-setup/backups/<timestamp>`.
