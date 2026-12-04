# Wiederherstellen auf einer frischen Arch-Installation

Ablauf: Arch-Stick erstellen (0a), davon booten und mit `archinstall` installieren (0b–0d),
dann ab Schritt 1 die Dotfiles wiederherstellen.
Arch schon installiert, neu gestartet, USB-Stick ab → direkt weiter mit [Schritt 1](#1-anmelden).
Repo ist öffentlich, Klonen ohne GitHub-Login.

## 0a. Bootfähigen Arch-Stick erstellen

Brauchst du: USB-Stick ab 2 GB (**wird komplett gelöscht**), ein Rechner mit Internet.

**ISO laden:** https://archlinux.org/download/ → unten bei *HTTP Direct Downloads* einen Spiegel
aus Germany wählen → `archlinux-JJJJ.MM.TT-x86_64.iso` laden (ca. 1,2 GB). Auf der Download-Seite steht
die **SHA256**-Prüfsumme; vergleichen (muss genau gleich sein, sonst Datei neu laden):

| System | Prüfsumme anzeigen |
|---|---|
| Windows (PowerShell) | `Get-FileHash .\archlinux-*.iso -Algorithm SHA256` |
| Mac (Terminal) | `shasum -a 256 ~/Downloads/archlinux-*.iso` |
| Linux | `sha256sum ~/Downloads/archlinux-*.iso` |

### Windows: Rufus (empfohlen)

1. https://rufus.ie → **Rufus Portable** laden, starten (keine Installation).
2. *Laufwerk*: den USB-Stick wählen (Größe prüfen, nicht die externe Festplatte!).
3. *Startart* → **AUSWAHL** → die Arch-ISO.
4. Partitionsschema **GPT**, Zielsystem **UEFI (ohne CSM)**. Alter Rechner ohne UEFI (vor ca. 2012): **MBR / BIOS**.
5. **START** → Rückfrage *ISO-Abbild- oder DD-Abbild-Modus*: **DD-Abbild-Modus** wählen (für Arch am zuverlässigsten).
6. Warnung „Daten werden gelöscht“ → OK. Fertig bei grünem Balken *BEREIT*. Windows meldet danach evtl.
   „Laufwerk formatieren?“ → **Abbrechen** (Stick ist in Ordnung, Windows kann ihn nur nicht lesen).

Alternative: **balenaEtcher** (wie beim Mac).

### Mac: balenaEtcher (empfohlen)

Geht auf Intel- und Apple-Silicon-Macs (den Stick erstellen; **booten** kann Arch nur auf Intel-Macs).

1. https://etcher.balena.io → für macOS laden (Apple Silicon: *arm64*), installieren.
   Beim ersten Start: Rechtsklick → *Öffnen*, falls macOS warnt.
2. **Flash from file** → Arch-ISO → **Select target** → USB-Stick → **Flash!** → Mac-Passwort.
3. Danach meldet macOS „Volume nicht lesbar“ → **Auswerfen** (nicht *Initialisieren*!).

Ohne Zusatzprogramm, im Terminal:

```bash
diskutil list                              # Stick finden, z.B. /dev/disk4 (external, physical) – Größe prüfen!
diskutil unmountDisk /dev/disk4
sudo dd if=$HOME/Downloads/archlinux-JJJJ.MM.TT-x86_64.iso of=/dev/rdisk4 bs=1m status=progress
diskutil eject /dev/disk4
```

`rdisk` (mit **r**) ist deutlich schneller. Falsche Nummer = falsche Platte gelöscht, also zweimal prüfen.

### Linux: dd (empfohlen)

```bash
lsblk                                      # Stick finden, z.B. sdb (Größe prüfen, NICHT sdb1)
sudo dd bs=4M if=$HOME/Downloads/archlinux-*.iso of=/dev/sdb conv=fsync oflag=direct status=progress
sync
```

Partitionen des Sticks vorher nicht einhängen; `of=` ist das ganze Gerät (`/dev/sdb`), keine Partition.
Mit Oberfläche: **GNOME Disks** (*Laufwerk-Abbild wiederherstellen*), **Impression** oder **balenaEtcher**.

## 0b. Vom Stick booten

1. Stick einstecken, Rechner neu starten und sofort mehrmals die Taste fürs **Bootmenü** drücken:

| Rechner | Taste |
|---|---|
| Lenovo (IdeaPad) | **F12**, sonst Novo-Knopf (kleines Loch/Knopf an der Seite) → *Boot Menu* |
| Dell | F12 |
| HP | F9 (bzw. Esc → F9) |
| Asus | F8 bzw. Esc |
| Acer, MSI | F12 bzw. F11 |
| Selbstbau / Mainboard | F8, F11 oder F12 (Asus F8, MSI F11, Gigabyte F12, ASRock F11) |
| Intel-Mac | **Option (⌥)** gedrückt halten → **EFI Boot** (gelbes Symbol) |

2. Im Bootmenü den Stick mit **UEFI** im Namen wählen.
3. Startet nicht / „Secure Boot Violation“ → ins BIOS/UEFI-Setup (meist **F2** oder **Entf**),
   **Secure Boot** ausschalten (der Arch-Stick ist nicht signiert), speichern, nochmal.
4. Arch-Menü → **Arch Linux install medium (x86_64, UEFI)**. Nach ca. 1 Min. erscheint
   `root@archiso ~ #`. Kein Passwort nötig.

## 0c. Vorbereitung im Live-System

```bash
loadkeys de-latin1         # deutsche Tastatur (Mac: rechte Option = AltGr, siehe Schritt 2)
ls /sys/firmware/efi       # Dateien da = UEFI-Modus (gut). „No such file“ = BIOS-Modus → GRUB nehmen (0d)
```

**Internet ist Pflicht:** `archinstall` lädt alle Pakete aus dem Netz (der Stick enthält nur das
Live-System, keine Pakete zum Installieren). LAN-Kabel geht meist sofort. WLAN: [WLAN mit iwctl](#wlan-mit-iwctl-live-usb-stick),
alter MacBook: [Broadcom](#ältere-macbooks-broadcom-wlan). Prüfen:

```bash
ping -c 3 archlinux.org
timedatectl                # Uhrzeit ungefähr richtig? (sonst Fehler bei Paket-Signaturen)
```

Dann:

```bash
archinstall
```

Bedienung: Pfeiltasten, **Enter** = auswählen, **/** = in Listen suchen, **Esc** = zurück.
Leerzeichen = Mehrfachauswahl an/aus. Die Menüpunkte heißen je nach Version leicht anders.

## 0d. archinstall: Einstellungen

Der Reihe nach durchgehen, dann **Install**. Alles nicht Genannte so lassen.

| Menüpunkt | Wählen |
|---|---|
| Archinstall language | **Deutsch** (optional, nur Menüsprache) |
| Locales → Keyboard layout | **de-latin1** |
| Locales → Locale language | **de_DE.UTF-8** |
| Locales → Locale encoding | **UTF-8** |
| Mirrors → Mirror region | **Germany** (mit **/** suchen, Leertaste, Esc) |
| Disk configuration | siehe [Partitionierung](#partitionierung) |
| Disk encryption | optional, siehe Partitionierung |
| Swap | **zram: an** (Standard) |
| Bootloader | **Systemd-boot**; BIOS-Modus (0c) oder Dualboot: **Grub** |
| Unified kernel images | aus |
| Hostname | Rechnername, **klein, ohne Leerzeichen**. Bekannter Rechner: **gleicher Name wie in `hosts/`** (`ideapad`, `trashcan`), dann kommen seine Einstellungen mit. Neuer Rechner: neuer Name. |
| Root password | setzen, im Bitwarden speichern |
| User account → Add a user | Benutzername (klein, z.B. `michel`), Passwort, **„Should … be a superuser (sudo)?“ → Yes** |
| Profile → Type | **Minimal** (Hyprland, SDDM, Treiber usw. installiert später `install.sh`; ein Desktop-Profil hier würde doppelt installieren) |
| Audio | **Pipewire** |
| Bluetooth | **Yes**, wenn der Rechner Bluetooth hat |
| Kernels | **linux** (Standard) |
| Network configuration | **Use NetworkManager** (wichtig, sonst nach dem Neustart kein Netz, siehe [Kein Internet trotz Kabel](#kein-internet-trotz-kabel)) |
| Additional packages | `git nano` (+ `broadcom-wl` bei älteren MacBooks) |
| Optional repositories | **multilib** (optional, aktiviert `install.sh` sonst selbst) |
| Timezone | **Europe/Berlin** |
| Automatic time sync (NTP) | **an** |

Mit dem Benutzer als *superuser* legt archinstall die sudo-Rechte selbst an (Gruppe `wheel`).
Schritt 1 „Kein Benutzer angelegt?“ entfällt dann.

### Partitionierung

**Empfehlung: ganze Platte für Arch**, *Use a best-effort default partition layout*:

1. Platte wählen (Leertaste; Größe/Name prüfen, z.B. `nvme0n1` = interne SSD, **nicht** den Stick).
   **Alles darauf wird gelöscht.**
2. Dateisystem: **btrfs**
3. *Use BTRFS subvolumes with a default structure?* → **Yes**
4. *Use compression?* → **Yes** (zstd, spart Platz, kostet nichts spürbar)
5. Separate `/home`? → **No** (bei btrfs regeln das die Subvolumes)

Ergebnis:

| Partition | Größe | Dateisystem | Eingehängt |
|---|---|---|---|
| EFI | 1 GiB | FAT32 | `/boot` |
| Rest | ganze übrige Platte | btrfs (Subvolumes `@`, `@home`, `@log`, `@pkg`, `@.snapshots`) | `/`, `/home` … |

Swap kommt als zram in den Arbeitsspeicher, keine Swap-Partition nötig.
Einfacher, ohne Snapshots: **ext4** statt btrfs (dann Separate `/home` → No).

**Verschlüsselung** (Disk encryption → LUKS): für **Laptops empfohlen**. Passwort muss bei jedem Start
eingegeben werden (Tastatur dann evtl. noch US: `z`/`y` vertauscht!), im Bitwarden speichern; vergessen = Daten weg.

**Dualboot mit Windows:** nicht *best-effort* nehmen (löscht Windows). In Windows vorher Platz freimachen
(Datenträgerverwaltung → Volume verkleinern), dann in archinstall *Manual partitioning*:
vorhandene EFI-Partition auf `/boot` einhängen, **nicht formatieren**; im freien Bereich eine btrfs-Partition für `/` anlegen.
Bootloader dann **Grub**. Im Zweifel lieber eine eigene SSD für Arch.

### Installieren und Neustart

1. **Install** → Zusammenfassung prüfen → bestätigen. Dauer 5–15 Min., je nach Internet.
2. Frage *chroot into installation?* → **No**.
3. `reboot`, **Stick abziehen**, sobald der Bildschirm schwarz wird.
4. Ohne Desktop (Profil *Minimal*): Textanmeldung → mit dem **normalen Benutzer** anmelden → weiter mit Schritt 1.

## 1. Anmelden

Als **normaler Benutzer**, nicht `root` (sonst startet das Skript nicht).

Kein Benutzer angelegt? Als `root`:

```bash
useradd -m -G wheel BENUTZERNAME
passwd BENUTZERNAME
EDITOR=nano visudo     # "# %wheel ALL=(ALL:ALL) ALL" → # entfernen, speichern
exit
```

## 2. Deutsche Tastatur

```bash
sudo loadkeys de       # entfällt, wenn in archinstall "de" gewählt
```

Mac-Tastatur (kein AltGr): **rechte Option-Taste** wirkt als AltGr.

| Zeichen | Tasten |
|---|---|
| `~` | rechte Option + `+` (rechts neben Ü) |
| `\|` | rechte Option + `<` |
| `@` | rechte Option + `Q` |
| `~` geht gar nicht | `$HOME` statt `~` schreiben |

## 3. Internet

```bash
ping -c 3 archlinux.org
```

| Wenn | Dann |
|---|---|
| Ping klappt | weiter mit 4 |
| LAN-Kabel steckt, kein Internet | [Kein Internet trotz Kabel](#kein-internet-trotz-kabel) |
| WLAN, installiertes System | `nmcli device wifi list`, dann `nmcli device wifi connect 'WLAN_NAME' --ask` (oder Menü: `nmtui`) |
| WLAN, Live-USB-Stick | [WLAN mit iwctl](#wlan-mit-iwctl-live-usb-stick) |
| WLAN-Name enthält `!` (z.B. `FRITZ!Box 6670 JU`) | **einfache** Anführungszeichen, sonst `bash: event not found`; Schreibweise genau wie in der Liste |
| `iwctl device list` / `nmcli device` zeigt kein WLAN | Treiber fehlt → [Ältere MacBooks](#ältere-macbooks-broadcom-wlan) |

### WLAN mit iwctl (Live-USB-Stick)

`iwctl` ist auf dem Stick immer dabei, im installierten System nur mit Paket `iwd`.

```bash
rfkill unblock all
iwctl device list                         # Gerätename, meist wlan0
iwctl station wlan0 scan
iwctl station wlan0 get-networks
iwctl station wlan0 connect 'WLAN_NAME'   # fragt nach dem Passwort
```

Im installierten System nicht `iwd` und NetworkManager gleichzeitig laufen lassen.

### Ältere MacBooks (Broadcom-WLAN)

Z.B. MacBook Air 2014. Treiber `broadcom-wl` fehlt **auf dem Stick und im frischen System** →
WLAN geht erst mit Treiber. Bis dahin Internet per USB:

| Wenn | Dann |
|---|---|
| Android | Datenkabel, Einstellungen → Netzwerk & Internet → Hotspot & Tethering → *USB-Tethering* (Samsung: Verbindungen → Mobile Hotspot und Tethering). Teilt auch das WLAN des Handys. |
| iPhone | *Persönlicher Hotspot* an, „Vertrauen“ bestätigen (nutzt mobile Daten) |
| USB-LAN-Adapter | Kabel zum Router |
| Neuer Anschluss (`usb0`/`enp…` in `ip -br addr`) ohne IP | Tethering aus/an, Kabel neu stecken |

**Bei der Installation (`archinstall`):** Netzwerk *NetworkManager*, Zusätzliche Pakete `broadcom-wl`.

**Nachträglich**, erst Kernel prüfen:

```bash
uname -r     # endet auf -lts → linux-lts, sonst (z.B. 7.3.6-arch1-1) → linux
```

| Kernel | Installieren |
|---|---|
| `linux` | `sudo pacman -Syu broadcom-wl` |
| `linux-lts` | `sudo pacman -Syu broadcom-wl-dkms linux-lts-headers` |

```bash
sudo modprobe -r b43 bcma ssb 2>/dev/null; sudo modprobe wl
nmcli device wifi connect 'WLAN_NAME' --ask
```

| Wenn | Dann |
|---|---|
| `pacman -Syu` hat neuen Kernel installiert | neu starten statt `modprobe` |
| `modprobe: FATAL: Module wl not found` | Treiber für falschen Kernel gebaut. `sudo pacman -S linux-headers` (DKMS baut automatisch), `dkms status` muss `installed` für `uname -r` zeigen, dann `sudo modprobe wl`. Oder: `sudo pacman -R broadcom-wl-dkms && sudo pacman -S broadcom-wl`, neu starten. |
| WLAN verbunden | USB-Kabel kann ab |

**Stick mit Treiber (optional)**, auf einem Arch-Rechner bauen:

```bash
sudo pacman -S archiso
cp -r /usr/share/archiso/configs/releng ~/archlive
echo broadcom-wl >> ~/archlive/packages.x86_64
sudo mkarchiso -v -w /tmp/archiso-work -o ~/iso ~/archlive
```

ISO aus `~/iso/` auf den Stick. Dann geht `iwctl` schon dort; `broadcom-wl` trotzdem in `archinstall` mitinstallieren.

### Kein Internet trotz Kabel

Symptom: „Temporärer Fehler bei der Namensauflösung“. Ursache: kein DHCP-Dienst im installierten System.

```bash
ip -br addr            # LAN-Interface (z.B. enp3s0) mit 192.168.x.x?
ping -c 2 1.1.1.1      # reine IP erreichbar?
cat /etc/resolv.conf   # nameserver eingetragen?
```

| Wenn | Dann |
|---|---|
| keine IP-Adresse | Variante A **oder** B einrichten, nie beide |
| IP da, `1.1.1.1` erreichbar, kein DNS | A: NetworkManager neu starten; B: Symlink (letzte Zeile unten) setzen |

**A: NetworkManager** (empfohlen, auch WLAN):

```bash
sudo systemctl enable --now NetworkManager
```

`Unit NetworkManager.service not found` → vom Arch-Stick booten:

```bash
mount /dev/ROOT-PARTITION /mnt    # z.B. /dev/nvme0n1p2; btrfs zusätzlich: -o subvol=@
arch-chroot /mnt
pacman -S networkmanager
systemctl enable NetworkManager
exit
umount -R /mnt
reboot
```

**B: systemd-networkd** (vorinstalliert, nur LAN):

```bash
sudo tee /etc/systemd/network/20-wired.network <<'EOF'
[Match]
Name=en*

[Network]
DHCP=yes
EOF
sudo systemctl enable --now systemd-networkd systemd-resolved
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
```

Danach erneut `ping -c 3 archlinux.org`.

## 4. Git, Repo und Wiederherstellen (ein Befehl)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/grindgaming/dotfiles/main/bootstrap.sh)
```

Installiert git, klont das Repo nach `~/dotfiles` und startet `install.sh`. Das sudo-Passwort
wird **nur einmal ganz am Anfang** abgefragt, direkt danach die drei Fragen unten. Danach kann man
weggehen: Ab „Ab hier läuft alles ohne Eingaben“ kommt keine Rückfrage mehr.
(Repo schon geklont: `~/dotfiles/install.sh` macht dasselbe.)

## 5. Ablauf

Dauer 15–40 Min. (AUR-Pakete werden kompiliert). Keine pacman-/yay-Rückfragen; Schlüssel werden
zuerst aktualisiert, Paketkonflikte (z.B. `pulseaudio`/`pipewire-pulse`) zugunsten des Backups gelöst.

| Frage | Antwort |
|---|---|
| sudo-Passwort (einmal) | eigenes Passwort |
| NVIDIA deaktivieren? (nur NVIDIA + AMD-iGPU) | **j** = schläft dauerhaft, alles auf iGPU; **Enter** = wie Backup |
| Hardwarelast reduzieren? | **j** = Performance (kein Blur, keine Schatten, kein Live-Wallpaper-Autostart); **n** = Beauty; **Enter** = wie Backup |
| mainMod-Taste | **1** Alt, **2** Super, **Enter** = wie Backup |

Ganz ohne Fragen (nur Passwort): an den Befehl aus Schritt 4 ` -y --mainmod alt` (oder `super`) anhängen.
Am Ende Liste fehlgeschlagener Pakete; bei **„System wiederhergestellt! Bitte neu starten.“** → `reboot`.

## 6. Nach dem Neustart

SDDM → anmelden, **Hyprland** wählen.

| Wenn | Dann |
|---|---|
| Auflösung/Anordnung falsch | `nwg-displays` oder ML4W-Settings |
| `dotfiles backup` soll pushen | SSH-Key anlegen (Keys werden nicht gesichert, Klon nutzt HTTPS): |

```bash
ssh-keygen -t ed25519 -C "$USER@$(uname -n)" -N "" -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub        # bei https://github.com/settings/ssh/new eintragen
cd ~/dotfiles && git remote set-url origin git@github.com:grindgaming/dotfiles.git
ssh -T git@github.com            # einmal "yes"
```

## Falls etwas schiefgeht

| Wenn | Dann |
|---|---|
| AUR-Paket schlägt fehl | Skript macht weiter, Liste am Ende; `yay -S paketname` |
| Pakete „übersprungen“ | gibt es auf dieser Hardware nicht (z.B. `lib32-*` auf ARM), gewollt |
| „signature … is unknown trust“ / „ungültiges oder beschädigtes Paket“ | meist falsche Uhrzeit: `timedatectl` prüfen, `sudo pacman -Sy archlinux-keyring`, Skript neu starten |
| Nach Login „Emergency Mode … module 'monitors' not found“ (neuer Rechner, Installation vor 28.11.2026; seitdem setzt `install.sh` Standardwerte aus `config/host-standard/`) | Terminal mit Super+Q (Mac: Cmd+Q), dann `echo 'hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })' > ~/.config/hypr/monitors.lua` und `hyprctl reload`. Laptop: zusätzlich `cp ~/dotfiles/hosts/ideapad/home/.config/hypr/hypridle.conf ~/.config/hypr/`. Danach `dotfiles backup`, legt `hosts/<rechner>/` an. |
| Skript bricht ab | `~/dotfiles/install.sh` erneut starten, Installiertes wird übersprungen |
| Ältere Nvidia (vor RTX 20xx/GTX 16xx) | `nvidia-open-dkms` passt nicht → Legacy-Treiber aus dem AUR |
| Dateien überschrieben | `$HOME`: `~/.dotfiles-backup/<datum>/`; `/etc`: Endung `.dotfiles-bak` |
| Keine Statusleiste/kein Dock | Quickshell nicht gestartet, meist fehlt `~/.mydotfiles` (Log von `ml4w-autostart`; Restore legt es seit 2026-11 selbst an). Sofort beheben: |

```bash
mkdir -p ~/.mydotfiles && hyprctl dispatch 'hl.dsp.exec_cmd("~/.config/ml4w/scripts/ml4w-autostart > ~/.mydotfiles/ml4w-autostart.log 2>&1")'
```
