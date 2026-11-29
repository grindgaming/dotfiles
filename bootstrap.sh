#!/usr/bin/env bash
# Start auf einer frischen Arch-Installation mit nur einer sudo-Passwortabfrage:
#   bash <(curl -fsSL https://raw.githubusercontent.com/grindgaming/dotfiles/main/bootstrap.sh)
# Installiert git, klont das Repo nach ~/dotfiles und startet install.sh.
# Optionen werden an install.sh durchgereicht (z.B. -y --mainmod super).
set -euo pipefail

REPO_URL=https://github.com/grindgaming/dotfiles
DEST=$HOME/dotfiles

[[ $EUID -ne 0 ]] || { echo "Bitte als normaler Benutzer ausführen." >&2; exit 1; }

# Einzige Passwortabfrage: install.sh nutzt dieselbe Anmeldung weiter
sudo -v
# Anmeldung aktiv halten, falls das Update länger als 5 Min. dauert
# (läuft über exec hinweg weiter, die Prozessnummer bleibt gleich)
while kill -0 "$$" 2>/dev/null; do sudo -n -v 2>/dev/null || true; sleep 50; done &
command -v git >/dev/null || sudo pacman -Syu --needed --noconfirm git

if [[ -d $DEST/.git ]]; then
    git -C "$DEST" pull --ff-only
else
    git clone "$REPO_URL" "$DEST"
fi

exec "$DEST/install.sh" "$@"
