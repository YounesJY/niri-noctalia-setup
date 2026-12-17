#!/usr/bin/env bash
# Verify the Noctalia Greeter install. Run as root so the state dir is readable:
#   sudo bash scripts/greeter/verify.sh
set -uo pipefail

echo "== packages"
dpkg-query -W -f='${Package} ${Version}\n' \
  greetd noctalia-greeter fonts-noctalia-tabler noctalia 2>&1 || true

echo
echo "== APT candidates (noctalia must stay on the Pika build)"
apt-cache policy noctalia noctalia-greeter fonts-noctalia-tabler 2>&1 | \
  grep -E '^(noctalia|noctalia-greeter|fonts-noctalia-tabler|  Candidate|  Installed|     [0-9])'

echo
echo "== display manager wiring"
printf 'display-manager -> %s\n' "$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || echo missing)"
printf 'default-x-display-manager: %s\n' "$(cat /etc/X11/default-display-manager 2>/dev/null || echo missing)"
systemctl is-enabled greetd.service gdm.service 2>&1 || true

echo
echo "== greetd drop-in (must use /etc/greetd/noctalia-greeter.toml)"
grep -R . /usr/lib/systemd/system/greetd.service.d/ 2>/dev/null || echo "no drop-in found"

echo
echo "== greeter state"
ls -ld /var/lib/noctalia-greeter 2>&1
if [[ ${EUID} -eq 0 ]]; then
  sed -n '1,120p' /var/lib/noctalia-greeter/greeter.toml 2>&1
  echo "-- sync.toml (if present)"
  sed -n '1,80p' /var/lib/noctalia-greeter/sync.toml 2>&1
  echo "-- synced wallpapers"
  ls -l /var/lib/noctalia-greeter/wallpaper*.jpg 2>&1 || echo "none yet (run: noctalia msg greeter-sync)"
else
  echo "(run as root to read greeter.toml / sync.toml)"
fi

echo
echo "== keyring PAM integration"
grep -n 'pam_gnome_keyring' /etc/pam.d/greetd 2>&1 || echo "not configured"

echo
echo "== cursor theme"
ls -ld /usr/share/icons/oreo_spark_orange_cursors/cursors 2>&1

echo
echo "== greeter font (must be visible to _greetd)"
ls -ld /usr/share/fonts/truetype/JetBrainsMono 2>&1
runuser -u _greetd -- fc-match "JetBrainsMono NF SemiBold" 2>&1 || true

echo
echo "== sessions"
noctalia-greeter sessions 2>&1 || true

echo
echo "== passwordless sync rule"
noctalia-greeter passwordless-sync status unisjy 2>&1 || true

echo
echo "== recent greetd log"
journalctl -u greetd -b --no-pager 2>&1 | tail -40
