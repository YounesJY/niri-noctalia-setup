# Noctalia Greeter on PikaOS 4 + niri

Install and configure the [Noctalia Greeter](https://docs.noctalia.dev/greeter/)
(greetd) as the login screen on **PikaOS 4** with the **niri** Wayland
compositor and **Noctalia v5** as the shell.

The installer keeps the change reversible: GDM stays installed and disabled,
the Noctalia APT repository is pinned so it cannot replace PikaOS packages, and
a one-command rollback restores GDM.

```bash
git clone https://github.com/YounesJY/noctalia-greeter-setup.git
cd noctalia-greeter-setup
sudo bash install.sh
sudo reboot
```

## What you get

- **Noctalia Greeter** on greetd/VT7, default session **Niri**
- **Automatic appearance sync** from Noctalia: colour scheme, wallpaper,
  output layout/scale, and shell font
- **Your cursor theme** available to the greeter user
- **GNOME Keyring auto-unlock** at login, matching GDM's behaviour
- **GDM kept as a rollback path** — nothing is purged
- Scripts for install, verification, rollback, and re-enabling sync

## Tested on

| Item | Value |
|---|---|
| OS | PikaOS 4 "nest" (Debian sid base) |
| Kernel | `7.3.5-pikaos` |
| Desktop | Wayland, niri |
| Shell | Noctalia v5 (`noctalia 5.6.0-101pika1`, Pika build) |
| Greeter | `noctalia-greeter 1.7.1-1~bpo13+1` |
| Display | Intel Skylake-U / i915, single `eDP-1`, 1366×768 |
| Secure Boot | Disabled |
| Disk | ext4, no LUKS |

It should work on similar Debian/Ubuntu + greetd + Wayland setups, but the
package pin and the `libjxl` notes are specific to PikaOS 4.

## Why trixie-backports (and not sid)

PikaOS 4 is Debian **sid** based, but it ships `libjxl0.11`. The Noctalia
**unstable/sid** build of `noctalia-greeter` requires `libjxl0.13`, so it cannot
install. The **trixie-backports** build uses `libjxl0.11` and
`libwlroots-0.20`, both available on PikaOS.

The script adds this APT source:

```
/etc/apt/sources.list.d/noctalia-trixie.sources   # trixie/ + trixie-backports/
```

and this pin:

```
Package: noctalia-greeter noctalia-greeter-dbgsym fonts-noctalia-tabler
Pin: origin pkg.noctalia.dev
Pin-Priority: 990

Package: *
Pin: origin pkg.noctalia.dev
Pin-Priority: 100
```

PikaOS pins its own repo at **450**. Without the wildcard pin at 100, the
Noctalia repo (default 500) could replace PikaOS's `noctalia` shell package.
The specific pin at 990 lets the greeter and its font upgrade normally.

## What the installer does

1. Backs up the current display-manager state to
   `/var/backups/noctalia-greeter-setup/<timestamp>/`.
2. Adds the Noctalia APT repo and the pin above.
3. **Gates** on package policy: `noctalia` must stay on the Pika build, the
   greeter must be the `~bpo13` build, and the APT simulation must not remove or
   downgrade anything.
4. Disables GDM (does **not** stop it, so the live session survives) and lets
   greetd own the `display-manager.service` alias.
5. Installs `noctalia-greeter`, points `/etc/X11/default-display-manager` at
   `/usr/sbin/greetd`, and enables `greetd.service`.
6. Initialises `/var/lib/noctalia-greeter` for the `_greetd` user.
7. Copies the cursor theme to `/usr/share/icons` and the base JetBrainsMono
   Nerd Font family to `/usr/share/fonts/truetype/JetBrainsMono`, because
   `_greetd` cannot read your home directory.
8. Writes `greeter.toml` (default session + cursor) with **no pinned colour
   scheme**, so Noctalia Sync owns the palette.
9. Adds `pam_gnome_keyring` auth/session lines to `/etc/pam.d/greetd`.
10. Enables passwordless appearance sync for your user.

If any step fails before the new boot path is complete, an `ERR` trap restores
the GDM `display-manager.service` link automatically.

## Appearance sync

Noctalia v5 stores overrides in `~/.local/state/noctalia/settings.toml`:

```toml
[shell.greeter_sync]
auto_sync = true
```

Enable it from **Settings → Lock Screen → Noctalia Greeter** (some docs say
**Settings → Security**) or from a terminal:

```bash
noctalia msg config-set shell.greeter_sync.auto_sync true
noctalia msg config-get shell.greeter_sync.auto_sync
noctalia msg greeter-sync          # seed it now
```

The synced result lands in `/var/lib/noctalia-greeter/sync.toml` (palette,
wallpapers, output scale/transform). A hand-written `greeter.toml` still wins
for keys it defines, which is why the installer deliberately leaves
`[appearance].scheme` out.

`auto_sync` reacts to wallpaper, palette, theme-mode, and font changes.
Corner-radius-only changes need an explicit `noctalia msg greeter-sync`.

If `greeter-sync` returns `unknown command`, the shell was started before the
greeter was installed — log out/in or restart the `noctalia` process.

## Updates

`noctalia-greeter` and `fonts-noctalia-tabler` update through normal APT:

```bash
sudo apt update && sudo apt upgrade
apt-cache policy noctalia noctalia-greeter   # sanity check
```

The pin keeps PikaOS's `noctalia` shell package in place. If PikaOS ever ships
its own greeter build (`-101pikaN`), APT will prefer it and you can retire the
third-party repo.

After a greeter update, reboot — or restart greetd **from a TTY**, never from
the live niri session.

## Verify

```bash
sudo bash verify.sh
journalctl -u greetd -b | grep noctalia-greeter
```

Expected:

```
display-manager -> /usr/lib/systemd/system/greetd.service
default-x-display-manager: /usr/sbin/greetd
greetd: enabled
gdm: disabled
noctalia-greeter 1.7.1-1~bpo13+1
```

## Rollback to GDM

From a TTY (`Ctrl+Alt+F2`) if the greeter misbehaves:

```bash
sudo bash rollback.sh
sudo reboot
```

GDM was never removed, so no packages need reinstalling.

## Repository layout

| File | Purpose |
|---|---|
| `AGENTS.md` | Machine facts, hard rules, paths, verification, recovery |
| `STATUS.md` | As-built record of the reference installation |
| `INSTALL.md` | Package logic and install details |
| `MAINTENANCE.md` | Updates, pins, repo lifecycle, font/cursor refresh |
| `TROUBLESHOOTING.md` | Logs, blank screen, keyring, sync, cursor, font |
| `install.sh` | Idempotent root installer |
| `verify.sh` | Post-install checks |
| `rollback.sh` | Restore GDM |
| `enable-autosync.sh` | Enable Auto-Sync and trigger a sync |

Backups and command logs go to
`/var/backups/noctalia-greeter-setup/<timestamp>/`.

## Notes

- Do **not** run `systemctl disable --now gdm` or start greetd from the live
  niri session. Use a reboot or a TTY.
- The greeter runs as `_greetd`; anything it should see (cursor, font,
  wallpaper) must be system-wide or in `/var/lib/noctalia-greeter`.
- The reference machine uses `unisjy` / `Niri`; adjust the session name in
  `install.sh` if yours differs (`noctalia-greeter sessions` lists names).
- `STATUS.md` and `AGENTS.md` intentionally contain machine-specific details
  from the reference installation.

## License

MIT — see [`LICENSE`](LICENSE).
