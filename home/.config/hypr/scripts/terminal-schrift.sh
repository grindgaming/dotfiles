#!/usr/bin/env bash
# Schriftgröße von kitty lesen bzw. setzen (Regler in der Quickshell-Sidebar).
# Zustand liegt im Cache und gilt je Rechner: "dotfiles sync" überträgt ihn
# nicht, weil die passende Größe vom Bildschirm abhängt.
#   terminal-schrift.sh           aktuelle Größe ausgeben
#   terminal-schrift.sh <8-24>    Größe setzen, offene Terminals übernehmen sie

conf="$HOME/.cache/ml4w/hyprland-dotfiles/kitty-schrift.conf"
standard="$HOME/.config/kitty/kitty.conf"

if [ $# -eq 0 ]; then
  cat "$standard" "$conf" 2>/dev/null | awk '$1 == "font_size" { g = $2 } END { print g ? g : 12 }'
  exit
fi

if ! [[ $1 =~ ^[0-9]{1,2}$ ]] || (( 10#$1 < 8 || 10#$1 > 24 )); then
  echo "Schriftgröße muss eine ganze Zahl von 8 bis 24 sein." >&2
  exit 1
fi

mkdir -p "$(dirname "$conf")"
echo "font_size $((10#$1))" > "$conf"
pkill -USR1 -x kitty    # kitty: Konfiguration neu laden
exit 0
