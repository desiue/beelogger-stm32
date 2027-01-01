# Gegenprobe Solarzellen 22.12.2026: Tageszuwachs/Nachtabfall Akku, Mittags-Solarspannung. Braucht scripts/solar_tage.py, q<N>.csv im aktuellen Ordner.
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import datetime as dt, statistics as st, collections
from solar_tage import laden
A,E=dt.date(2026,12,10),dt.date(2026,12,21)
print('Dez 10.–21.: je Tag Akku-Hoch (10–16 Uhr) minus Akku-Tief (vor 07 Uhr), Nachtabfall = Akku 17 Uhr minus Akku 06 Uhr Folgetag, Werte/Tag')
print('Quad  Zuwachs Tag   Abfall Nacht   Werte/Tag  Solar 11–13 Uhr Mittel   Solar 11–13 Uhr Min..Max')
for q in (1,2,5,6,7,8):
    d=laden(q); tag=collections.defaultdict(list)
    for t,a,s in d:
        if A<=t.date()<=E+dt.timedelta(days=1): tag[t.date()].append((t,a,s))
    zu=[];ab=[];n=[];mit=[]
    for dd in sorted(tag):
        if not(A<=dd<=E): continue
        v=tag[dd]; n.append(len(v))
        pre=[a for t,a,s in v if t.hour<7]; mid=[a for t,a,s in v if 10<=t.hour<16]
        if pre and mid: zu.append(max(mid)-min(pre))
        a17=[a for t,a,s in v if t.hour==17]; nxt=[a for t,a,s in tag.get(dd+dt.timedelta(days=1),[]) if t.hour==6]
        if a17 and nxt: ab.append(st.mean(a17)-st.mean(nxt))
        m=[s for t,a,s in v if 11<=t.hour<13]
        if m: mit.append(st.mean(m))
    print(f"Q{q:<3} {st.mean(zu):+.3f} V     {st.mean(ab):+.3f} V      {st.mean(n):5.0f}     {st.mean(mit):.2f} V                  {min(mit):.2f}..{max(mit):.2f} V")
