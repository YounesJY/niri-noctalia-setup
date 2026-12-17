#!/usr/bin/env bash
# Capture the live setup into dotfiles/ (the reverse of install.sh), so the
# repo stays an up-to-date snapshot of this machine. Sanitizes private data.
#
#   ./scripts/snapshot.sh            # capture configs
#   ./scripts/snapshot.sh --with-rami  # also refresh assets/rami-icons.tar.gz
#   ./scripts/snapshot.sh --dry-run
#
# Then review with: git diff --stat && git diff
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

WITH_RAMI=0
while (( $# > 0 )); do
  case "$1" in
    --with-rami) WITH_RAMI=1; shift ;;
    --dry-run)   DRY_RUN=1; shift ;;
    -h|--help)   sed -n '2,12p' "$0"; exit 0 ;;
    *) die "Unknown option: $1 (try --help)" ;;
  esac
done

if (( EUID == 0 )); then
  die "Run as your normal user (not sudo)."
fi

D="$REPO_DIR/dotfiles"
CFG="$HOME/.config"

snap() {
  local src="$1" dst="$2"
  [[ -e "$src" ]] || { warn "missing $src; skipped"; return 0; }
  if ((DRY_RUN)); then
    echo "  [dry-run] capture ${src/#$HOME/~} -> ${dst#"$REPO_DIR"/}"
    return 0
  fi
  if [[ "$src" -ef "$dst" ]]; then
    return 0  # dst is a symlink to src; already identical
  fi
  mkdir -p "$(dirname "$dst")"
  cp -a "$src" "$dst"
}

# Copy a file whose repo version uses __HOME__ instead of the real home path.
snap_reverse_home() {
  local src="$1" dst="$2"
  [[ -e "$src" ]] || { warn "missing $src; skipped"; return 0; }
  if ((DRY_RUN)); then
    echo "  [dry-run] capture (render __HOME__) ${src/#$HOME/~} -> ${dst#"$REPO_DIR"/}"
    return 0
  fi
  if [[ "$src" -ef "$dst" ]]; then
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  sed "s|$HOME|__HOME__|g" "$src" > "$dst"
}

log "Capturing live configs into dotfiles/"
snap "$CFG/niri/config.kdl"       "$D/niri/config.kdl"
snap "$CFG/kitty/kitty.conf"      "$D/kitty/kitty.conf"
for dir in gtk-3.0 gtk-4.0; do
  for f in gtk.css gtk-persistant.css settings.ini; do
    snap "$CFG/$dir/$f" "$D/$dir/$f"
  done
done
snap "$CFG/xsettingsd/xsettingsd.conf" "$D/xsettingsd/xsettingsd.conf"
snap "$CFG/nwg-look/config"            "$D/nwg-look/config"
snap "$CFG/wlogout/layout"             "$D/wlogout/layout"
snap "$CFG/wlogout/style.css"          "$D/wlogout/style.css"
snap "$CFG/fuzzel/fuzzel.ini"          "$D/fuzzel/fuzzel.ini"
snap "$CFG/btop/btop.conf"             "$D/btop/btop.conf"
snap "$CFG/cava/config"                "$D/cava/config"
snap "$CFG/noctalia/colors.json"       "$D/noctalia/colors.json"
snap_reverse_home "$CFG/qt6ct/qt6ct.conf" "$D/qt6ct/qt6ct.conf"
snap_reverse_home "$HOME/.gtkrc-2.0"      "$D/home/gtkrc-2.0"
snap "$HOME/.icons/default/index.theme"   "$D/home/icons/default/index.theme"

if [[ -d "$CFG/noctalia/colorschemes" ]]; then
  while IFS= read -r -d '' f; do
    rel="${f#"$CFG/noctalia/colorschemes/"}"
    snap "$f" "$D/noctalia/colorschemes/$rel"
  done < <(find "$CFG/noctalia/colorschemes" -type f -name '*.json' -print0 | sort -z)
fi

log "Capturing sanitized Noctalia settings"
LIVE_SETTINGS="$HOME/.local/state/noctalia/settings.toml"
if [[ -f "$LIVE_SETTINGS" ]]; then
  if ((DRY_RUN)); then
    echo "  [dry-run] sanitize $LIVE_SETTINGS -> ${D#"$REPO_DIR"/}/noctalia/settings.toml.tmpl"
  else
    python3 "$REPO_DIR/scripts/lib/sanitize_noctalia.py" "$LIVE_SETTINGS" "$D/noctalia/settings.toml.tmpl"
  fi
else
  warn "No live settings.toml at $LIVE_SETTINGS; seed not updated"
fi

if (( WITH_RAMI )); then
  log "Refreshing vendored Rami icons archive"
  if ((DRY_RUN)); then
    echo "  [dry-run] tar rami -> assets/rami-icons.tar.gz"
  else
    [[ -d "$HOME/.local/share/icons/rami" ]] || die "Rami icons not found in ~/.local/share/icons"
    tar -C "$HOME/.local/share/icons" -czf "$REPO_DIR/assets/rami-icons.tar.gz" rami
  fi
fi

if ((DRY_RUN)); then
  log "Dry run complete"
  exit 0
fi

log "Security check: scanning captured dotfiles for home paths / secrets"
leaks="$(grep -rn -E "$HOME|/home/[a-z]" "$D" --include='*' 2>/dev/null || true)"
if [[ -n "$leaks" ]]; then
  warn "Found absolute home paths in dotfiles (expected in outputs.example.kdl only):"
  printf '%s\n' "$leaks" | sed 's/^/  /'
fi

if git -C "$REPO_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  log "Git changes"
  git -C "$REPO_DIR" status --short -- dotfiles assets || true
  git -C "$REPO_DIR" diff --stat -- dotfiles assets || true
fi
log "Snapshot complete. Review with: git diff"
