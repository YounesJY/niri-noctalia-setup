#!/usr/bin/env bash
# If Noctalia is running in the current session, reload its config, regenerate
# its theme templates (niri/kitty/GTK/Qt/fuzzel/btop/cava), enable the plugins
# the bar uses, and refresh greeter sync. On a fresh machine (no live session)
# this is a no-op; the first niri login does the same work.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

PLUGINS=(nightwatch75/file-search noctalia/wallhaven conqazht/share-wifi ycf/mawaqit)

if ! noctalia_running; then
  log "Noctalia is not running in this session"
  printf '  Start niri/Noctalia (log out and back in), then run:\n'
  printf '    ./scripts/apply-noctalia.sh\n'
  printf '    ./scripts/verify.sh\n'
  exit 0
fi

log "Noctalia is running; reloading config and applying templates"
if ((DRY_RUN)); then
  echo "  [dry-run] noctalia msg config-reload"
  echo "  [dry-run] noctalia msg templates-apply"
  for ref in "${PLUGINS[@]}"; do echo "  [dry-run] enable plugin $ref (if disabled)"; done
  exit 0
fi

noctalia msg config-reload >/dev/null 2>&1 || warn "config-reload failed"
if ! noctalia msg templates-apply; then
  warn "templates-apply failed; check ~/.cache/noctalia/noctalia.log and rerun after login"
fi

if (( SKIP_PLUGINS == 0 )); then
  enabled_list="$(noctalia msg plugins list 2>/dev/null || true)"
  for ref in "${PLUGINS[@]}"; do
    state="$(printf '%s\n' "$enabled_list" | awk -v r="$ref" '$1 == r { print $NF }')"
    if [[ "$state" == "enabled" ]]; then
      continue
    fi
    if [[ -z "$state" ]]; then
      warn "Plugin $ref not found in plugin list; install it from the Noctalia plugin store"
      continue
    fi
    log "Enabling Noctalia plugin $ref"
    noctalia msg plugins enable "$ref" >/dev/null 2>&1 || warn "Could not enable plugin $ref"
  done
fi

if command -v noctalia-greeter-apply-appearance >/dev/null 2>&1; then
  if [[ "$(noctalia msg config-get shell.greeter_sync.auto_sync 2>/dev/null || true)" == "true" ]]; then
    log "Requesting greeter appearance sync"
    noctalia msg greeter-sync >/dev/null 2>&1 || warn "greeter-sync failed (run: ./scripts/greeter/enable-autosync.sh)"
  fi
fi

log "Noctalia templates applied"
