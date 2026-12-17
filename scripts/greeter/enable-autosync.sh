#!/usr/bin/env bash
# Enable Noctalia's "Auto-Sync Greeter" and trigger the first sync.
# Run as your normal desktop user (no sudo needed):
#   bash scripts/greeter/enable-autosync.sh
#
# Noctalia v5 stores this in ~/.local/state/noctalia/settings.toml as:
#   [shell.greeter_sync]
#   auto_sync = true
set -euo pipefail

command -v noctalia >/dev/null || { echo "noctalia not found" >&2; exit 1; }

if [[ ! -x /usr/bin/noctalia-greeter-apply-appearance ]]; then
  echo "Noctalia Greeter is not installed yet. Run scripts/greeter/install.sh first." >&2
  exit 1
fi

echo "Enabling Auto-Sync Greeter..."
noctalia msg config-set shell.greeter_sync.auto_sync true

printf 'auto_sync = %s\n' "$(noctalia msg config-get shell.greeter_sync.auto_sync)"

echo
echo "Triggering the first appearance sync (wallpaper, palette, layout)..."
if noctalia msg greeter-sync; then
  echo "Sync requested. Log out or reboot to see it on the greeter."
else
  echo "Sync command failed. Check Settings -> Security -> Noctalia Greeter." >&2
  echo "The passwordless Polkit rule can be checked with:" >&2
  echo "  noctalia-greeter passwordless-sync status $(id -un)" >&2
  exit 1
fi
