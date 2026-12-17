# Installation details

## Result

GDM is replaced at boot by **greetd** running **Noctalia Greeter**. GDM remains
installed and disabled for rollback. The current niri session is not touched
until reboot.

## Packages

| Package | Version | Source |
|---|---|---|
| `greetd` | `0.10.3-7` | PikaOS (`pika/nest`) |
| `noctalia-greeter` | `1.7.2-2~bpo13+1` | Noctalia APT repo, `trixie-backports` |
| `fonts-noctalia-tabler` | `5.8.0-2+deb13u1` | Noctalia APT repo, `trixie` |
| `libwlroots-0.20` | `0.20.2-1` | PikaOS |
| `libjxl0.11` | `0.11.2-5.1` | PikaOS (already installed) |
| `noctalia` | `5.8.0-101pika1` | PikaOS (must not be replaced) |

## Why trixie-backports and not sid/unstable

The Noctalia `unstable` build depends on `libjxl0.13`, which PikaOS does not
provide. The `trixie-backports` build depends on `libjxl0.11` and
`libwlroots-0.20`, which are available here. Do not add the unstable suite.

## APT repository and pin

`/etc/apt/sources.list.d/noctalia-trixie.sources` is the upstream file; it
enables both `trixie/` and `trixie-backports/` as flat repositories.

`/etc/apt/preferences.d/50-noctalia-greeter`:

```
Package: noctalia-greeter noctalia-greeter-dbgsym fonts-noctalia-tabler
Pin: origin pkg.noctalia.dev
Pin-Priority: 990

Package: *
Pin: origin pkg.noctalia.dev
Pin-Priority: 100
```

PikaOS pins `pika/nest` at **450**. The wildcard pin at 100 keeps the Noctalia
repo from supplying `noctalia`, `noctalia-data`, `luciole`, `umbriel`, etc. The
specific pin at 990 lets `noctalia-greeter` and its font upgrade normally.

## Install script flow

`scripts/greeter/install.sh` does the following, aborting on the safety gates:

1. Records the current DM state and backs up `greeter.toml`/PAM if present to
   `/var/backups/noctalia-greeter-setup/<timestamp>/`.
2. Installs the `nickh-archive-keyring` package and the Noctalia sources file.
3. Writes the APT pin.
4. `apt-get update`.
5. Gate: `noctalia` candidate must not contain `deb13`; greeter candidate must
   be the `~bpo13` build; fonts must be available.
6. Simulation gate: abort if apt would remove packages or replace
   `noctalia` with a bracket upgrade (`Inst noctalia [...]`).
7. Removes the existing `display-manager.service` alias (backed up) so greetd's
   postinst can create its own, then `systemctl disable gdm.service` (does not
   stop it).
8. Installs `noctalia-greeter` non-interactively.
9. Writes `/etc/X11/default-display-manager` = `/usr/sbin/greetd`, enables
   `greetd.service`, and points `display-manager.service` at it.
10. Runs `noctalia-greeter-apply-appearance --setup-system`, then enforces
    owner `_greetd:_greetd` and mode 0750 on `/var/lib/noctalia-greeter`.
11. Copies `oreo_spark_orange_cursors` from the user's home to
    `/usr/share/icons` (root-owned, world-readable).
12. Copies the base `JetBrainsMonoNerdFont-*.ttf` family to
    `/usr/share/fonts/truetype/JetBrainsMono` and runs `fc-cache`, so the
    synced shell font is visible to `_greetd`.
13. Writes `/var/lib/noctalia-greeter/greeter.toml` with `[session] default =
    "Niri"` and the cursor theme. No `[appearance].scheme`.
14. Adds GNOME Keyring unlock lines to `/etc/pam.d/greetd`.
15. Runs `noctalia-greeter passwordless-sync enable unisjy`.
16. Prints a verification summary and the reboot instruction.

## What the Debian package wires automatically

The greeter package ships:

- `/etc/greetd/noctalia-greeter.toml` — VT7, `command =
  /usr/bin/noctalia-greeter-session`, `user = _greetd`
- `/usr/lib/systemd/system/greetd.service.d/noctalia-greeter.conf` — overrides
  greetd's `ExecStart` to use that file
- `/var/lib/noctalia-greeter` — state directory, chowned to `_greetd` in
  `postinst`

Do not edit `/etc/greetd/config.toml` (the stock greetd file); the drop-in
bypasses it.

## Manual equivalent

If the script is not used, the essential commands are:

```bash
sudo rm -f /etc/systemd/system/display-manager.service   # let greetd own the alias
sudo systemctl disable gdm.service
sudo apt install noctalia-greeter          # choose greetd if debconf asks
echo /usr/sbin/greetd | sudo tee /etc/X11/default-display-manager
sudo ln -sf /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service
sudo systemctl enable greetd.service
sudo noctalia-greeter-apply-appearance --setup-system
sudo chown -R _greetd:_greetd /var/lib/noctalia-greeter
sudo chmod 0750 /var/lib/noctalia-greeter
```

Then add the cursor theme, system font, PAM keyring lines, and `greeter.toml`
from `scripts/greeter/install.sh`. The cursor must be under `/usr/share/icons` and the font
under `/usr/share/fonts`, because `_greetd` cannot read your home directory.

## First boot

1. Reboot: `sudo reboot`.
2. The Noctalia greeter should appear on VT7 with **Niri** selected, using the
   synced palette/wallpaper, the Oreo cursor, and the JetBrainsMono font.
3. Log in. Check the keyring does not prompt.
4. In Noctalia confirm **Settings → Lock Screen → Noctalia Greeter** shows
   **Auto-Sync Greeter** enabled (some docs call this **Settings → Security**).
   From a terminal (no sudo):
   ```bash
   bash scripts/greeter/enable-autosync.sh
   ```
   This sets `shell.greeter_sync.auto_sync = true` in
   `~/.local/state/noctalia/settings.toml` and requests a sync.
   On this build the setting and the first sync were already done before the
   reboot — see `STATUS.md`.
5. Log out and confirm the synced wallpaper/palette appears on the greeter.

## Verification

```bash
sudo bash scripts/greeter/verify.sh
journalctl -u greetd -b | grep noctalia-greeter
```

Expected:

```
display-manager -> /usr/lib/systemd/system/greetd.service
default-x-display-manager: /usr/sbin/greetd
greetd: enabled (or alias)
gdm: disabled
noctalia-greeter 1.7.2-2~bpo13+1
```

## Recovery

See `TROUBLESHOOTING.md` and `scripts/greeter/rollback.sh`. Keep `Ctrl+Alt+F2` in mind: getty
is still available on VTs 1–6.
