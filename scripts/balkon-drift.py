import statistics as st, datetime as dt
def z(x):
    try: return float(x)
    except: return None
A=dt.datetime(2026,12,18,11); E=dt.datetime(2026,12,21,20,56)
RA=dt.datetime(2026,12,19,9); RE=dt.datetime(2026,12,20,6)
def slope(x,y):
    mx,my=st.mean(x),st.mean(y); return sum((a-mx)*(b-my) for a,b in zip(x,y))/sum((a-mx)**2 for a in x)
for q,n in ((8,1),(10,4),(11,2)):
    rows=[]
    for l in open(f'q{q}.csv'):
        f=l.rstrip('\n').split(',')
        t=dt.datetime.strptime(f[0],'%Y/%m/%d %H:%M:%S')
        if A<=t<E and z(f[1]) is not None: rows.append((t,z(f[1]),f))
    for w in range(n):
        for name,flt in (('alles',lambda t:True),('trocken',lambda t:not(RA<=t<RE))):
            v=[(T,z(f[20+w])) for t,T,f in rows if flt(t) and z(f[20+w]) is not None]
            T=[a for a,b in v]; y=[b for a,b in v]
            sl=slope(T,y); med=st.median(y)
            print(f"Quad{q} W{w+1} {name:7s} n={len(v)} T {min(T):.1f}..{max(T):.1f} ({max(T)-min(T):.1f} K) | Spanne {1000*(max(y)-min(y)):.0f} g | max Abw. vom Median {1000*max(abs(b-med) for b in y):.0f} g | Steigung {1000*sl:+.1f} g/K | Drift über T-Spanne {1000*sl*(max(T)-min(T)):+.0f} g")
