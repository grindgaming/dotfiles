#!/usr/bin/env bash
# Dienst-Schalter der Sidebar (SidebarWindow.qml)
#   dienst.sh <cyberghost|tailscale|syncthing|rustdesk> status   → 1 (an) / 0 (aus) / - (hier nicht verfügbar)
#   dienst.sh <dienst> on|off
# Root-Rechte (Tailscale-Operator, RustDesk-Dienst) richtet einmal je Rechner
# ~/dotfiles/setup/sidebar-dienste.sh ein; CyberGhost nutzt cg-vpn (sudo-Regel cg-vpn).

dienst=${1:-}
aktion=${2:-status}

notify() { command -v notify-send >/dev/null && notify-send -a "Sidebar" "$1" "${2:-}"; }
fehler() { notify "$1 konnte nicht geschaltet werden" "${2:-Siehe: ~/.config/hypr/scripts/dienst.sh $dienst $aktion}"; exit 1; }

case $dienst in
  cyberghost)
    if ! command -v cyberghostvpn >/dev/null || ! sudo -n -l /usr/local/bin/cg-vpn-root &>/dev/null; then
      [[ $aktion == status ]] && echo - ; exit 0
    fi
    case $aktion in
      status) [[ -e /sys/class/net/cyberghost ]] && echo 1 || echo 0 ;;
      on|off) "$HOME/.local/bin/cg-vpn" "$aktion" || fehler CyberGhost ;;   # meldet selbst
    esac ;;

  tailscale)
    command -v tailscale >/dev/null || { [[ $aktion == status ]] && echo - ; exit 0; }
    case $aktion in
      status) tailscale status --json 2>/dev/null | grep -q '"BackendState": *"Running"' && echo 1 || echo 0 ;;
      on)  tailscale up 2>"${XDG_RUNTIME_DIR:-/tmp}/dienst-tailscale.err" || fehler Tailscale "$(head -c 300 "${XDG_RUNTIME_DIR:-/tmp}/dienst-tailscale.err")"
           notify "Tailscale an" ;;
      off) tailscale down 2>"${XDG_RUNTIME_DIR:-/tmp}/dienst-tailscale.err" || fehler Tailscale "$(head -c 300 "${XDG_RUNTIME_DIR:-/tmp}/dienst-tailscale.err")"
           notify "Tailscale aus" "Kein Zugriff auf den VPS über das Tailnet." ;;
    esac ;;

  syncthing)
    systemctl --user cat syncthing.service &>/dev/null || { [[ $aktion == status ]] && echo - ; exit 0; }
    case $aktion in
      status) systemctl --user is-active -q syncthing && echo 1 || echo 0 ;;
      # Nur starten/stoppen: nach dem nächsten Anmelden läuft Syncthing wieder (Vault-Abgleich)
      on)  systemctl --user start syncthing || fehler Syncthing; notify "Syncthing an" ;;
      off) systemctl --user stop syncthing || fehler Syncthing
           notify "Syncthing aus" "Vault wird bis zum Einschalten bzw. nächsten Anmelden nicht abgeglichen." ;;
    esac ;;

  rustdesk)
    systemctl cat rustdesk.service &>/dev/null || { [[ $aktion == status ]] && echo - ; exit 0; }
    case $aktion in
      status) systemctl is-active -q rustdesk && echo 1 || echo 0 ;;
      # enable/disable: der Schalter gilt auch nach einem Neustart
      on)  sudo -n /usr/bin/systemctl enable --now rustdesk.service \
             || fehler RustDesk "sudo-Regel fehlt: sudo bash ~/dotfiles/setup/sidebar-dienste.sh"
           notify "RustDesk an" "Fernzugriff möglich, startet auch nach Neustart." ;;
      off) sudo -n /usr/bin/systemctl disable --now rustdesk.service \
             || fehler RustDesk "sudo-Regel fehlt: sudo bash ~/dotfiles/setup/sidebar-dienste.sh"
           notify "RustDesk aus" ;;
    esac ;;

  *) echo "Aufruf: dienst.sh cyberghost|tailscale|syncthing|rustdesk status|on|off" >&2; exit 2 ;;
esac
