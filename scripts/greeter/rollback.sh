#!/usr/bin/env bash
# Revert to GDM. Run as root, preferably from a TTY (Ctrl+Alt+F2).
#   sudo bash scripts/greeter/rollback.sh
# Then reboot.
set -euo pipefail

[[ ${EUID} -eq 0 ]] || { echo "Run as root: sudo bash $0" >&2; exit 1; }

echo "Stopping and disabling greetd..."
systemctl stop greetd.service 2>/dev/null || true
systemctl disable greetd.service 2>/dev/null || true

echo "Re-enabling GDM..."
systemctl enable gdm.service 2>/dev/null || true
echo /usr/sbin/gdm3 > /etc/X11/default-display-manager
ln -sf /usr/lib/systemd/system/gdm.service /etc/systemd/system/display-manager.service

echo
echo "Current state:"
printf 'display-manager -> %s\n' "$(readlink -f /etc/systemd/system/display-manager.service)"
printf 'default-x-display-manager: %s\n' "$(cat /etc/X11/default-display-manager)"
systemctl is-enabled gdm.service greetd.service 2>&1 || true

echo
echo "GDM restored. Reboot now: sudo reboot"
echo "Do not start gdm from inside the live niri session."
echo
echo "Optional full removal later:"
echo "  sudo apt-get remove --purge noctalia-greeter greetd"
echo "  sudo rm -f /etc/apt/sources.list.d/noctalia-trixie.sources"
echo "  sudo rm -f /etc/apt/preferences.d/50-noctalia-greeter"
