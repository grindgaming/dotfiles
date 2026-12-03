#!/usr/bin/env bash
# Beim Anmelden (custom.lua): SSH-Schlüssel in den ssh-agent laden, damit "dotfiles sync"
# und ssh/git ohne erneute Eingabe laufen. Mit Passphrase fragt rofi einmal danach;
# ohne Passphrase wird der Schlüssel still geladen. Abbrechen = später mit "ssh-add".
export SSH_AUTH_SOCK=${SSH_AUTH_SOCK:-$XDG_RUNTIME_DIR/ssh-agent.socket}
key=$HOME/.ssh/id_ed25519
[[ -f $key ]] || exit 0
sleep 3
ssh-add -l >/dev/null 2>&1 && exit 0      # schon geladen
SSH_ASKPASS="$HOME/.config/hypr/scripts/rofi-askpass.sh" SSH_ASKPASS_REQUIRE=force \
    ssh-add "$key" </dev/null >/dev/null 2>&1 \
    || notify-send -a SSH "SSH-Schlüssel nicht entsperrt" "dotfiles sync und ssh fragen nicht nach. Später im Terminal: ssh-add" 2>/dev/null
