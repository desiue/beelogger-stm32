#!/usr/bin/env bash
# Sichern, Flashen und Dateisystem der beiden One-Channel-Gateways (ESP8266, 4 MB, Layout 4m2m).
# Anleitung: docs/one_channel_gateway.md
set -euo pipefail

HIER=$(cd "$(dirname "$0")" && pwd)
PIO=${PIO:-$HOME/.platformio/penv/bin/pio}
# Der Wrapper ~/.platformio/penv/bin/esptool ist seit 18.12.2026 kaputt; das Modul in der PlatformIO-Python-Umgebung
# (esptool v3.0, Unterstrich-Befehle read_flash/write_flash) funktioniert. -I: kein Code aus dem aktuellen Ordner laden.
PYTHON=${PYTHON:-$HOME/.platformio/penv/bin/python}
FS_OFFSET=0x200000
FS_GROESSE=0x1FA000

hilfe() {
    cat <<'T'
Aufruf:
  gw.sh bauen      FW
  gw.sh sichern    PORT DATEI.bin           ganzen Flash (4 MB) lesen
  gw.sh zurueck    PORT DATEI.bin           ganzen Flash zurückschreiben
  gw.sh flashen    PORT FW                  nur Programm; Dateisystem bleibt
  gw.sh fs-lesen   PORT|SICHERUNG.bin FW ORDNER
  gw.sh fs-packen  FW ORDNER ABBILD.bin     Abbild bauen, nichts flashen
  gw.sh fs-schreiben PORT FW ORDNER         Dateisystem ersetzen
FW = pulsartronic (LittleFS) | things4u (SPIFFS)
PORT z. B. /dev/ttyUSB0. Seriell-Logger auf dem Port vorher beenden.
T
}

werkzeug() {  # mklittlefs | mkspiffs
    local t
    for t in "$HOME/.platformio/packages/tool-$1/$1" "$HOME/.arduino15/packages/esp8266/tools/$1"/*/"$1"; do
        [ -x "$t" ] && { echo "$t"; return; }
    done
    echo "$1 nicht gefunden" >&2; exit 1
}

fs_werkzeug() {
    case $1 in
        pulsartronic) werkzeug mklittlefs ;;
        things4u)     werkzeug mkspiffs ;;
        *) echo "Unbekannte Firmware: $1" >&2; exit 1 ;;
    esac
}

esp() { "$PYTHON" -I -m esptool --port "$1" --baud 460800 "${@:2}"; }

packen() {  # FW ORDNER ABBILD
    local mk; mk=$(fs_werkzeug "$1")
    [ -d "$2" ] || { echo "Ordner fehlt: $2" >&2; exit 1; }
    "$mk" -c "$2" -b 8192 -p 256 -s $((FS_GROESSE)) "$3"
}

cmd=${1:-}; [ $# -gt 0 ] && shift
case $cmd in
    bauen)    "$PIO" run -d "$HIER/$1" ;;
    sichern)  [ ! -e "$2" ] || { echo "$2 gibt es schon" >&2; exit 1; }
              umask 077; esp "$1" read_flash 0 0x400000 "$2"; sha256sum "$2" ;;
    zurueck)  [ "$(stat -c %s "$2")" -eq $((0x400000)) ] || { echo "$2 ist keine 4-MB-Sicherung" >&2; exit 1; }
              esp "$1" write_flash 0 "$2" ;;
    flashen)  "$PIO" run -d "$HIER/$2" -t upload --upload-port "$1" ;;
    fs-lesen) mk=$(fs_werkzeug "$2")
              tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
              if [ -f "$1" ]; then
                  dd if="$1" of="$tmp" bs=4096 skip=$((FS_OFFSET / 4096)) count=$((FS_GROESSE / 4096)) status=none
              else
                  esp "$1" read_flash $FS_OFFSET $FS_GROESSE "$tmp"
              fi
              umask 077; mkdir -p "$3"; "$mk" -u "$3" -b 8192 -p 256 -s $((FS_GROESSE)) "$tmp" ;;
    fs-packen)    packen "$1" "$2" "$3" ;;
    fs-schreiben) tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
              packen "$2" "$3" "$tmp"; esp "$1" write_flash $FS_OFFSET "$tmp" ;;
    *) hilfe ;;
esac
