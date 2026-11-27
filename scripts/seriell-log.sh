#!/usr/bin/env bash
# Serielle Ausgabe des beeloggers (9600 8N1) mit Uhrzeit in eine Datei schreiben.
#   Start:    scripts/seriell-log.sh
#   Stopp:    scripts/seriell-log.sh stop      (vor dem Flashen! stm32loader braucht den Port allein)
#   Ansehen:  tail -f ~/beelogger-logs/seriell.log
# Anderer Port: PORT=/dev/ttyUSB1 scripts/seriell-log.sh [stop]
#   Alle Ports schreiben in dieselbe Datei, Zeilen mit Kennung [USB0], [USB1] ...
# Monitor-ESP32 (3 Logger über ein USB-Kabel, Zeilen "Lk hhh:mm:ss text"):
#   PORT=/dev/ttyACM0 BAUD=115200 MONITOR=1 LOGTAG=MON scripts/seriell-log.sh   -> Kennung [MON-L1] ...
PORT=${PORT:-/dev/ttyUSB0}
BAUD=${BAUD:-9600}
DIR=$HOME/beelogger-logs
NAME=$(basename "$PORT")
if [ "$NAME" = ttyUSB0 ]; then PIDF=$DIR/seriell.pid; else PIDF=$DIR/seriell-$NAME.pid; fi
# LOGTAG: feste Kennung (seriell-alle.sh), sonst aus dem Portnamen
TAG="[${LOGTAG:-${NAME#tty}}] "
LOG=$DIR/seriell.log
mkdir -p "$DIR"

# PID muss noch zu diesem Skript gehören (nach Neustart kann die Nummer vergeben sein)
laeuft() { [ -f "$PIDF" ] && grep -qa seriell-log "/proc/$(cat "$PIDF")/cmdline" 2>/dev/null; }

case "$1" in
  stop)
    laeuft && kill -- -"$(cat "$PIDF")" 2>/dev/null
    rm -f "$PIDF"; echo "gestoppt"; exit 0 ;;
  run) ;;
  *)
    if laeuft; then echo "läuft schon (PID $(cat "$PIDF")), Log: $LOG"; exit 0; fi
    setsid "$0" run >/dev/null 2>&1 &
    echo "gestartet, Log: $LOG"; exit 0 ;;
esac

# Eigene Prozessgruppe (setsid), damit "stop" auch cat beendet
echo $$ > "$PIDF"
stty -F "$PORT" "$BAUD" cs8 -parenb -cstopb raw -echo || exit 1
echo "$(date '+%F %T') --- Log gestartet ($PORT) ---" >> "$LOG"
re='^L([123]) [0-9]{3}:[0-9]{2}:[0-9]{2} (.*)$'
cat "$PORT" | while IFS= read -r l; do
  l=${l%$'\r'}; t=$TAG
  if [ -n "$MONITOR" ] && [[ $l =~ $re ]]; then
    t="[${LOGTAG:-MON}-L${BASH_REMATCH[1]}] "; l=${BASH_REMATCH[2]}
  fi
  printf '%s %s%s\n' "$(date '+%F %T')" "$t" "$l"
done >> "$LOG"
