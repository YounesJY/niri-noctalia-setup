#!/usr/bin/env bash
# Download fonts, cursor and icon themes into ~/.local/share.
#   - JetBrainsMono Nerd Font  (kitty/GTK/most apps + greeter font source)
#   - Lilex                    (kitty font_family)
#   - Oreo Spark Orange cursors
#   - Rami icon theme          (vendored in assets/, no stable upstream found)
#   - Kora icon theme          (Qt icon theme)
# Existing directories are skipped unless --force-assets is passed.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

FONTS="$HOME/.local/share/fonts"
ICONS="$HOME/.local/share/icons"
RAMI_ARCHIVE="$REPO_DIR/assets/rami-icons.tar.gz"

declare -A URL=()
while IFS='=' read -r key value; do
  [[ -z "$key" || "$key" == \#* ]] && continue
  URL["$key"]="$value"
done < "$REPO_DIR/versions.lock"

need=()
for key in nerd_fonts_jetbrains_mono lilex oreo_cursors kora; do
  [[ -n "${URL[$key]:-}" ]] || die "versions.lock is missing $key"
done
[[ -r "$RAMI_ARCHIVE" ]] || die "Missing vendored $RAMI_ARCHIVE"

present() { [[ -d "$1" && -n "$(ls -A "$1" 2>/dev/null)" ]]; }

if ((DRY_RUN)); then
  log "Dry run: would install assets"
  present "$FONTS/JetBrainsMono" && (( ! FORCE_ASSETS )) || echo "  [dry-run] JetBrainsMono Nerd Font -> $FONTS/JetBrainsMono"
  present "$FONTS/Lilex" && (( ! FORCE_ASSETS )) || echo "  [dry-run] Lilex -> $FONTS/Lilex"
  present "$ICONS/oreo_spark_orange_cursors" && (( ! FORCE_ASSETS )) || echo "  [dry-run] Oreo cursors -> $ICONS/oreo_spark_orange_cursors"
  present "$ICONS/rami" && (( ! FORCE_ASSETS )) || echo "  [dry-run] Rami icons (vendored) -> $ICONS/rami"
  present "$ICONS/kora" && (( ! FORCE_ASSETS )) || echo "  [dry-run] Kora icons -> $ICONS/kora"
  exit 0
fi

have curl || die "curl is required to download assets"
have tar || die "tar is required to unpack assets"
have python3 || die "python3 is required to unpack zip assets"
have fc-cache || die "fc-cache (fontconfig) is required"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$FONTS" "$ICONS"

fetch() {
  local name="$1" url="$2"
  local out="$TMP/$name"
  log "Downloading $name"
  curl -fsSL --retry 3 -o "$out" "$url" || die "Download failed: $url"
}

unzip_to() {
  local zip="$1" dest="$2"
  mkdir -p "$dest"
  python3 -m zipfile -e "$zip" "$dest"
}

# --- JetBrainsMono Nerd Font -------------------------------------------------
if present "$FONTS/JetBrainsMono" && (( ! FORCE_ASSETS )); then
  log "JetBrainsMono Nerd Font already present"
else
  fetch jetbrainsmono.zip "${URL[nerd_fonts_jetbrains_mono]}"
  rm -rf "$FONTS/JetBrainsMono"
  unzip_to "$TMP/jetbrainsmono.zip" "$FONTS/JetBrainsMono"
  [[ -n "$(find "$FONTS/JetBrainsMono" -name '*.ttf' -print -quit)" ]] || die "JetBrainsMono archive contained no .ttf files"
fi

# --- Lilex -------------------------------------------------------------------
if present "$FONTS/Lilex" && (( ! FORCE_ASSETS )); then
  log "Lilex already present"
else
  fetch lilex.zip "${URL[lilex]}"
  rm -rf "$TMP/lilex" "$FONTS/Lilex"
  unzip_to "$TMP/lilex.zip" "$TMP/lilex"
  mkdir -p "$FONTS/Lilex"
  find "$TMP/lilex" -name '*.ttf' -exec cp -a {} "$FONTS/Lilex/" \;
  [[ -n "$(find "$FONTS/Lilex" -name '*.ttf' -print -quit)" ]] || die "Lilex archive contained no .ttf files"
fi

# --- Oreo Spark Orange cursors ----------------------------------------------
if present "$ICONS/oreo_spark_orange_cursors" && (( ! FORCE_ASSETS )); then
  log "Oreo cursors already present"
else
  fetch oreo.tar.gz "${URL[oreo_cursors]}"
  mkdir -p "$TMP/oreo"
  tar -xzf "$TMP/oreo.tar.gz" -C "$TMP/oreo"
  src="$(find "$TMP/oreo" -maxdepth 4 -type d -name oreo_spark_orange_cursors -print -quit)"
  [[ -n "$src" && -f "$src/index.theme" ]] || die "Could not find oreo_spark_orange_cursors in the downloaded archive"
  rm -rf "$ICONS/oreo_spark_orange_cursors"
  cp -a "$src" "$ICONS/oreo_spark_orange_cursors"
fi

# --- Rami icons (vendored) ---------------------------------------------------
if present "$ICONS/rami" && (( ! FORCE_ASSETS )); then
  log "Rami icons already present"
else
  rm -rf "$ICONS/rami"
  tar -xzf "$RAMI_ARCHIVE" -C "$ICONS"
  present "$ICONS/rami" || die "Vendored Rami archive did not create $ICONS/rami"
fi

# --- Kora icons --------------------------------------------------------------
if present "$ICONS/kora" && (( ! FORCE_ASSETS )); then
  log "Kora icons already present"
else
  fetch kora.tar.gz "${URL[kora]}"
  mkdir -p "$TMP/kora"
  tar -xzf "$TMP/kora.tar.gz" -C "$TMP/kora"
  src="$(find "$TMP/kora" -maxdepth 4 -type f -path '*/kora/index.theme' -print -quit)"
  [[ -n "$src" ]] || die "Could not find kora/index.theme in the downloaded archive"
  rm -rf "$ICONS/kora"
  cp -a "$(dirname "$src")" "$ICONS/kora"
fi

log "Refreshing font and icon caches"
fc-cache -f "$FONTS" >/dev/null 2>&1 || warn "fc-cache failed; log out/in may be needed"
for theme in rami kora oreo_spark_orange_cursors; do
  if have gtk-update-icon-cache; then
    gtk-update-icon-cache -q -t -f "$ICONS/$theme" >/dev/null 2>&1 || true
  fi
done

log "Assets installed:"
printf '  %s\n' "$FONTS/JetBrainsMono" "$FONTS/Lilex" \
  "$ICONS/oreo_spark_orange_cursors" "$ICONS/rami" "$ICONS/kora"
