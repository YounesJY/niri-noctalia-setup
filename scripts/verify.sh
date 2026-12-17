#!/usr/bin/env bash
# Verify the niri + Noctalia setup installed by ./install.sh.
# Run as your normal user:  ./scripts/verify.sh
set -uo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

FAILS=0
WARNS=0
ok()   { printf '  %sok%s   %s\n' "$C_BLUE" "$C_RESET" "$*"; }
bad()  { printf '  %sFAIL%s %s\n' "$C_RED" "$C_RESET" "$*"; FAILS=$((FAILS + 1)); }
warn_item() { printf '  %sWARN%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; WARNS=$((WARNS + 1)); }

CONFIG="$HOME/.config"

log "Dotfiles"
for f in \
  "$CONFIG/niri/config.kdl" "$CONFIG/niri/outputs.kdl" \
  "$CONFIG/kitty/kitty.conf" \
  "$CONFIG/gtk-3.0/gtk.css" "$CONFIG/gtk-3.0/gtk-persistant.css" "$CONFIG/gtk-3.0/settings.ini" \
  "$CONFIG/gtk-4.0/gtk.css" "$CONFIG/gtk-4.0/gtk-persistant.css" "$CONFIG/gtk-4.0/settings.ini" \
  "$CONFIG/qt6ct/qt6ct.conf" "$CONFIG/xsettingsd/xsettingsd.conf" "$CONFIG/nwg-look/config" \
  "$CONFIG/wlogout/layout" "$CONFIG/wlogout/style.css" \
  "$CONFIG/fuzzel/fuzzel.ini" "$CONFIG/btop/btop.conf" "$CONFIG/cava/config" \
  "$CONFIG/noctalia/colors.json" "$HOME/.gtkrc-2.0" "$HOME/.icons/default/index.theme" \
  "$HOME/.local/state/noctalia/settings.toml"; do
  if [[ -e "$f" ]]; then
    ok "${f#"$HOME"/}"
  else
    bad "missing ${f#"$HOME"/}"
  fi
done

for f in "$CONFIG/qt6ct/qt6ct.conf" "$HOME/.gtkrc-2.0"; do
  if [[ -f "$f" ]] && grep -q '__HOME__' "$f"; then
    bad "unrendered __HOME__ in ${f#"$HOME"/}"
  fi
done

log "Generated files (filled by: noctalia msg templates-apply)"
for f in \
  "$CONFIG/niri/noctalia.kdl" "$CONFIG/kitty/themes/noctalia.conf" \
  "$CONFIG/fuzzel/themes/noctalia" "$CONFIG/btop/themes/noctalia.theme" \
  "$CONFIG/cava/themes/noctalia" "$CONFIG/qt6ct/colors/noctalia.conf" \
  "$CONFIG/gtk-3.0/noctalia.css" "$CONFIG/gtk-4.0/noctalia.css"; do
  if [[ ! -e "$f" ]]; then
    bad "missing ${f#"$HOME"/}"
  elif [[ ! -s "$f" ]]; then
    warn_item "placeholder/empty ${f#"$HOME"/} (run ./scripts/apply-noctalia.sh after login)"
  else
    ok "${f#"$HOME"/}"
  fi
done

log "niri config"
if have niri; then
  if niri validate >/dev/null 2>&1; then
    ok "niri validate"
  else
    bad "niri validate failed (run: niri validate)"
  fi
else
  bad "niri not installed"
fi

log "Fonts"
if have fc-list; then
  fc_list="$(fc-list 2>/dev/null || true)"
  grep -qi 'JetBrainsMono Nerd Font' <<< "$fc_list" && ok "JetBrainsMono Nerd Font" || bad "JetBrainsMono Nerd Font not registered"
  grep -qi 'Lilex' <<< "$fc_list" && ok "Lilex" || bad "Lilex not registered"
else
  warn_item "fc-list not available; cannot check fonts"
fi

log "Icons and cursor"
for d in rami kora oreo_spark_orange_cursors; do
  if [[ -f "$HOME/.local/share/icons/$d/index.theme" ]]; then
    ok "~/.local/share/icons/$d"
  else
    bad "missing ~/.local/share/icons/$d"
  fi
done

log "Settings"
if [[ -f "$CONFIG/qt6ct/qt6ct.conf" ]]; then
  grep -q "$HOME/.config/qt6ct/colors/noctalia.conf" "$CONFIG/qt6ct/qt6ct.conf" \
    && ok "qt6ct color path" || bad "qt6ct color_scheme_path does not point at $HOME"
fi
grep -q 'noctalia-lock' "$CONFIG/wlogout/layout" 2>/dev/null && ok "wlogout uses noctalia-lock" || warn_item "wlogout lock action is not noctalia-lock"

if have gsettings && gsettings get org.gnome.desktop.interface gtk-theme >/dev/null 2>&1; then
  log "GSettings"
  for key in gtk-theme icon-theme cursor-theme font-name; do
    val="$(gsettings get org.gnome.desktop.interface "$key" 2>/dev/null || true)"
    printf '  %-12s %s\n' "$key" "$val"
  done
else
  warn_item "gsettings not reachable in this session (ok from a TTY)"
fi

if noctalia_running; then
  log "Noctalia (running)"
  printf '  color scheme: %s\n' "$(noctalia msg color-scheme-get 2>/dev/null || true)"
  printf '  plugins:\n'
  enabled_plugins="$(noctalia msg plugins list 2>/dev/null | awk '$NF == "enabled"' || true)"
  printf '%s\n' "$enabled_plugins" | sed 's/^/    /'
  for ref in nightwatch75/file-search noctalia/wallhaven conqazht/share-wifi ycf/mawaqit; do
    grep -q "^$ref " <<< "$enabled_plugins" || warn_item "plugin not enabled: $ref"
  done
else
  log "Noctalia not running in this session (skipping live checks)"
fi

if have niri && niri_running; then
  log "niri (running)"
  niri msg outputs 2>/dev/null | grep '^Output' | sed 's/^/  /' || true
fi

printf '\nSummary: %d failure(s), %d warning(s)\n' "$FAILS" "$WARNS"
(( FAILS == 0 ))
