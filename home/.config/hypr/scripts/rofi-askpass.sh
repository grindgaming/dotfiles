#!/usr/bin/env bash
# SSH_ASKPASS-Programm: fragt die Passphrase verdeckt über rofi ab ($1 = Text von ssh-add)
exec rofi -dmenu -password -p "${1:-Passphrase}" </dev/null
