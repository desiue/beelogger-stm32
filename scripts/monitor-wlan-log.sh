#!/usr/bin/env bash
# Monitor-Kanäle L1..L3 über WLAN (http://monitor.local/neu) ins Seriell-Log schreiben,
# wenn der ESP32-Monitor nicht per USB am Laptop hängt. Kennung wie USB-Weg: [MON-L1] ...
#   Start: scripts/monitor-wlan-log.sh        Stopp: scripts/monitor-wlan-log.sh stop
LOG=${LOG:-$HOME/beelogger-logs/seriell.log}
URL=${URL:-http://monitor.local}
PIDF=$HOME/beelogger-logs/.monitor-wlan.pid
if [ "$1" = stop ]; then [ -f "$PIDF" ] && kill "$(cat "$PIDF")" && rm -f "$PIDF" && echo gestoppt; exit 0; fi
if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; then echo "läuft schon (PID $(cat "$PIDF"))"; exit 0; fi
(
  a=0; b=0; c=0; erst=1
  echo "$(date '+%F %T') --- Log gestartet ($URL, WLAN) ---" >> "$LOG"
  while :; do
    r=$(curl -s -m 5 "$URL/neu?a=$a&b=$b&c=$c") || { sleep 3; continue; }
    kopf=$(head -1 <<<"$r")
    [[ $kopf =~ ^S\ ([0-9]+)\ ([0-9]+)\ ([0-9]+) ]] || { sleep 3; continue; }
    if [ -z "$erst" ]; then
      tail -n +2 <<<"$r" | while IFS= read -r l; do
        [[ $l =~ ^([0-2])\ (.*)$ ]] || continue
        echo "$(date '+%F %T') [MON-L$((BASH_REMATCH[1]+1))] ${BASH_REMATCH[2]}" >> "$LOG"
      done
    fi
    erst=""; a=${BASH_REMATCH[1]}; b=${BASH_REMATCH[2]}; c=${BASH_REMATCH[3]}
    sleep 2
  done
) >/dev/null 2>&1 &
echo $! > "$PIDF"; echo "gestartet (PID $!)"
