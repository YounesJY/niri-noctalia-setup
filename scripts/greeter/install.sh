#!/usr/bin/env bash
# Noctalia Greeter installer for PikaOS 4 (Debian sid base) + niri + Noctalia v5.
#
# Run as root:
#   sudo bash scripts/greeter/install.sh
#
# Design notes:
# - Uses the Noctalia *trixie-backports* package, not the sid/unstable one.
#   PikaOS has libjxl0.11; the sid build requires libjxl0.13.
# - Pins the Noctalia repo so it can only supply the greeter and its font,
#   never replace Pika's `noctalia` package (Pika pins its repo at 450).
# - Does not stop GDM: your live niri session is not interrupted.
# - Explicitly points display-manager.service at greetd afterwards, because
#   GDM starts through that alias even when its unit says "disabled".
# - Keeps no pinned colour scheme in greeter.toml so Noctalia Sync controls it.
# - Installs the shell font and cursor theme system-wide for the `_greetd` user.

set -euo pipefail

log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\n\033[1;33mWARN: %s\033[0m\n' "$*" >&2; }
die()  { printf '\n\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

[[ ${EUID} -eq 0 ]] || die "Run as root: sudo bash $0"

# Resolve the desktop user (works with sudo and pkexec).
if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
  TARGET_USER="$SUDO_USER"
elif [[ -n "${PKEXEC_UID:-}" ]]; then
  TARGET_USER="$(id -nu "$PKEXEC_UID")"
else
  # Fall back to the first regular desktop user (uid >= 1000).
  TARGET_USER="$(getent passwd | awk -F: '$3 >= 1000 && $3 < 65534 { print $1; exit }')"
  [[ -n "$TARGET_USER" ]] || die "Cannot determine the desktop user; run via sudo (not a root login)."
fi
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
[[ -n "$TARGET_HOME" && -d "$TARGET_HOME" ]] || die "Cannot resolve home for $TARGET_USER"

CURSOR_THEME="oreo_spark_orange_cursors"
CURSOR_SRC="$TARGET_HOME/.local/share/icons/$CURSOR_THEME"
STATE_DIR="/var/lib/noctalia-greeter"
GREETER_TOML="$STATE_DIR/greeter.toml"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="/var/backups/noctalia-greeter-setup/$STAMP"
mkdir -p "$BACKUP_DIR"

# If anything fails before the new setup is complete, restore the GDM boot path
# so a reboot still lands in a display manager.
on_error() {
  printf '\n\033[1;31mInstaller failed; restoring GDM boot path.\033[0m\n' >&2
  systemctl stop greetd.service >/dev/null 2>&1 || true
  systemctl disable greetd.service >/dev/null 2>&1 || true
  systemctl enable gdm.service >/dev/null 2>&1 || true
  echo /usr/sbin/gdm3 > /etc/X11/default-display-manager 2>/dev/null || true
  ln -sf /usr/lib/systemd/system/gdm3.service /etc/systemd/system/display-manager.service 2>/dev/null || true
  printf 'See %s for logs. The live session was not touched.\n' "$BACKUP_DIR" >&2
}
trap on_error ERR

log "Recording current state in $BACKUP_DIR"
{
  echo "target_user=$TARGET_USER"
  echo "date=$STAMP"
  echo "os=$(grep -E '^PRETTY_NAME=' /etc/os-release | cut -d= -f2- | tr -d '"')"
  echo "kernel=$(uname -r)"
  echo "gdm_is_enabled=$(systemctl is-enabled gdm.service 2>/dev/null || true)"
  echo "display_manager_link=$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || echo none)"
  echo "default_display_manager=$(cat /etc/X11/default-display-manager 2>/dev/null || echo none)"
  echo "noctalia=$(dpkg-query -W -f='${Version}' noctalia 2>/dev/null || echo none)"
  echo "greetd=$(dpkg-query -W -f='${Version}' greetd 2>/dev/null || echo none)"
} | tee "$BACKUP_DIR/system-state.txt"

[[ -f /etc/X11/default-display-manager ]] && cp -a /etc/X11/default-display-manager "$BACKUP_DIR/"
[[ -f /etc/pam.d/greetd ]] && cp -a /etc/pam.d/greetd "$BACKUP_DIR/"
[[ -f "$GREETER_TOML" ]] && cp -a "$GREETER_TOML" "$BACKUP_DIR/"

log "Adding the Noctalia APT repository (Trixie + trixie-backports)"
KEYRING_DEB="/tmp/nickh-archive-keyring.deb"
curl -fsSL -o "$KEYRING_DEB" https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb
dpkg -i "$KEYRING_DEB" >/dev/null
rm -f "$KEYRING_DEB"

curl -fsSL -o /etc/apt/sources.list.d/noctalia-trixie.sources \
  https://pkg.noctalia.dev/deb/noctalia-trixie.sources

cat > /etc/apt/preferences.d/50-noctalia-greeter <<'EOF'
# Keep Pika's `noctalia` (repo priority 450) from being replaced by this
# third-party repository. Only the greeter and its font are allowed at 990.
Package: noctalia-greeter noctalia-greeter-dbgsym fonts-noctalia-tabler
Pin: origin pkg.noctalia.dev
Pin-Priority: 990

Package: *
Pin: origin pkg.noctalia.dev
Pin-Priority: 100
EOF

log "Refreshing APT metadata"
apt-get update

NOCTALIA_CAND="$(apt-cache policy noctalia | awk '/Candidate:/{print $2; f=1} END{if(!f) print "(none)"}')"
GREETER_CAND="$(apt-cache policy noctalia-greeter | awk '/Candidate:/{print $2; f=1} END{if(!f) print "(none)"}')"
FONTS_CAND="$(apt-cache policy fonts-noctalia-tabler | awk '/Candidate:/{print $2; f=1} END{if(!f) print "(none)"}')"
printf 'noctalia=%s\ngreeter=%s\nfonts=%s\n' \
  "$NOCTALIA_CAND" "$GREETER_CAND" "$FONTS_CAND" | tee "$BACKUP_DIR/candidates.txt"

[[ -n "$NOCTALIA_CAND" && "$NOCTALIA_CAND" != "(none)" ]] || die "noctalia candidate missing"
[[ "$NOCTALIA_CAND" != *deb13* ]] || die "APT pin failed: noctalia would come from the Noctalia repo ($NOCTALIA_CAND). Aborting."
[[ "$GREETER_CAND" == *bpo13* ]] || die "Expected the trixie-backports greeter, got '$GREETER_CAND'. Aborting."
[[ -n "$FONTS_CAND" && "$FONTS_CAND" != "(none)" ]] || die "fonts-noctalia-tabler is unavailable. Aborting."

log "Simulating the install (no changes yet)"
SIM="$(apt-get -s install -y noctalia-greeter 2>&1 || true)"
printf '%s\n' "$SIM" | tee "$BACKUP_DIR/apt-simulation.txt"
if grep -qE '^E: ' <<<"$SIM"; then die "APT simulation failed. Aborting."; fi
if grep -qE '^(Remv|Purg) ' <<<"$SIM"; then die "Simulation would remove packages. Aborting."; fi
if grep -qE '^Inst noctalia \[' <<<"$SIM"; then die "Simulation would replace Pika's noctalia. Aborting."; fi
if grep -qE '^Inst (libwlroots|libjxl|libxml2|libwebp|libstdc\+\+|libc6) \[' <<<"$SIM"; then
  warn "A core library would be upgraded; review $BACKUP_DIR/apt-simulation.txt"
fi

# Remove the existing display-manager alias so greetd's postinst can create its
# own. The ERR trap restores the GDM link if the install fails.
if [[ -L /etc/systemd/system/display-manager.service ]]; then
  cp -a /etc/systemd/system/display-manager.service "$BACKUP_DIR/display-manager.service.link" 2>/dev/null || true
  rm -f /etc/systemd/system/display-manager.service
fi

log "Installing noctalia-greeter"
DEBIAN_FRONTEND=noninteractive apt-get install -y noctalia-greeter | tee "$BACKUP_DIR/apt-install.log"

# greetd is not meant to be started inside the running niri session.
systemctl stop greetd.service >/dev/null 2>&1 || true

log "Disabling GDM in the boot path (the running session is not touched)"
systemctl disable gdm.service >/dev/null 2>&1 || true
if systemctl is-enabled gdm.service >/dev/null 2>&1; then
  die "Could not disable gdm.service. Aborting."
fi

log "Wiring greetd as display-manager.service"
mkdir -p /etc/X11
echo /usr/sbin/greetd > /etc/X11/default-display-manager
systemctl enable greetd.service >/dev/null 2>&1 || true
ln -sf /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service
[[ "$(readlink -f /etc/systemd/system/display-manager.service)" == "/usr/lib/systemd/system/greetd.service" ]] \
  || die "display-manager.service does not point at greetd"
systemctl is-enabled gdm.service >/dev/null 2>&1 && warn "gdm still reports enabled; run: systemctl disable gdm"

log "Initializing $STATE_DIR"
noctalia-greeter-apply-appearance --setup-system
chown -R _greetd:_greetd "$STATE_DIR"
chmod 0750 "$STATE_DIR"

log "Installing the desktop cursor theme for the greeter"
if [[ -d "$CURSOR_SRC/cursors" ]]; then
  install -d -m 0755 /usr/share/icons
  rm -rf "/usr/share/icons/$CURSOR_THEME"
  cp -a "$CURSOR_SRC" "/usr/share/icons/$CURSOR_THEME"
  chown -R root:root "/usr/share/icons/$CURSOR_THEME"
  chmod -R u=rwX,go=rX "/usr/share/icons/$CURSOR_THEME"
else
  warn "Cursor theme not found at $CURSOR_SRC; falling back to Adwaita."
  CURSOR_THEME="Adwaita"
fi

log "Installing the desktop font for the greeter"
FONT_SRC="$TARGET_HOME/.local/share/fonts/JetBrainsMono"
FONT_DST="/usr/share/fonts/truetype/JetBrainsMono"
if compgen -G "$FONT_SRC/JetBrainsMonoNerdFont-*.ttf" >/dev/null; then
  install -d -m 0755 "$FONT_DST"
  install -m 0644 "$FONT_SRC"/JetBrainsMonoNerdFont-*.ttf "$FONT_DST"/
  fc-cache -f >/dev/null 2>&1 || true
else
  warn "JetBrainsMono Nerd Font not found in $FONT_SRC; greeter will use its default font."
fi

log "Writing $GREETER_TOML"
if [[ -f "$GREETER_TOML" ]] && ! grep -q 'Managed by noctalia-greeter-setup' "$GREETER_TOML"; then
  cp -a "$GREETER_TOML" "$BACKUP_DIR/greeter.toml.pre-managed"
fi
cat > "$GREETER_TOML" <<EOF
# Managed by noctalia-greeter-setup/install.sh
# Re-running the installer backs this file up and rewrites it.
#
# Deliberately no [appearance].scheme: Noctalia Greeter Sync writes the
# scheme into sync.toml, and greeter.toml would override it.
[session]
default = "Niri"

[cursor]
theme = "$CURSOR_THEME"
size = 24
EOF
chown _greetd:_greetd "$GREETER_TOML"
chmod 0640 "$GREETER_TOML"

log "Adding GNOME Keyring unlock to the greetd PAM stack"
PAM=/etc/pam.d/greetd
if [[ -f "$PAM" ]] && ! grep -q 'pam_gnome_keyring.so' "$PAM"; then
  cp -a "$PAM" "$BACKUP_DIR/pam-greetd"
  sed -i '/@include common-auth/a auth       optional     pam_gnome_keyring.so' "$PAM"
  sed -i '/@include common-session/a session    optional     pam_gnome_keyring.so auto_start' "$PAM"
  grep -n 'pam_gnome_keyring' "$PAM"
else
  warn "PAM file missing or keyring integration already present; skipped."
fi

log "Enabling passwordless greeter appearance sync for $TARGET_USER"
noctalia-greeter passwordless-sync enable "$TARGET_USER" \
  || warn "passwordless-sync enable failed; Sync Now will prompt via Polkit."

# Past this point the boot path is intentional; don't roll back on a summary error.
trap - ERR

log "Session discovery"
runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" XDG_DATA_DIRS="/usr/local/share:/usr/share" \
  noctalia-greeter sessions || true

log "Verification summary"
{
  echo "greetd: $(systemctl is-enabled greetd.service 2>&1 || true)"
  echo "gdm: $(systemctl is-enabled gdm.service 2>&1 || true)"
  echo "display-manager -> $(readlink -f /etc/systemd/system/display-manager.service)"
  echo "default-x-display-manager: $(cat /etc/X11/default-display-manager)"
  echo "packages:"
  dpkg-query -W -f='  ${Package} ${Version}\n' greetd noctalia-greeter fonts-noctalia-tabler noctalia 2>/dev/null || true
  echo "greeter.toml:"
  sed 's/^/  /' "$GREETER_TOML"
  echo "state dir:"
  ls -ld "$STATE_DIR"
} | tee "$BACKUP_DIR/verification.txt"

log "Done. Backups and logs: $BACKUP_DIR"
warn "Reboot when ready: sudo reboot"
warn "Do NOT run 'systemctl start greetd' from this niri session."
warn "After reboot: Settings -> Security -> Noctalia Greeter -> Sync Now / Auto-Sync Greeter."
