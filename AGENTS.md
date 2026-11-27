# AGENTS.md — Workstation login stack notes

This folder documents the Noctalia Greeter installation on this PikaOS 4
workstation. It is the canonical place for agent/human instructions about the
login stack. Read this before changing the display manager, greetd, PAM, or
Noctalia appearance sync.

## Machine facts

| Item | Value |
|---|---|
| OS | PikaOS 4 "nest", Debian sid base |
| Kernel | `7.3.5-pikaos` (x86_64) |
| Desktop | Wayland, `niri` |
| Shell | Noctalia v5 (`noctalia` package, Pika build) |
| GPU | Intel Skylake-U / i915 only |
| Display | Single internal `eDP-1`, 1366x768, scale 1 |
| Secure Boot | Disabled |
| Root filesystem | ext4, no LUKS |
| User | `unisjy` (uid 1000, groups include `sudo`, `video`, `input`) |
| Old DM | GDM (`gdm3`), kept installed as the rollback path |
| New DM | greetd + Noctalia Greeter 1.7.1 (Noctalia APT repo, trixie-backports) |
| Greeter account | `_greetd` (Debian greetd sysusers account) |
| State dir | `/var/lib/noctalia-greeter` (owner `_greetd`, mode 0750) |
| Greeter config | `/var/lib/noctalia-greeter/greeter.toml` |
| Greetd config | `/etc/greetd/noctalia-greeter.toml` (via systemd drop-in) |
| VT | greetd uses VT7 |

## Hard rules

1. **Never run `systemctl disable --now gdm` / `stop gdm` from the live niri
   session.** GDM owns the current session; stopping it logs you out mid-task.
   Use `systemctl disable gdm` (no `--now`) and reboot.
2. **Never start greetd from the live niri session.** It needs DRM/VT ownership
   and will fight the running compositor. Test after a reboot.
3. **Do not add the Noctalia `unstable`/sid suite on this machine.** Its
   `noctalia-greeter` requires `libjxl0.13`; PikaOS has `libjxl0.11`. Use the
   `trixie` + `trixie-backports` repo configured by `install.sh`.
4. **Do not remove the APT pin** at `/etc/apt/preferences.d/50-noctalia-greeter`.
   Pika pins its own repo at priority 450. Without the pin, the Noctalia repo
   (priority 500) can replace Pika's `noctalia` package and break the shell.
5. **Do not pin `[appearance].scheme` in `greeter.toml`** while Auto-Sync is
   enabled. `greeter.toml` wins over `sync.toml`, so a pinned scheme would
   prevent the synced colours from appearing. Leave it absent.
6. **Do not point the greeter cursor at `~/.local/share/icons`.** The greeter
   runs as `_greetd`. `install.sh` copies the Oreo cursor theme to
   `/usr/share/icons` for this reason.
7. **Do not loosen `/var/lib/noctalia-greeter` permissions.** It is 0750 and
   owned by `_greetd`; use `sudo` to read `greeter.toml`/`sync.toml`.
8. **Do not re-add a scheme pick override in PAM or config** without reading
   the Noctalia docs. The current setup is: greetd PAM + GNOME Keyring unlock +
   passwordless appearance sync for `unisjy`.
9. **Do not remove the system font copy** at
   `/usr/share/fonts/truetype/JetBrainsMono`. The synced shell font lives in the
   user's home, which `_greetd` cannot read; `install.sh` copies the base
   `JetBrainsMonoNerdFont-*.ttf` family system-wide so the greeter matches the
   shell. The full 223 MB Nerd Font tree is *not* copied — only the base family.
10. **Do not `systemctl start greetd` to "test" it** and do not stop GDM from
    the live session. The greeter is verified after a reboot or from a TTY.

## Important paths

```
/etc/apt/sources.list.d/noctalia-trixie.sources      # Noctalia APT repo
/etc/apt/preferences.d/50-noctalia-greeter          # keeps Pika's noctalia
/etc/greetd/noctalia-greeter.toml                   # VT7, _greetd, session wrapper
/usr/lib/systemd/system/greetd.service.d/noctalia-greeter.conf
/etc/systemd/system/display-manager.service         # must point at greetd.service
/etc/X11/default-display-manager                    # must contain /usr/sbin/greetd
/etc/pam.d/greetd                                   # has pam_gnome_keyring lines
/var/lib/noctalia-greeter/greeter.toml              # admin config, no scheme pin
/var/lib/noctalia-greeter/sync.toml                 # Noctalia Sync writes here
/usr/share/icons/oreo_spark_orange_cursors/         # system copy for greeter
/usr/share/fonts/truetype/JetBrainsMono/            # system font copy for greeter
~/.local/state/noctalia/settings.toml               # v5 shell overrides (auto_sync)
/var/backups/noctalia-greeter-setup/<timestamp>/    # install backups/logs
```

## Verification

```bash
# APT candidates: noctalia must stay on 5.6.0-101pika1 or newer Pika build
apt-cache policy noctalia noctalia-greeter fonts-noctalia-tabler

# Boot wiring
readlink -f /etc/systemd/system/display-manager.service   # greetd.service
cat /etc/X11/default-display-manager                      # /usr/sbin/greetd
systemctl is-enabled greetd gdm                           # greetd ok, gdm disabled

# Full check (also reads the state dir)
sudo bash verify.sh

# Greeter log
journalctl -u greetd -b | grep noctalia-greeter
```

## Recovery

From a TTY (`Ctrl+Alt+F2`), log in and run:

```bash
sudo bash rollback.sh
sudo reboot
```

`rollback.sh` stops/disables greetd, re-enables GDM, restores
`display-manager.service` and `/etc/X11/default-display-manager`.

## Update policy

- `noctalia-greeter`: updates come from the Noctalia APT repo via normal
  `apt update && apt upgrade`; the pin allows greeter upgrades.
- `noctalia` (shell): updates must come from PikaOS. Do not let the Noctalia
  repo replace it.
- Keep shell and greeter reasonably close in version for appearance sync.
- After a greeter update, reboot (or restart greetd from a TTY, never from the
  live desktop).
