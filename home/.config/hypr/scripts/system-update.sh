#!/usr/bin/env bash
# Systemupdate-Erinnerung (Autostart in custom.lua)
#
#   system-update.sh --check  beim Anmelden: liegt das letzte Systemupdate mindestens
#                             UPDATE_TAGE (3) Tage zurück, öffnet sich ein Terminal mit --run
#   system-update.sh --run    Arch-News seit dem letzten Update zeigen, fragen, dann
#                             yay -Syu (offiziell + AUR) und dotfiles pakete
#
# Nie unbeaufsichtigt: das Update läuft nur nach "J" und mit sudo-Passwort.

UPDATE_TAGE=${UPDATE_TAGE:-3}
LOG=/var/log/pacman.log
SELF=$(readlink -f "$0")

# Zeitpunkt (epoch) des letzten vollständigen Systemupdates, 0 wenn unbekannt
letztes_update() {
    local ts
    ts=$(grep -E '\[PACMAN\] starting full system upgrade' "$LOG" 2>/dev/null | tail -n1 | sed -E 's/^\[([^]]+)\].*/\1/')
    [[ -n $ts ]] && date -d "$ts" +%s 2>/dev/null || echo 0
}

tage_seit() { echo $(( ( $(date +%s) - $1 ) / 86400 )); }

check() {
    sleep 20   # Anmeldung und Netzwerk erst fertig werden lassen
    local last
    last=$(letztes_update)
    (( $(tage_seit "$last") >= UPDATE_TAGE )) || exit 0
    # Ohne Internet nicht fragen (nächste Anmeldung wieder)
    curl -fsS --max-time 10 -o /dev/null https://archlinux.org/ 2>/dev/null || exit 0
    pgrep -f "system-update.sh --run" >/dev/null && exit 0
    exec kitty --class systemupdate --title "Systemupdate" "$SELF" --run
}

# Arch-News (RSS) seit $1 (epoch) ausgeben
news_seit() {
    curl -fsS --max-time 15 https://archlinux.org/feeds/news/ 2>/dev/null | python3 -I -c '
import sys, xml.etree.ElementTree as ET
from email.utils import parsedate_to_datetime
seit = int(sys.argv[1])
try:
    root = ET.fromstring(sys.stdin.read())
except Exception:
    sys.exit(0)
for item in root.iter("item"):
    d = parsedate_to_datetime(item.findtext("pubDate"))
    if d.timestamp() >= seit:
        title, link = item.findtext("title"), item.findtext("link")
        print(f"  {d:%d.%m.%Y}  {title}\n              {link}")
' "$1"
}

run() {
    local last days news answer kernel_vorher
    last=$(letztes_update)
    days=$(tage_seit "$last")
    printf '\e[1;34m==> Systemupdate\e[0m\n'
    if (( last > 0 )); then
        echo "    Letztes Update vor $days Tagen ($(date -d "@$last" '+%d.%m.%Y %H:%M'))."
    else
        echo "    Letztes Update unbekannt."
    fi

    news=$(news_seit "$last")
    if [[ -n $news ]]; then
        printf '\n\e[1;33m==> Arch-News seit dem letzten Update – vor dem Update lesen!\e[0m\n%s\n' "$news"
        echo "    (Manche Meldungen verlangen einen Handgriff vor oder nach dem Update.)"
    fi

    echo
    read -rp "Jetzt aktualisieren? [J/n] " answer
    if [[ ${answer:-j} =~ ^[Nn] ]]; then
        echo "Übersprungen – nächste Anmeldung fragt wieder."
        sleep 2
        exit 0
    fi

    kernel_vorher=$(uname -r)
    echo
    yay -Syu
    local rc=$?

    if (( rc == 0 )) && command -v dotfiles >/dev/null; then
        printf '\n\e[1;34m==> Pakete der anderen Rechner abgleichen\e[0m\n'
        dotfiles pakete
    fi

    echo
    if (( rc != 0 )); then
        printf '\e[1;31m==> Update nicht vollständig (Fehler %s).\e[0m Meldungen oben lesen.\n' "$rc"
    elif [[ ! -d /usr/lib/modules/$kernel_vorher ]]; then
        printf '\e[1;33m==> Neuer Kernel installiert: bitte bald neu starten.\e[0m\n'
        echo "    Bis dahin funktionieren neu eingesteckte Geräte evtl. nicht."
        notify-send -a Systemupdate "Neuer Kernel" "Bitte bald neu starten." 2>/dev/null || true
    else
        printf '\e[1;32m==> Fertig.\e[0m\n'
    fi
    read -rp "Enter zum Schließen. "
}

case ${1:-} in
    --check) check ;;
    --run)   run ;;
    *) echo "Verwendung: $0 --check|--run"; exit 1 ;;
esac
