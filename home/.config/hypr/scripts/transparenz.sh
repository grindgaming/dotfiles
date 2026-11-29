#!/usr/bin/env bash
# Transparenz (Blur + Fenster-Opacity) aus- bzw. wieder einschalten.
# Zustand: Flag-Datei im Cache (bewusst nicht in ~/.config/ml4w/settings,
# damit "dotfiles sync" den Schalter nicht auf andere Rechner überträgt).
# custom.lua liest das Flag bei jedem Laden; "hyprctl reload" stellt beim
# Einschalten die vorherigen Werte aus der Konfiguration wieder her.
#   transparenz.sh          umschalten
#   transparenz.sh on|off   fest setzen

flag="$HOME/.cache/ml4w/hyprland-dotfiles/transparenz-aus"
# kitty has its own background_opacity; kitty.conf includes this file
kittyconf="$HOME/.cache/ml4w/hyprland-dotfiles/kitty-transparenz.conf"
mkdir -p "$(dirname "$flag")"

source "$HOME/.config/ml4w/scripts/ml4w-notification-handler"

case "${1:-toggle}" in
  on)  ziel=on ;;
  off) ziel=off ;;
  *)   [ -f "$flag" ] && ziel=on || ziel=off ;;
esac

if [ "$ziel" = on ]; then
  rm -f "$flag" "$kittyconf"
  hyprctl reload >/dev/null
  pkill -USR1 -x kitty    # kitty: reload config
  notify_user --a "System" --i "view-reveal" --s "Transparenz an" --m "Blur und Opacity wie vorher."
else
  touch "$flag"
  echo "background_opacity 1.0" > "$kittyconf"
  hyprctl reload >/dev/null
  pkill -USR1 -x kitty    # kitty: reload config
  notify_user --a "System" --i "view-conceal" --s "Transparenz aus" --m "Kein Blur, Fenster voll deckend."
fi
