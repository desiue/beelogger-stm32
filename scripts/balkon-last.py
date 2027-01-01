#!/usr/bin/env python3
"""Balkonstapel (Quad8 oben, Quad10 Mitte, Quad11 unten): Laständerung je Waage und Ebene.
Aufruf: scripts/balkon-last.py 'JJJJ/MM/TT HH:MM' [Minuten_Einschwingen=30]
Vergleicht Mittel der 12 Sätze VOR dem Zeitpunkt mit allen Sätzen ab Zeitpunkt+Einschwingen (Rohgewichte Spalten 21-24, majkic)."""
import subprocess, sys, statistics as st
T0 = sys.argv[1]; WAIT = int(sys.argv[2]) if len(sys.argv) > 2 else 30
import datetime as dt
t0 = dt.datetime.strptime(T0, '%Y/%m/%d %H:%M')
N = {'Quad8': 1, 'Quad10': 4, 'Quad11': 2}
res = {}
for q, n in N.items():
    out = subprocess.run(['ssh', 'majkic', f'tail -80 ~/web/beelogger/{q}/beelogger.csv'], capture_output=True, text=True, check=True).stdout
    vor = [[] for _ in range(n)]; nach = [[] for _ in range(n)]
    for l in out.splitlines():
        f = l.split(',')
        try: t = dt.datetime.strptime(f[0], '%Y/%m/%d %H:%M:%S')
        except ValueError: continue
        try: w = [float(f[20 + i]) for i in range(n)]
        except ValueError: continue
        if t < t0: tgt = vor
        elif t >= t0 + dt.timedelta(minutes=WAIT): tgt = nach
        else: continue
        for i in range(n): tgt[i].append(w[i])
    vor = [v[-12:] for v in vor]
    print(f'{q}: {len(vor[0])} Sätze vorher, {len(nach[0])} nachher')
    if not nach[0]: res[q] = None; continue
    d = [st.mean(nach[i]) - st.mean(vor[i]) for i in range(n)]
    for i in range(n): print(f'  W{i+1}: {st.mean(vor[i]):.3f} -> {st.mean(nach[i]):.3f}  Delta {d[i]:+.3f} kg (Streuung nachher {1000*(max(nach[i])-min(nach[i])):.0f} g)')
    res[q] = sum(d); print(f'  Ebenensumme Delta {sum(d):+.3f} kg')
if res.get('Quad8'):
    for q in ('Quad10', 'Quad11'):
        if res.get(q): print(f'Verhältnis {q}/Quad8: {res[q]/res["Quad8"]:.3f}')
