#!/usr/bin/env bash
# niri + Noctalia setup for PikaOS 4 — one-command installer.
#
# Run as your normal desktop user (NOT root):
#   ./install.sh                 # packages + assets + dotfiles
#   ./install.sh --dry-run       # show everything without changing anything
#   ./install.sh --with-greeter  # also install Noctalia Greeter (greetd)
#
# See docs/install.md for details and docs/greeter/ for the greeter stack.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$SCRIPT_DIR"
# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/scripts/lib/common.sh"

NO_PACKAGES=0
NO_ASSETS=0
WITH_GREETER=0

usage() {
  cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Installs the niri + Noctalia "minimal" setup on PikaOS 4 (Debian trixie base):
packages, fonts/icons/cursor, dotfiles (symlinked), a sanitized Noctalia seed,
generated-file placeholders, and niri outputs.kdl.

Options:
  --dry-run                 Print what would happen; change nothing.
  --no-packages             Skip apt package installation.
  --no-assets               Skip downloading fonts / icons / cursor themes.
  --with-greeter            Also install Noctalia Greeter (calls scripts/greeter/install.sh via sudo).
  --copy                    Copy dotfiles instead of symlinking them.
  --force-seed-noctalia     Replace an existing ~/.local/state/noctalia/settings.toml (backed up first).
  --force-outputs           Regenerate ~/.config/niri/outputs.kdl.
  --force-assets            Re-download/reinstall fonts, cursor and icon themes.
  --outputs auto|none|FILE  niri outputs.kdl: auto-detect (default), placeholder, or a file to copy.
  --skip-plugins            Do not try to enable Noctalia plugins in a live session.
  -h, --help                Show this help.

Backups from this run: ~/.local/state/niri-noctalia-setup/backups/<timestamp>/
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --dry-run)             DRY_RUN=1; shift ;;
    --no-packages)         NO_PACKAGES=1; shift ;;
    --no-assets)           NO_ASSETS=1; shift ;;
    --with-greeter)        WITH_GREETER=1; shift ;;
    --copy)                COPY_MODE=1; shift ;;
    --force-seed-noctalia) FORCE_SEED=1; shift ;;
    --force-outputs)       FORCE_OUTPUTS=1; shift ;;
    --force-assets)        FORCE_ASSETS=1; shift ;;
    --skip-plugins)        SKIP_PLUGINS=1; shift ;;
    --outputs)
      [[ $# -ge 2 ]] || die "--outputs needs a value (auto, none, or a file path)"
      OUTPUTS_MODE="$2"; shift 2 ;;
    -h|--help)             usage; exit 0 ;;
    *) die "Unknown option: $1 (try --help)" ;;
  esac
done

if (( EUID == 0 )); then
  die "Run as your normal user, not root. sudo is only used internally when needed."
fi
[[ -d "$REPO_DIR/dotfiles" ]] || die "Cannot find dotfiles/ next to install.sh"

export REPO_DIR DRY_RUN COPY_MODE FORCE_SEED FORCE_OUTPUTS FORCE_ASSETS OUTPUTS_MODE SKIP_PLUGINS BACKUP_DIR
export SKIP_LIVE="${SKIP_LIVE:-0}"

printf '%s\n' "=============================================="
printf ' niri + Noctalia setup  (%s)\n' "$([[ "$DRY_RUN" == 1 ]] && echo "DRY RUN" || echo "installing")"
printf ' repo:    %s\n' "$REPO_DIR"
printf ' backups: %s\n' "$BACKUP_DIR"
printf '%s\n' "=============================================="

# 1. Packages -----------------------------------------------------------------
if (( NO_PACKAGES )); then
  log "Skipping packages (--no-packages)"
else
  log "Step 1/5: packages"
  bash "$REPO_DIR/scripts/packages.sh"
fi

# 2. Assets -------------------------------------------------------------------
if (( NO_ASSETS )); then
  log "Skipping assets (--no-assets)"
else
  log "Step 2/5: fonts, cursor and icon themes"
  bash "$REPO_DIR/scripts/assets.sh"
fi

# 3. Dotfiles + seeds + outputs ----------------------------------------------
log "Step 3/5: dotfiles, Noctalia seed, placeholders, niri outputs"
bash "$REPO_DIR/scripts/dotfiles.sh"

# 4. Apply templates in a live session (optional; no-op on a fresh machine) ---
log "Step 4/5: Noctalia templates / plugins (if a session is running)"
bash "$REPO_DIR/scripts/apply-noctalia.sh"

# 5. Greeter (optional) -------------------------------------------------------
if (( WITH_GREETER )); then
  log "Step 5/5: Noctalia Greeter (sudo)"
  if (( DRY_RUN )); then
    echo "  [dry-run] sudo bash $REPO_DIR/scripts/greeter/install.sh"
  else
    sudo bash "$REPO_DIR/scripts/greeter/install.sh"
  fi
else
  log "Step 5/5: greeter skipped (pass --with-greeter to install it)"
fi

# Verify ----------------------------------------------------------------------
if (( DRY_RUN )); then
  log "Dry run complete; nothing was changed"
  exit 0
fi

log "Verification"
if bash "$REPO_DIR/scripts/verify.sh"; then
  log "Setup complete"
else
  warn "Verification reported problems (see above). Many are expected until you log into niri once."
fi

cat <<EOF

Next steps:
  - On a fresh machine (or if Noctalia was not running): log out / reboot into niri.
  - Then run:  ./scripts/apply-noctalia.sh   (applies Noctalia color templates + enables plugins)
               ./scripts/verify.sh
  - Pick a wallpaper in Noctalia (no wallpapers are shipped with this repo).
  - Backups from this run: $BACKUP_DIR
EOF
