#!/usr/bin/env python3
"""talen.txt (nl|de|fr|en, één zin per regel) → talen.json en de kopieën in de Android- en Apple-app.  python3 talen/verdeel.py"""
import json, pathlib, re, sys
H = pathlib.Path(__file__).resolve().parent; boek = {}; fout = 0
for nr, r in enumerate((H / "talen.txt").read_text().split("\n"), 1):
    if not r: continue
    d = r.split("|")
    if len(d) != 4: print(f"regel {nr}: {len(d)} delen"); fout = 1; continue
    if d[0] in boek: print(f"regel {nr}: dubbel: {d[0]}"); fout = 1
    p = [sorted(re.findall(r"%\d", x)) for x in d]
    if any(x != p[0] for x in p): print(f"regel {nr}: andere invulplekken: {d[0]}"); fout = 1
    if any(not x.strip() for x in d) : print(f"regel {nr}: leeg"); fout = 1
    boek[d[0]] = dict(zip(("de", "fr", "en"), d[1:]))
if fout: sys.exit(1)
t = json.dumps(boek, ensure_ascii=False, indent=0)
for f in (H / "talen.json", H.parent / "android/app/src/main/assets/talen.json", H.parent / "ios/Gedeeld/talen.json"): f.write_text(t)
print(len(boek), "zinnen")

# --- String Catalogs voor iOS: vaste teksten, Siri-zinnen en de vragen om toestemming
IOS = H.parent / "ios"
def boekje(pad, regels, soort="stringUnit"):
    def vak(w): return {"stringSet": {"state": "translated", "values": w}} if isinstance(w, list) else {"stringUnit": {"state": "translated", "value": w}}
    pad.write_text(json.dumps({"sourceLanguage": "nl", "strings": {k: {"extractionState": "manual", "localizations": {t: vak(w) for t, w in v.items()}} for k, v in regels.items()}, "version": "1.0"}, ensure_ascii=False, indent=1))
vier = lambda r: dict(zip(("nl", "de", "fr", "en"), r.split("|")))
siri = {r.split("|")[0]: vier(r) for r in (H / "siri.txt").read_text().split("\n") if r and not r.startswith("#")}
assert all(len(v) == 4 for v in siri.values()), "siri.txt: niet overal vier talen"
boekje(IOS / "Gedeeld/Localizable.xcstrings", siri)
boekje(IOS / "App/AppShortcuts.xcstrings", {z["nl"][0]: z for z in json.loads((H / "zinnen-siri.json").read_text())})
vraag = json.loads((H / "toestemming.json").read_text())
for d in ("App", "Watch"): boekje(IOS / d / "InfoPlist.xcstrings", vraag[d])

