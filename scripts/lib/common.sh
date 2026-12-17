#!/usr/bin/env bash
# Shared helpers for niri-noctalia-setup install scripts.
# Source this file; do not execute it directly.
[[ -n "${_NNS_COMMON:-}" ]] && return 0
_NNS_COMMON=1

REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
DRY_RUN="${DRY_RUN:-0}"
COPY_MODE="${COPY_MODE:-0}"
FORCE_SEED="${FORCE_SEED:-0}"
FORCE_OUTPUTS="${FORCE_OUTPUTS:-0}"
FORCE_ASSETS="${FORCE_ASSETS:-0}"
OUTPUTS_MODE="${OUTPUTS_MODE:-auto}"
SKIP_PLUGINS="${SKIP_PLUGINS:-0}"
BACKUP_ROOT="${BACKUP_ROOT:-$HOME/.local/state/niri-noctalia-setup/backups}"
BACKUP_DIR="${BACKUP_DIR:-$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)}"
_BACKUP_STARTED=0

if [[ -t 1 ]]; then
  C_BLUE=$'\033[1;34m'; C_YELLOW=$'\033[1;33m'; C_RED=$'\033[1;31m'; C_RESET=$'\033[0m'
else
  C_BLUE=''; C_YELLOW=''; C_RED=''; C_RESET=''
fi

log()  { printf '\n%s==> %s%s\n' "$C_BLUE" "$*" "$C_RESET"; }
warn() { printf '%sWARN: %s%s\n' "$C_YELLOW" "$*" "$C_RESET" >&2; }
die()  { printf '%sERROR: %s%s\n' "$C_RED" "$*" "$C_RESET" >&2; exit 1; }

run() {
  if ((DRY_RUN)); then
    printf '  [dry-run]'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

have() { command -v "$1" >/dev/null 2>&1; }

# Set SKIP_LIVE=1 to forbid talking to a running niri/Noctalia (used by tests).
SKIP_LIVE="${SKIP_LIVE:-0}"

noctalia_running() {
  (( SKIP_LIVE )) && return 1
  have noctalia && noctalia msg color-scheme-get >/dev/null 2>&1
}

niri_running() {
  (( SKIP_LIVE )) && return 1
  have niri && niri msg version >/dev/null 2>&1
}

ensure_backup_dir() {
  ((_BACKUP_STARTED)) && return 0
  if ((DRY_RUN)); then return 0; fi
  mkdir -p "$BACKUP_DIR/files"
  _BACKUP_STARTED=1
}

# Preserve an existing path (file or symlink) before overwriting/removing it.
backup_existing() {
  local dst="$1"
  [[ -e "$dst" || -L "$dst" ]] || return 0
  if ((DRY_RUN)); then
    printf '  [dry-run] backup %s -> %s/files/\n' "$dst" "$BACKUP_DIR"
    return 0
  fi
  ensure_backup_dir
  local rel="${dst#"$HOME"/}"
  mkdir -p "$BACKUP_DIR/files/$(dirname "$rel")"
  cp -a "$dst" "$BACKUP_DIR/files/$rel"
}

# Symlink (default) or copy a repo file to its destination, backing up any
# existing file first. Idempotent when the symlink already points at src.
link_or_copy() {
  local src="$1" dst="$2"
  if ((DRY_RUN)); then
    if ((COPY_MODE)); then
      printf '  [dry-run] copy %s -> %s\n' "${src#"$REPO_DIR"/}" "$dst"
    else
      printf '  [dry-run] link %s -> %s\n' "${src#"$REPO_DIR"/}" "$dst"
    fi
    return 0
  fi
  if ((COPY_MODE == 0)) && [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
    return 0
  fi
  if ((COPY_MODE == 1)) && [[ -f "$dst" && ! -L "$dst" ]] && cmp -s "$src" "$dst"; then
    return 0
  fi
  backup_existing "$dst"
  mkdir -p "$(dirname "$dst")"
  rm -rf "$dst"
  if ((COPY_MODE)); then
    cp -a "$src" "$dst"
  else
    ln -s "$src" "$dst"
  fi
}

# Render a repo template (replacing __HOME__) and write it to dst.
# Skips when the destination already has identical content.
install_template() {
  local src="$1" dst="$2"
  local content
  content="$(sed "s|__HOME__|$HOME|g" "$src")"
  if [[ -f "$dst" && ! -L "$dst" ]] && [[ "$(cat "$dst")" == "$content" ]]; then
    return 0
  fi
  if ((DRY_RUN)); then
    printf '  [dry-run] render %s -> %s\n' "${src#"$REPO_DIR"/}" "$dst"
    return 0
  fi
  backup_existing "$dst"
  mkdir -p "$(dirname "$dst")"
  printf '%s\n' "$content" > "$dst.tmp.$$"
  mv "$dst.tmp.$$" "$dst"
}

# Create a generated-file placeholder only if the target does not exist.
seed_file() {
  local dst="$1" content="$2"
  [[ -e "$dst" || -L "$dst" ]] && return 0
  if ((DRY_RUN)); then
    printf '  [dry-run] seed placeholder %s\n' "$dst"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  if [[ -z "$content" ]]; then
    : > "$dst"
  else
    printf '%s\n' "$content" > "$dst"
  fi
}
