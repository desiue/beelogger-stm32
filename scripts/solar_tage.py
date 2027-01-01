# Gegenprobe Solarzellen 22.12.2026: liest q<N>.csv (majkic Quad<N>/beelogger.csv, Aug–Dez) im aktuellen Ordner.
# Spalten 0-basiert: 18 Akku V, 19 VSolar V (Spannung, nicht Leistung). Aufruf: python3 solar_tage.py [Quads]
import datetime as dt, statistics as st, collections, sys
def z(x):
    try: return float(x)
    except: return None
def laden(q):
    d=[]
    for l in open(f'q{q}.csv'):
        f=l.rstrip('\n').split(',')
        if len(f)<20: continue
        t=dt.datetime.strptime(f[0],'%Y/%m/%d %H:%M:%S')
        a,s=z(f[18]),z(f[19])
        if a is None or s is None: continue
        d.append((t,a,s))
    return d
# Tageswerte: Mittel VSolar über 24 h (zeitgewichtet: Stundenmittel), Maximum, Akku min/mittel
def tage(d):
    h=collections.defaultdict(list)
    for t,a,s in d: h[(t.date(),t.hour)].append((a,s))
    T=collections.defaultdict(list)
    for (dd,hh),v in h.items(): T[dd].append((hh,st.mean(x[0] for x in v),st.mean(x[1] for x in v),max(x[1] for x in v)))
    out={}
    for dd,v in T.items():
        if len(v)<20: continue
        out[dd]=dict(solar_mittel=st.mean(x[2] for x in v),solar_max=max(x[3] for x in v),
          tagstunden=sum(1 for x in v if x[2]>1.0),akku_min=min(x[1] for x in v),akku_mittel=st.mean(x[1] for x in v),
          akku_ende=v[-1][1])
    return out
if __name__=='__main__':
    qs=[int(x) for x in sys.argv[1:]] or [1,2,5,6,7,8]
    R={q:tage(laden(q)) for q in qs}
    # Wochen-/Monatsübersicht
    for periode,(a,b) in (('Okt 01-31',(dt.date(2026,10,1),dt.date(2026,10,31))),('Nov 01-30',(dt.date(2026,11,1),dt.date(2026,11,30))),('Dez 01-21',(dt.date(2026,12,1),dt.date(2026,12,21))),('Dez 10-21',(dt.date(2026,12,10),dt.date(2026,12,21)))):
        print('==',periode)
        print('Quad  Tage  Solar-Mittel/24h  Solar-Max(Mittel d. Tagesmax)  Stunden>1V/Tag  Akku-Mittel  Akku-Min(Tiefst)')
        for q in qs:
            v=[x for dd,x in R[q].items() if a<=dd<=b]
            if not v: print(q,'keine Daten'); continue
            print(f"Q{q:<3} {len(v):4d}  {st.mean(x['solar_mittel'] for x in v):6.3f} V        {st.mean(x['solar_max'] for x in v):5.2f} V                {st.mean(x['tagstunden'] for x in v):5.1f}        {st.mean(x['akku_mittel'] for x in v):5.3f} V   {min(x['akku_min'] for x in v):5.2f} V")
