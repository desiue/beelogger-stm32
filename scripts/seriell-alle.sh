#!/usr/bin/env bash
# Seriell-Logging aller Testaufbauten starten (z. B. nach einem Neustart des Laptops).
#   Start:  scripts/seriell-alle.sh        Stopp: scripts/seriell-alle.sh stop
# Zuordnung über den USB-Steckplatz (by-path), weil ttyUSBn nach dem Neustart anders verteilt
# sein kann. Die Kennung im Log ([USB0] ...) bleibt so beim gleichen Gerät.
# Achtung: Port öffnen setzt Uno/Nano zurück.
cd "$(dirname "$0")" || exit 1
BP=/dev/serial/by-path/pci-0000:00:14.0-usb-0
BI=/dev/serial/by-id
# Reihenfolge: Einträge nach Adapter-Seriennummer (by-id) zuerst, dann nach Steckplatz.
# Ein Gerät, das schon einer Kennung gehört, bekommt keine zweite (Platz 3 ist mehrfach belegt).
# Anlass 01.12.2026: Dragino-Log fest auf ttyUSB2 gestartet, dort hing aber die Uhr (USB1).
REIHE=(DRAGINO2 USB0 USB1 USB2 USB3 USB4 USB5)
declare -A PLATZ=(
  [DRAGINO2]=$BI/usb-FTDI_FT232R_USB_UART_A5XK3RJT-if00-port0   # Dragino LSN50 Nr. 2 (wie flash_dragino2.py)
  [USB0]=$BP:4.1.3.4.1:1.0-port0   # CH340
  [USB1]=$BP:4.1.3.4.2:1.0-port0   # CH340, Uhr
  [USB2]=$BP:4.1.3.4.4:1.0-port0   # FT232, Quad8 BlackPill
  [USB3]=$BP:3:1.0-port0           # FT232 A50285BI, seit 23.11. altes Q5-Board; Platz auch für USB4/USB5: nur einer steckt
  [USB4]=$BP:3:1.0-port0           # FT232, Quad3 blue05 (Watchdog-Testaufbau)
  [USB5]=$BP:3:1.0-port0           # FT232 A50285BI, Black Pill 1.5.1 (Prüfstand, beelogger09-Schlüssel); gleicher Platz wie USB4: nur einer von beiden steckt
)
meldung=""
declare -A BELEGT=()
for tag in "${REIHE[@]}"; do
  p=${PLATZ[$tag]}
  if [ ! -e "$p" ]; then meldung+="$tag: nicht eingesteckt"$'\n'; continue; fi
  dev=$(readlink -f "$p")
  if [ -n "${BELEGT[$dev]}" ]; then meldung+="$tag: $dev gehört schon ${BELEGT[$dev]}"$'\n'; continue; fi
  BELEGT[$dev]=$tag
  r=$(PORT=$dev LOGTAG=$tag ./seriell-log.sh "$1")
  meldung+="$tag ($dev): $r"$'\n'
done
echo "$meldung"
command -v notify-send >/dev/null && notify-send "beelogger Seriell-Log" "$meldung"
exit 0
