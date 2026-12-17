# Maintenance and updates

## Will the greeter receive updates?

**Yes.** `noctalia-greeter` is installed from the community Noctalia APT
repository, and the specific pin (`Pin-Priority: 990`) allows it to upgrade
through normal system updates:

```bash
sudo apt update
sudo apt upgrade
```

The repository is generated from tagged releases (currently `1.7.2-2~bpo13+1`
for the trixie-backports suite). New releases appear there and `apt` will offer
them. You do not need to rebuild or re-add the repo.

`fonts-noctalia-tabler` also upgrades from the same repo.

### Why updates stay safe

The wildcard pin (`Pin-Priority: 100`) keeps the Noctalia repo from supplying
any other package. In particular, Pika's `noctalia` shell package (priority 450)
is never replaced by the repo's `noctalia 5.8.0-2+deb13u1`.

### Check what will happen

```bash
apt-cache policy noctalia noctalia-greeter
apt list --upgradable 2>/dev/null | grep -E 'noctalia|greetd'
```

Expected: `noctalia` from PikaOS, `noctalia-greeter` from
`pkg.noctalia.dev` (trixie-backports).

### After a greeter update

Reboot, or restart greetd **from a TTY** (never from the live niri session):

```bash
sudo systemctl restart greetd
```

A greeter update does not rewrite `greeter.toml` or `sync.toml`.

### If PikaOS packages the greeter later

A Pika build would use a `-101pikaN` suffix, which sorts higher than
`1.7.2-2~bpo13+1`. If Pika starts shipping `noctalia-greeter`, `apt` will
prefer the Pika package (or you can install it explicitly), and you can then
retire the third-party repo:

```bash
sudo rm -f /etc/apt/sources.list.d/noctalia-trixie.sources
sudo rm -f /etc/apt/preferences.d/50-noctalia-greeter
sudo apt update
```

Do not remove the repo until the Pika package is actually available and
installed.

### Keyring rotations

The repo is verified by `nickh-archive-keyring`. If `apt update` reports an
expired or unknown key, reinstall the current keyring:

```bash
wget -O /tmp/nickh-archive-keyring.deb https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb
sudo dpkg -i /tmp/nickh-archive-keyring.deb
```

## Auto-Sync Greeter

Noctalia v5 keeps GUI/IPC-written overrides in
`~/.local/state/noctalia/settings.toml` (this file wins over
`~/.config/noctalia/*.toml`). The relevant table is:

```toml
[shell.greeter_sync]
auto_sync = true
# privilege_command = ""   # optional; empty means auto-detect pkexec
```

Enable or verify it with the running shell:

```bash
noctalia msg config-set shell.greeter_sync.auto_sync true
noctalia msg config-get shell.greeter_sync.auto_sync
```

Then seed the greeter once:

```bash
noctalia msg greeter-sync
```

`auto_sync` only arms future changes (wallpaper, palette, theme mode, shell
font); it does not sync immediately. Corner-radius-only changes also need an
explicit `greeter-sync`. The UI is under **Settings → Lock Screen → Noctalia
Greeter** in Noctalia 5.8.0 (some docs still call it **Settings → Security**).
The page and the IPC command only exist while the greeter helper is installed.

The synced result lands in `/var/lib/noctalia-greeter/sync.toml`. Because
`greeter.toml` does not pin `[appearance].scheme`, that synced scheme is what
the login screen uses.

## Keeping appearance sync working

- The shell (`noctalia`, Pika build) and the greeter (Noctalia repo) are both
  v5.x-era packages. Sync requires Greeter ≥ 1.5.0 and a Noctalia release after
  5.0.1; this setup is well past both.
- Keep the shell updated through PikaOS and the greeter through its repo.
- If a future shell update changes the sync protocol, update the greeter too
  before relying on Auto-Sync.
- The greeter's copy of JetBrainsMono Nerd Font lives in
  `/usr/share/fonts/truetype/JetBrainsMono`. If you update the font in
  `~/.local/share/fonts`, re-run `scripts/greeter/install.sh` (or copy the base
  `JetBrainsMonoNerdFont-*.ttf` files again) and run `sudo fc-cache -f`.
- The cursor theme is likewise a system copy in `/usr/share/icons`. If you
  change the Oreo theme in your home, re-run `scripts/greeter/install.sh` to refresh it.

## Backups

Every `scripts/greeter/install.sh` run writes to
`/var/backups/noctalia-greeter-setup/<timestamp>/`:

- `system-state.txt` — DM link, default DM, versions
- `candidates.txt` — APT candidate gate results
- `apt-simulation.txt`, `apt-install.log`
- copies of `greeter.toml`, `/etc/pam.d/greetd`, `/etc/X11/default-display-manager`
- `verification.txt`

Prune old backups as needed; they are small.

## Re-running the installer

`sudo bash scripts/greeter/install.sh` is idempotent, but it **rewrites** `greeter.toml` with the
managed session/cursor values. It backs up the previous file first. If you have
hand-edited the config, copy your changes back after the run.

## Removing the greeter completely

Only after switching back to GDM:

```bash
sudo bash scripts/greeter/rollback.sh
sudo reboot
# after confirming GDM works:
sudo apt-get remove --purge noctalia-greeter greetd
sudo rm -f /etc/apt/sources.list.d/noctalia-trixie.sources
sudo rm -f /etc/apt/preferences.d/50-noctalia-greeter
sudo rm -rf /var/lib/noctalia-greeter
sudo apt update
```

Keep `/var/backups/noctalia-greeter-setup` until you are satisfied.
