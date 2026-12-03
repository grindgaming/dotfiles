# Paketabgleich: auf allen Rechnern dieselbe Software (Zweig main)
#
# Soll-Stand = Vereinigung der Paketlisten aller Rechner (packages/*.txt), ohne
#   - hardware-spezifische Pakete (config/hardware-packages.txt, Treiber wählt restore),
#   - rechnerspezifische Pakete (config/nur-rechner.txt, z.B. Bootloader),
#   - überall entfernte Pakete (config/entfernt.txt, gepflegt mit "dotfiles entfernen").
# "dotfiles sync" installiert Fehlendes und entfernt Entferntes unbeaufsichtigt, sobald
# setup/pakete-automatik.sh einmal mit sudo ausgeführt wurde (sudo-Regel ohne Passwort
# für /usr/local/bin/dotfiles-pacman). Ohne diese Regel wird nur gemeldet.
# Sicherheitsnetz: nie Systemupdate (-Syu), Konflikte werden abgelehnt (--noconfirm),
# Fehlschläge werden 24 h nicht wiederholt und nur bei Änderung gemeldet.

PAKETE_HELPER=/usr/local/bin/dotfiles-pacman
PAKETE_STATE=${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles
PAKETE_RETRY=$((24 * 3600))

# Pakete aus stdin entfernen, die nicht verteilt werden (Hardware, nur-rechner, entfernt)
filter_verteilt() {
    local patterns removed
    patterns=$(read_list "$REPO/config/nur-rechner.txt")
    removed=$(read_list "$REPO/config/entfernt.txt")
    filter_hw \
        | { if [[ -n $patterns ]]; then grep -Ev -f <(printf '%s\n' "$patterns") || true; else cat; fi; } \
        | { if [[ -n $removed ]]; then grep -vxF -f <(printf '%s\n' "$removed") || true; else cat; fi; }
}

# Soll-Liste: pacman+AUR (ohne AUR-Helper-Varianten, die über "provides" laufen) bzw. Flatpak
pakete_soll()  { cat "$REPO/packages/pacman.txt" "$REPO/packages/aur.txt" 2>/dev/null | filter_verteilt | sort -u; }
flatpak_soll() { read_list "$REPO/packages/flatpak.txt" | filter_verteilt | sort -u; }

# Fehlende Pakete; pacman -T berücksichtigt "provides" (yay-bin erfüllt yay)
pakete_fehlend() { pakete_soll | xargs -r pacman -T || true; }
flatpak_fehlend() {
    command -v flatpak >/dev/null || { flatpak_soll; return; }
    comm -23 <(flatpak_soll) <(flatpak list --app --columns=application 2>/dev/null | sort -u)
}

# Überall entfernte Pakete, die hier noch installiert sind
pakete_zu_entfernen() {
    local p
    while IFS= read -r p; do
        if pacman -Qq "$p" &>/dev/null; then echo "$p"
        elif command -v flatpak >/dev/null && flatpak info --user "$p" &>/dev/null; then echo "flatpak:$p"
        fi
    done < <(read_list "$REPO/config/entfernt.txt")
}

# Root-Zugang für pacman: unbeaufsichtigt über die sudo-Regel, im Terminal notfalls mit Passwort
pakete_root_auto() { [[ -x $PAKETE_HELPER ]] && sudo -n -l "$PAKETE_HELPER" &>/dev/null; }
pakete_root_ok()   { pakete_root_auto || [[ -t 0 ]]; }
pac_root() {
    if pakete_root_auto; then sudo -n "$PAKETE_HELPER" "$@"
    elif [[ -t 0 ]]; then sudo pacman "$@"
    else return 1
    fi
}
yay_auto() {
    local extra=()
    pakete_root_auto && extra=(--sudo "$REPO/bin/dotfiles-sudo")
    yay -S --needed --noconfirm --answerdiff None --answerclean None --answeredit None \
        --removemake --cleanafter "${extra[@]}" "$@"
}

# Fehlschläge merken: Zeilen "paket epoch"
fehler_frisch() {   # $1 = Paket; wahr, wenn innerhalb der letzten 24 h fehlgeschlagen
    local t
    t=$(awk -v p="$1" '$1 == p {print $2}' "$PAKETE_STATE/fehler" 2>/dev/null | tail -n1)
    [[ -n $t ]] && (( $(date +%s) - t < PAKETE_RETRY ))
}
fehler_setzen() {   # $@ = fehlgeschlagene Pakete dieses Laufs (ersetzt nur deren Einträge)
    mkdir -p "$PAKETE_STATE"
    local now p f=$PAKETE_STATE/fehler
    now=$(date +%s)
    touch "$f"
    for p in "$@"; do
        awk -v p="$p" '$1 != p' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
        echo "$p $now" >> "$f"
    done
}
fehler_loeschen() { [[ -f $PAKETE_STATE/fehler ]] || return 0; local p; for p in "$@"; do
    awk -v p="$p" '$1 != p' "$PAKETE_STATE/fehler" > "$PAKETE_STATE/fehler.tmp" && mv "$PAKETE_STATE/fehler.tmp" "$PAKETE_STATE/fehler"; done; }

# Flatpak-Quellen aus config/flatpak-remotes.txt ("Name URL") anlegen
flatpak_remotes() {
    local name url
    while read -r name url; do
        [[ -n $url ]] || continue
        flatpak remote-add --user --if-not-exists "$name" "$url" &>/dev/null \
            || warn "Flatpak-Quelle $name konnte nicht angelegt werden."
    done < <(read_list "$REPO/config/flatpak-remotes.txt")
}

# pakete_abgleich [--erzwingen] – Entferntes entfernen, Fehlendes installieren.
# --erzwingen: auch kürzlich fehlgeschlagene Pakete erneut versuchen (Befehl "dotfiles pakete").
pakete_abgleich() {
    local force=0 p repo_avail
    [[ ${1:-} == --erzwingen ]] && force=1
    local -a weg=() inst=() fail=() repo=() aur=() flat=()

    if ! command -v yay >/dev/null || ! pakete_root_ok; then
        local missing
        missing=$( { pakete_fehlend; flatpak_fehlend; } )
        [[ -n $missing ]] || return 0
        warn "Fehlende Pakete (automatische Installation nicht eingerichtet, siehe setup/pakete-automatik.sh):"
        sed 's/^/    /' <<<"$missing"
        sync_notify normal "dotfiles: Pakete fehlen" "$(wc -l <<<"$missing") Pakete, siehe: dotfiles status"
        return 0
    fi

    # 1. Überall entfernte Pakete auch hier entfernen (-Rs: verwaiste Abhängigkeiten mit;
    #    hängt ein anderes Paket daran, lehnt pacman ab und es bleibt).
    local -a kandidaten=()
    mapfile -t kandidaten < <(pakete_zu_entfernen)
    for p in "${kandidaten[@]}"; do
        [[ -n $p ]] || continue
        (( force )) || ! fehler_frisch "${p#flatpak:}" || continue
        if [[ $p == flatpak:* ]]; then
            flatpak uninstall --user -y --noninteractive "${p#flatpak:}" &>/dev/null \
                && weg+=("${p#flatpak:}") || fail+=("${p#flatpak:}")
        else
            pac_root -Rs --noconfirm "$p" >/dev/null && weg+=("$p") || fail+=("$p")
        fi
    done

    # 2. Fehlende Pakete aufteilen: offizielle Quellen / AUR
    repo_avail=$(pacman -Slq | sort -u)
    while IFS= read -r p; do
        [[ -n $p ]] || continue
        (( force )) || ! fehler_frisch "$p" || continue
        if grep -qxF "$p" <<<"$repo_avail"; then repo+=("$p"); else aur+=("$p"); fi
    done < <(pakete_fehlend)
    while IFS= read -r p; do
        [[ -n $p ]] || continue
        (( force )) || ! fehler_frisch "$p" || continue
        flat+=("$p")
    done < <(flatpak_fehlend)

    if (( ${#repo[@]} )); then
        msg "Pakete installieren (offiziell): ${repo[*]}"
        if pac_root -S --needed --noconfirm "${repo[@]}"; then
            inst+=("${repo[@]}")
        else
            # Ein Problempaket soll die anderen nicht verhindern
            for p in "${repo[@]}"; do
                pac_root -S --needed --noconfirm "$p" >/dev/null 2>&1 && inst+=("$p") || fail+=("$p")
            done
        fi
    fi
    for p in "${aur[@]}"; do
        msg "Paket installieren (AUR): $p"
        yay_auto "$p" && inst+=("$p") || fail+=("$p")
    done
    if (( ${#flat[@]} )); then
        command -v flatpak >/dev/null || pac_root -S --needed --noconfirm flatpak >/dev/null || true
        flatpak_remotes
        for p in "${flat[@]}"; do
            msg "Flatpak installieren: $p"
            flatpak install --user -y --noninteractive "$p" && inst+=("$p") || fail+=("$p")
        done
    fi

    (( ${#weg[@]} + ${#inst[@]} )) && fehler_loeschen "${weg[@]}" "${inst[@]}"
    (( ${#weg[@]} ))  && info "Entfernt: ${weg[*]}"
    (( ${#inst[@]} )) && info "Installiert: ${inst[*]}"
    if (( ${#fail[@]} )); then
        fehler_setzen "${fail[@]}"
        warn "Fehlgeschlagen (nächster Versuch in 24 h oder mit \"dotfiles pakete\"): ${fail[*]}"
        sync_notify normal "dotfiles: Paketproblem" "Fehlgeschlagen: ${fail[*]}"
    fi
    if (( ${#weg[@]} + ${#inst[@]} )); then
        sync_notify low "dotfiles: Pakete abgeglichen" \
            "$( (( ${#inst[@]} )) && echo "Neu: ${inst[*]}") $( (( ${#weg[@]} )) && echo "Entfernt: ${weg[*]}")"
    fi
    return 0
}

# dotfiles entfernen <paket>... – hier deinstallieren und auf allen Rechnern entfernen lassen
cmd_entfernen() {
    (( $# )) || die "Verwendung: dotfiles entfernen <paket>..."
    require_user
    local p f=$REPO/config/entfernt.txt
    for p in "$@"; do
        grep -qxF "$p" <(read_list "$f") || echo "$p" >> "$f"
        if pacman -Qq "$p" &>/dev/null; then
            pac_root -Rs "$p" || warn "$p konnte hier nicht entfernt werden (Abhängigkeit?) – bleibt auf der Liste."
        elif command -v flatpak >/dev/null && flatpak info --user "$p" &>/dev/null; then
            flatpak uninstall --user -y "$p" || warn "Flatpak $p konnte nicht entfernt werden."
        fi
    done
    cmd_backup -m "Pakete überall entfernen: $*"
    info "Die anderen Rechner entfernen die Pakete beim nächsten Sync."
}

# dotfiles installieren <paket>... – installieren und von der Entfernt-Liste nehmen
cmd_installieren() {
    (( $# )) || die "Verwendung: dotfiles installieren <paket>..."
    require_user
    local p f=$REPO/config/entfernt.txt
    for p in "$@"; do
        [[ -f $f ]] && { grep -vxF "$p" "$f" > "$f.tmp" || true; mv "$f.tmp" "$f"; }
        if [[ $p == *.*.* ]] && command -v flatpak >/dev/null; then
            flatpak_remotes
            flatpak install --user -y "$p"
        else
            yay -S --needed "$p"
        fi
    done
    cmd_backup -m "Pakete installieren: $*"
}

# dotfiles pakete – Abgleich jetzt, mit erneutem Versuch fehlgeschlagener Pakete
cmd_pakete() {
    require_user
    pakete_abgleich --erzwingen
    msg "Stand"
    pakete_status
}

pakete_status() {
    local x
    msg "Pakete installiert, aber nicht im Backup"
    comm -23 <(pacman -Qqe | filter_hw | grep -v -- '-debug$' | sort -u) \
             <(cat "$REPO"/packages/{pacman,aur}.txt "$(host_dir)"/packages/{pacman,aur}.txt 2>/dev/null | sort -u) \
        | sed 's/^/    /'
    msg "Pakete der anderen Rechner, hier noch nicht installiert"
    { pakete_fehlend; flatpak_fehlend; } | sed 's/^/    /'
    x=$(pakete_zu_entfernen)
    if [[ -n $x ]]; then
        msg "Überall entfernt, hier noch installiert"
        sed 's/^/    /' <<<"$x"
    fi
    if [[ -s $PAKETE_STATE/fehler ]]; then
        msg "Zuletzt fehlgeschlagen (wird 24 h nicht wiederholt)"
        while read -r p t; do info "$p ($(date -d "@$t" '+%d.%m. %H:%M'))"; done < "$PAKETE_STATE/fehler"
    fi
    if pakete_root_auto; then info "Automatik: aktiv"
    else info "Automatik: nicht eingerichtet (sudo bash ~/dotfiles/setup/pakete-automatik.sh)"; fi
}
