# Status — as built

Installed and verified on **2026-11-26**. This file records the actual result,
including the two harmless warnings from the package install.

Backup/log directory for this run:
`/var/backups/noctalia-greeter-setup/20261126-071723/`

## Result

| Item | State |
|---|---|
| `greetd` | `0.10.3-7` (PikaOS), **enabled** |
| `noctalia-greeter` | `1.7.2-2~bpo13+1` (Noctalia `trixie-backports`) |
| `fonts-noctalia-tabler` | `5.8.0-2+deb13u1` (Noctalia `trixie`) |
| `noctalia` shell | `5.8.0-101pika1` (PikaOS, **not replaced**) |
| `display-manager.service` | → `/usr/lib/systemd/system/greetd.service` |
| `/etc/X11/default-display-manager` | `/usr/sbin/greetd` |
| GDM | installed, **disabled** (rollback path) |
| Boot path | `graphical.target` wants `display-manager.service` → greetd |
| Greeter session | `[session] default = "Niri"` |
| Greeter cursor | `oreo_spark_orange_cursors`, 24 px, system copy in `/usr/share/icons` |
| Greeter font | `JetBrainsMonoNerdFont-*.ttf` copied to `/usr/share/fonts/truetype/JetBrainsMono` |
| Keyring | `pam_gnome_keyring` auth + session lines in `/etc/pam.d/greetd` |
| Appearance sync | `shell.greeter_sync.auto_sync = true` |
| Passwordless sync | enabled for `unisjy` |
| `sync.toml` | seeded now: scheme `Synced`, palette, wallpapers, output scale/transform |

The live niri session was **not** interrupted. Only the Noctalia shell process
was restarted once (bar/dock), so it would register the `greeter-sync` IPC
command after the greeter package appeared.

## Two warnings from the install (harmless)

1. `warning: Unknown type greetd, skipping line 1` — from the debconf preseed.
   The installer now wires the display manager explicitly, so the preseed was
   removed. No effect on the result.
2. `Failed to preset unit: File '/etc/systemd/system/display-manager.service'
   already exists and is a symlink to gdm3.service` — greetd's postinst could
   not create its alias because GDM's alias was still there. The installer now
   removes the old alias first and rewrites it afterwards. The final state was
   verified correct in this run.

## What is left

1. **Reboot**: `sudo reboot`.
2. The Noctalia greeter should appear on VT7 with the synced palette/wallpaper,
   the Oreo cursor, and **Niri** preselected.
3. Log in; the GNOME Keyring should unlock with the account password.

The first greeter screen should already be themed because `sync.toml` was
seeded before the reboot.

## After reboot

```bash
sudo bash scripts/greeter/verify.sh
journalctl -u greetd -b | grep noctalia-greeter
```

Then, in Noctalia, confirm **Settings → Lock Screen → Noctalia Greeter**
shows Auto-Sync enabled. Future wallpaper/palette/theme/font changes sync
automatically; corner-radius-only changes need **Sync Now**
(`noctalia msg greeter-sync`).

## If something goes wrong

From a TTY (`Ctrl+Alt+F2`):

```bash
sudo bash scripts/greeter/rollback.sh
sudo reboot
```

GDM was never removed.
