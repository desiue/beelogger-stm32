#!/usr/bin/env python3
"""Tauschtag Mainboard: Webhooks eines Quads von der alten TTN-App in die App des Ersatz-Boards umhaengen.
Allgemeine Fassung von q5-wechsel.py (Ablauf: docs/privat/ablauf_board_tausch.md).

  scripts/board-wechsel.py <alte_app> <neue_app> <quad_nr>               Trockenlauf (URLs ohne Passwort)
  scripts/board-wechsel.py <alte_app> <neue_app> <quad_nr> --ausfuehren

Schritte (--ausfuehren):
  1. Jeder Webhook der alten App, dessen URL auf /Quad<nr>/ zeigt, wird in der neuen App angelegt
     (Name quad<nr>-community bzw. quad<nr>-majkic, URL 1:1, Passwort nie ausgegeben)
  2. Test-Webhooks der neuen App (Name endet auf -test) werden geloescht
  3. Die kopierten Webhooks in der alten App werden geloescht (altes Board ist stillgelegt)
Abnahme danach: Uplink des Ersatz-Boards in Quad<nr> (majkic beelogger.csv letzte Zeile) und community week.csv.
Konto-Key: ~/.config/ttn/konto.key, Cluster eu1.
"""
import json, os, re, sys, urllib.request
args = [a for a in sys.argv[1:] if not a.startswith("--")]
if len(args) != 3: sys.exit(__doc__)
ALT, NEU, NR = args
ausf = "--ausfuehren" in sys.argv
B = "https://eu1.cloud.thethings.network/api/v3/as/webhooks"
KEY = open(os.path.expanduser("~/.config/ttn/konto.key")).read().strip()
def api(method, url, body=None):
    r = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + KEY, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(r) as f: t = f.read()
    except urllib.error.HTTPError as e: sys.exit("TTN-Fehler %s: %s" % (e.code, e.read()[:200]))
    return json.loads(t) if t.strip() else {}
mask = lambda u: re.sub(r"(?i)(pass\w*)=[^&]*", r"\1=***", u)
liste = lambda a: api("GET", B + "/" + a + "?field_mask=base_url,format,uplink_message").get("webhooks", [])
alt = [w for w in liste(ALT) if re.search(r"/Quad%s/" % NR, w["base_url"])]
if not alt: sys.exit("Abbruch: kein Webhook auf /Quad%s/ in %s (schon umgehaengt?)" % (NR, ALT))
ziel = {}
for w in alt:
    art = "community" if "community.beelogger.de" in w["base_url"] else "majkic" if "majkic" in w["base_url"] else None
    if not art or art in ziel.values(): sys.exit("Abbruch: Webhook %s nicht eindeutig zuzuordnen" % w["ids"]["webhook_id"])
    ziel[w["ids"]["webhook_id"]] = "quad%s-%s" % (NR, art)
wh = {w["ids"]["webhook_id"]: w for w in alt}
for a, n in ziel.items():
    print("1. kopiere %s/%s -> %s/%s  %s" % (ALT, a, NEU, n, mask(wh[a]["base_url"])))
    if ausf:
        w = {"ids": {"application_ids": {"application_id": NEU}, "webhook_id": n},
             "base_url": wh[a]["base_url"], "format": wh[a].get("format", "json"), "uplink_message": {}}
        api("POST", B + "/" + NEU, {"webhook": w, "field_mask": {"paths": ["base_url", "format", "uplink_message"]}})
for w in liste(NEU):
    if w["ids"]["webhook_id"].endswith("-test"):
        print("2. loesche %s/%s" % (NEU, w["ids"]["webhook_id"]))
        if ausf: api("DELETE", B + "/%s/%s" % (NEU, w["ids"]["webhook_id"]))
for a in ziel:
    print("3. loesche %s/%s" % (ALT, a))
    if ausf: api("DELETE", B + "/%s/%s" % (ALT, a))
print("Stand jetzt:")
for a in (NEU, ALT):
    print(" ", a, [(w["ids"]["webhook_id"], mask(w["base_url"])[:70]) for w in api("GET", B + "/" + a + "?field_mask=base_url").get("webhooks", [])])
if not ausf: print("\nTrockenlauf, nichts geaendert. Zum Ausfuehren: --ausfuehren")
