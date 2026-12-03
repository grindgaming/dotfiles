#!/usr/bin/env bash
# Einmal je Rechner mit sudo ausführen: sudo bash ~/dotfiles/setup/pakete-automatik.sh
# Richtet den unbeaufsichtigten Paketabgleich von "dotfiles sync" ein:
#   /usr/local/bin/dotfiles-pacman   (eingeschränkter pacman-Aufruf, siehe Kopf der Datei)
#   /etc/sudoers.d/dotfiles-pacman   (dieser Helfer ohne Passwort für den aufrufenden Benutzer)
# Rückgängig: sudo rm /usr/local/bin/dotfiles-pacman /etc/sudoers.d/dotfiles-pacman
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Bitte mit sudo ausführen."; exit 1; }
user=${SUDO_USER:?Bitte per sudo als normaler Benutzer aufrufen}
dir=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)

install -m 0755 -o root -g root "$dir/dotfiles-pacman" /usr/local/bin/dotfiles-pacman
tmp=$(mktemp)
echo "$user ALL=(root) NOPASSWD: /usr/local/bin/dotfiles-pacman" > "$tmp"
visudo -cf "$tmp" >/dev/null || { rm -f "$tmp"; echo "sudoers-Prüfung fehlgeschlagen, nichts geändert."; exit 1; }
install -m 0440 -o root -g root "$tmp" /etc/sudoers.d/dotfiles-pacman
rm -f "$tmp"
echo "Fertig. Test: sudo -n /usr/local/bin/dotfiles-pacman -Q pacman"
