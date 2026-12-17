#!/usr/bin/env bash
# Install the PikaOS 4 packages this setup needs (see packages/pikaos.lock).
# Called by install.sh; can also be run on its own.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

LOCK="$REPO_DIR/packages/pikaos.lock"
[[ -r "$LOCK" ]] || die "Missing $LOCK"
have apt-get || die "apt-get not found; this installer targets PikaOS 4 / Debian."

if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  if [[ "${ID:-}" != "pika" ]]; then
    die "This installer targets PikaOS 4 (ID=pika). Detected: ${PRETTY_NAME:-unknown}. See docs/install.md."
  fi
else
  warn "Cannot read /etc/os-release; continuing as if PikaOS 4."
fi

policy="$(apt-cache policy niri 2>/dev/null || true)"
if [[ "$policy" != *ppa.pika-os.com* ]]; then
  die "The PikaOS PPA (ppa.pika-os.com) is not configured, so niri/Noctalia cannot be installed. See docs/install.md."
fi

mapfile -t want < <(grep -v '^[[:space:]]*#' "$LOCK" | awk -F'\t' 'NF { print $1 }')
(( ${#want[@]} > 0 )) || die "No packages listed in $LOCK"

is_installed() {
  [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null || true)" == *"install ok installed"* ]]
}

missing=()
for p in "${want[@]}"; do
  is_installed "$p" || missing+=("$p")
done

if (( ${#missing[@]} == 0 )); then
  log "All ${#want[@]} packages from packages/pikaos.lock are already installed"
  exit 0
fi

log "Installing ${#missing[@]} missing packages: ${missing[*]}"
run sudo apt-get update
run sudo apt-get install -y "${missing[@]}"

if (( ! DRY_RUN )); then
  still=()
  for p in "${missing[@]}"; do
    is_installed "$p" || still+=("$p")
  done
  (( ${#still[@]} == 0 )) || die "Packages failed to install: ${still[*]}"
fi
