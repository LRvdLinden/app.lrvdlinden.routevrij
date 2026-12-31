#!/usr/bin/env python3
"""talen.txt (nl|de|fr|en, één zin per regel) → talen.json en de kopie in de Android-app.  python3 talen/verdeel.py"""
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
for f in (H / "talen.json", H.parent / "android/app/src/main/assets/talen.json"): f.write_text(t)
print(len(boek), "zinnen")
