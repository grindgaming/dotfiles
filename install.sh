#!/usr/bin/env bash
# Einstiegspunkt auf einer frischen Arch-Installation (installiert git, klont, startet dies hier):
#   bash <(curl -fsSL https://raw.githubusercontent.com/grindgaming/dotfiles/main/bootstrap.sh)
# Bei schon geklontem Repo: ~/dotfiles/install.sh
# sudo-Passwort und alle Fragen kommen am Anfang, danach läuft alles ohne Eingaben.
# Alle Optionen von "dotfiles restore" werden durchgereicht (z.B. --yes, --mainmod super).

exec "$(dirname "$(readlink -f "$0")")/dotfiles" restore "$@"
