#!/usr/bin/env bash
# Einmal je Rechner mit sudo ausführen: sudo bash ~/dotfiles/setup/sidebar-dienste.sh
# Damit die Sidebar-Schalter (hypr/scripts/dienst.sh) ohne Passwort funktionieren:
#   - Tailscale: Benutzer wird "Operator" (darf tailscale up/down ohne sudo)
#   - RustDesk:  sudo-Regel ohne Passwort nur für "systemctl enable/disable --now rustdesk.service"
# CyberGhost hat eine eigene Regel (_machine/setup/cyberghost-knopf-trashcan.sh, nur trashcan).
# Rückgängig: sudo rm /etc/sudoers.d/sidebar-dienste; sudo tailscale set --operator=
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Bitte mit sudo ausführen."; exit 1; }
user=${SUDO_USER:?Bitte per sudo als normaler Benutzer aufrufen}

if command -v tailscale >/dev/null; then
    tailscale set --operator="$user" && echo "Tailscale: $user ist Operator."
fi

tmp=$(mktemp)
cat > "$tmp" <<SUDOERS
$user ALL=(root) NOPASSWD: /usr/bin/systemctl enable --now rustdesk.service, /usr/bin/systemctl disable --now rustdesk.service
SUDOERS
visudo -cf "$tmp" >/dev/null || { rm -f "$tmp"; echo "sudoers-Prüfung fehlgeschlagen, nichts geändert."; exit 1; }
install -m 0440 -o root -g root "$tmp" /etc/sudoers.d/sidebar-dienste
rm -f "$tmp"
echo "Fertig. RustDesk-Schalter: sudo-Regel /etc/sudoers.d/sidebar-dienste angelegt."
