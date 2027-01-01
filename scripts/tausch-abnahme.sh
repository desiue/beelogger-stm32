#!/usr/bin/env bash
# Abnahme nach Board-Tausch: letzte Zeilen von majkic Quad<N>/beelogger.csv beschriftet.
# Neues Board erkennt man an der Firmware-Kennung (Spalte 27), alt z. B. 230711.
# Spalten nach beelogger_log.php (Gesamtdaten Multi): 4 Feuchte, 5 Service, 6 Licht, 11-14 T innen.
# Aufruf: scripts/tausch-abnahme.sh <quad_nr> [zeilen]
set -euo pipefail
Q=${1:?quad_nr fehlt}; N=${2:-4}
ssh majkic "tail -$N ~/web/beelogger/Quad$Q/beelogger.csv" | awk -F, '
{ printf "%s  FW %-8s | T %5s / %5s °C  F %5s %%  Service %3s  Licht %5s | T innen %5s °C | W1 %6s  W2 %6s  W3 %6s  W4 %6s kg | Akku %4s V  Solar %4s V | hPa %6s  RSSI %s\n",
  $1,$27,$2,$3,$4,$5,$6,$11,$7,$8,$9,$10,$19,$20,$25,$26 }'
