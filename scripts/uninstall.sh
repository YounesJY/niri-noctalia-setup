#!/usr/bin/env bash
# Remove the symlinks this repo installed into your home, and optionally
# restore files from a backup made by install.sh.
#
#   ./scripts/uninstall.sh                       # remove symlinks only
#   ./scripts/uninstall.sh --restore <backupdir> # also restore backed-up files
#   ./scripts/uninstall.sh --dry-run
#
# Left in place on purpose: downloaded fonts/icons/cursor, seeded Noctalia
# state/settings, generated files, and any installed packages.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

RESTORE=""
while (( $# > 0 )); do
  case "$1" in
    --restore)
      [[ $# -ge 2 ]] || die "--restore needs a backup directory"
      RESTORE="$2"; shift 2 ;;
    --dry-run)
      DRY_RUN=1; shift ;;
    -h|--help)
      sed -n '2,12p' "$0"; exit 0 ;;
    *)
      die "Unknown option: $1 (try --help)" ;;
  esac
done

if (( EUID == 0 )); then
  die "Run as your normal user (not sudo)."
fi

log "Removing symlinks that point into $REPO_DIR"
removed=0
for root in "$HOME/.config" "$HOME/.icons"; do
  [[ -d "$root" ]] || continue
  while IFS= read -r -d '' link; do
    target="$(readlink "$link" || true)"
    if [[ "$target" == "$REPO_DIR/"* ]]; then
      if ((DRY_RUN)); then
        echo "  [dry-run] rm $link"
      else
        rm -f "$link"
      fi
      removed=$((removed + 1))
    fi
  done < <(find "$root" -type l -print0 2>/dev/null)
done
log "Removed (or would remove) $removed symlink(s)"

if [[ -n "$RESTORE" ]]; then
  [[ -d "$RESTORE/files" ]] || die "No files/ directory in $RESTORE"
  log "Restoring files from $RESTORE/files"
  if ((DRY_RUN)); then
    (cd "$RESTORE/files" && find . -type f -o -type l) | sed 's|^\./|  [dry-run] restore |' | sed "s|^|${HOME}/|"
  else
    cp -a "$RESTORE/files/." "$HOME/"
    log "Restored. Files that did not exist before the install were not tracked and remain."
  fi
fi

cat <<'EOF'

Notes:
  - Downloaded assets stay in ~/.local/share/{fonts,icons}.
  - Installed packages stay (remove them with apt if desired; see packages/pikaos.lock).
  - Noctalia settings seed and generated template files stay in ~/.config and ~/.local/state.
  - Backups: ~/.local/state/niri-noctalia-setup/backups/
  - Greeter changes are reverted separately: sudo bash scripts/greeter/rollback.sh
EOF
