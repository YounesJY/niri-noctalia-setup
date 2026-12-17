# Troubleshooting

## First response: get a TTY

`Ctrl+Alt+F2` switches to a text console (getty is on VTs 1–6; greetd uses
VT7). Log in as `unisjy`, then inspect logs or run `scripts/greeter/rollback.sh`.

If the greeter appears but login fails, the TTY is still the fastest path.

## Logs

```bash
journalctl -u greetd -b | grep noctalia-greeter
journalctl -u greetd -b --no-pager | tail -60
```

For temporary verbose logging, edit `/etc/greetd/noctalia-greeter.toml`:

```toml
[default_session]
command = "env NOCTALIA_GREETER_LOG=stderr WLR_LOG=info /usr/bin/noctalia-greeter-session"
user = "_greetd"
```

Remove the `env ...` part afterwards. greetd does not accept bare environment
assignments in `command`.

## Black or blank screen after reboot

1. TTY in, then check the log above.
2. Confirm the state dir and ownership:

```bash
ls -ld /var/lib/noctalia-greeter          # drwxr-x--- _greetd _greetd
sudo noctalia-greeter-apply-appearance --setup-system
sudo chown -R _greetd:_greetd /var/lib/noctalia-greeter
sudo chmod 0750 /var/lib/noctalia-greeter
```

3. Confirm the display-manager wiring:

```bash
readlink -f /etc/systemd/system/display-manager.service   # greetd.service
cat /etc/X11/default-display-manager                      # /usr/sbin/greetd
systemctl is-enabled greetd gdm
```

4. If GDM is also still wanted by the boot target, disable it again:

```bash
sudo systemctl disable gdm.service
```

This is Intel Skylake-U, not Meteor Lake. The documented
`i915.enable_psr2_sel_fetch=0` workaround is for a different PSR2 issue and is
not expected to be needed here.

## Greeter exits / “Failed to spawn client”

The greetd command must be the **session wrapper**, not the client:

```bash
grep -R . /usr/lib/systemd/system/greetd.service.d/
grep -n command /etc/greetd/noctalia-greeter.toml
```

Expected: `command = "/usr/bin/noctalia-greeter-session"` and the drop-in
`ExecStart=greetd --config /etc/greetd/noctalia-greeter.toml`.

## Keyring asks for a password after login

The setup adds these lines to `/etc/pam.d/greetd`:

```
auth    optional    pam_gnome_keyring.so
session optional    pam_gnome_keyring.so auto_start
```

Check:

```bash
grep -n pam_gnome_keyring /etc/pam.d/greetd
```

Auto-unlock additionally requires the **Login** keyring password to match the
account password. GDM was unlocking it before, so this normally already holds.
If the keyring password was changed separately, update it in Seahorse
(“Passwords and Keys”).

A fingerprint/smartcard-only login cannot unlock a password-based keyring; a
separate prompt is expected.

## Appearance Sync does nothing / colours not on the greeter

1. Confirm the helper and versions:

```bash
dpkg-query -W -f='${Package} ${Version}\n' noctalia noctalia-greeter
noctalia-greeter passwordless-sync status unisjy
```

2. In Noctalia: **Settings → Lock Screen → Noctalia Greeter → Sync Now**, then
   enable **Auto-Sync Greeter** (Noctalia's own docs for 5.8.0 use Lock Screen;
   the greeter docs still say Security). Or use the CLI:
   ```bash
   noctalia msg config-set shell.greeter_sync.auto_sync true
   noctalia msg config-get shell.greeter_sync.auto_sync
   noctalia msg greeter-sync
   ```
   The override is stored in `~/.local/state/noctalia/settings.toml` under
   `[shell.greeter_sync] auto_sync = true`.
   If `greeter-sync` answers `error: unknown command`, the shell was started
   before the greeter was installed. Restart the shell (log out/in, reboot, or
   restart the `noctalia` process). `config-set auto_sync true` works either way.
3. Log out (or reboot) to see the result on the greeter.
4. Important: `greeter.toml` must **not** pin `[appearance].scheme`. Check:

```bash
sudo grep -n -A2 '\[appearance\]' /var/lib/noctalia-greeter/greeter.toml
```

If a scheme is pinned there, remove it; `greeter.toml` wins over `sync.toml`.

5. The synced font must be installed system-wide (not only in `~/.local/share/fonts`)
   for the greeter account to see it.

If passwordless sync fails, Sync Now still works with a Polkit password prompt.
`pkexec` and a Polkit agent (`polkit-mate-authentication-agent-1`) are present.

## Cursor theme is wrong or missing

The greeter runs as `_greetd` and cannot rely on themes in the user's home. The
installer copies the theme:

```bash
ls -ld /usr/share/icons/oreo_spark_orange_cursors/cursors
sudo grep -A3 '\[cursor\]' /var/lib/noctalia-greeter/greeter.toml
```

Expected: `theme = "oreo_spark_orange_cursors"`, `size = 24`. If the theme was
missing at install time, the installer falls back to `Adwaita`; copy the Oreo
theme and re-run `scripts/greeter/install.sh` (or edit the config).

The theme name is the directory name, case-sensitive — not the display name.

## Greeter uses a different font than the shell

Sync writes `font_family` into `sync.toml`, but `_greetd` can only see fonts
under `/usr/share/fonts` (or its own config). The installer copies the base
JetBrainsMono Nerd Font family system-wide:

```bash
ls -ld /usr/share/fonts/truetype/JetBrainsMono
sudo runuser -u _greetd -- fc-match "JetBrainsMono NF SemiBold"
```

Expected: a `JetBrainsMonoNerdFont-*.ttf` match. If not, copy the base
`JetBrainsMonoNerdFont-*.ttf` files from `~/.local/share/fonts/JetBrainsMono`
and run `sudo fc-cache -f`. Do not copy the whole 223 MB tree; the base family
is enough.

## Wrong session selected

`greeter.toml` sets `[session] default = "Niri"`. To change it, use the exact
`Name=` from:

```bash
noctalia-greeter sessions
```

Precedence: command-line `--session` > `[session].default` > last used session
in `sync.toml` > first discovered session.

## Both GDM and greetd appear / GDM starts anyway

GDM starts through the alias even when its unit is “disabled”:

```bash
readlink -f /etc/systemd/system/display-manager.service
# must be /usr/lib/systemd/system/greetd.service
sudo systemctl disable gdm.service
```

Do not run `systemctl start gdm` from the live niri session to “test” it.

## “Login service stopped responding”

greetd did not answer within the auth watchdog (default 60 s). Check the journal
for a stuck PAM module (fingerprint readers are a common cause), then:

```bash
sudo systemctl restart greetd   # from a TTY
```

You can raise `[auth].request_timeout` in `greeter.toml` if needed.

## Recovering the previous setup

```bash
sudo bash scripts/greeter/rollback.sh
sudo reboot
```

This restores GDM and the `display-manager.service` alias. GDM was never
removed, so no packages need reinstalling.

## If the TTY is unusable

Use `Ctrl+Alt+F3`/`F4` as alternates. If the compositor has fully wedged the
VT switch, reboot with the power button; the system will boot either into the
greeter or (after `scripts/greeter/rollback.sh`) into GDM. Because the changes are file/package
based, a normal reboot recovers to one of the two display managers.
