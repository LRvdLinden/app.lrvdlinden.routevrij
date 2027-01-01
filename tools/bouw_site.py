#!/usr/bin/env python3
# © 2026 PixelForges. Alle rechten voorbehouden.
# Deze code (geheel of gedeeltelijk) is eigendom van PixelForges en mag niet
# worden gekopieerd, hergebruikt, aangepast of verspreid zonder voorafgaande
# schriftelijke toestemming.
# Toestemming aanvragen: https://pixelforges.nl (contactformulier) of hallo@pixelforges.nl
#
# © 2026 PixelForges. All rights reserved.
# This code (in whole or in part) is the property of PixelForges and may not be
# copied, reused, modified or distributed without prior written permission.
# Request permission: https://pixelforges.nl (contact form) or hallo@pixelforges.nl
"""Maakt routevrij.lrvdlinden.app in website/, in vier talen.  python3 tools/bouw_site.py   Teksten: tools/teksten.py en tools/teksten_home.py"""
import html, json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from teksten import T
from teksten_home import H, L
W = pathlib.Path(__file__).resolve().parent.parent / "website"; URL = "https://routevrij.lrvdlinden.app"; V = "5"
EIG = "\n".join(l[2:] if l.startswith("# ") else "" for l in pathlib.Path(__file__).read_text().split("\n")[1:11])
# beschrijving van de deelafbeeldingen uit tools/og.py; Duits en Frans krijgen de Engelse
OGALT = {"home": {"nl": "Navigeren zonder volger. Een pijl rijdt over de snelweg, met de rijstroken voor afslag 8 in beeld.", "en": "Navigate without a follower. An arrow drives along the motorway, with the lanes for exit 8 in view."},
 "android": {"nl": "Routevrij voor Android. Een telefoon met de navigatie in beeld.", "en": "Routevrij for Android. A phone showing the navigation."},
 "privacy": {"nl": "Wat achter je ligt, verdwijnt. Een pijl met een spoor dat oplost.", "en": "What is behind you disappears. An arrow with a trail that dissolves."},
 "support": {"nl": "Hulp nodig onderweg? Twee telefoons met Routevrij.", "en": "Need help on the road? Two phones showing Routevrij."}}
LOC = {"nl": "nl_NL", "de": "de_DE", "fr": "fr_BE", "en": "en_GB"}
LR = '<svg width="52" height="52" viewBox="0 0 512 512" aria-hidden="true"><rect width="512" height="512" rx="116" fill="#121726"/><path d="M132 146V370H232M292 370V146H340A62 62 0 0 1 340 270H292M338 270L390 370" fill="none" stroke="#fff" stroke-width="46" stroke-linecap="round" stroke-linejoin="round"/><circle cx="404" cy="126" r="34" fill="#4C6BFF"/></svg>'
PIJL = "M256 78L386 316Q394 336 372 330L256 291L140 330Q118 336 126 316Z"
MERK = f'<svg class="logo" viewBox="0 0 512 512" aria-hidden="true"><rect width="512" height="512" rx="116" fill="#5B2CC9"/><path d="{PIJL}" fill="#fff" stroke="#fff" stroke-width="22" stroke-linejoin="round"/><g fill="#CDF24E"><circle cx="256" cy="356" r="27"/><circle cx="256" cy="414" r="19" opacity=".75"/><circle cx="256" cy="458" r="12" opacity=".5"/></g></svg>'
# De route in de kop: de pijl rijdt, en het spoor achter hem verdwijnt.
WEG = "M250 700V560Q250 500 310 500H420Q480 500 480 440V330Q480 270 420 270H230Q170 270 170 210V-40"
STIPPEN = 38
def kaart():
    s = "".join(f'<circle r="{8 if i % 3 else 11}" style="--n:{i}"/>' for i in range(STIPPEN))
    return f'''<svg class="kaart" viewBox="0 0 620 700" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><rect width="620" height="700" fill="#E2D8FB"/>
<path d="M-20 90Q180 140 330 60T640 110V-20H-20Z" fill="#C9BAF3" opacity=".55"/><path d="M620 520Q500 560 470 640T360 720H640Z" fill="#CDF24E" opacity=".5"/>
<g fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round"><g stroke-width="20"><path d="M-20 400H640M90 -20V720M560 -20V720M-20 150H640M-20 610H640"/></g><g stroke-width="12" opacity=".8"><path d="M340 -20V270M340 500V720M170 270V500M-20 330H170M250 400V500M480 150V270"/></g><path id="weg" d="{WEG}" stroke-width="40"/></g>
<g class="spoor" fill="#5B2CC9">{s}</g>
<g class="pijltje"><g transform="scale(.23) translate(-256 -225)"><path d="{PIJL}" fill="#5B2CC9" stroke="#fff" stroke-width="64" stroke-linejoin="round"/><path d="{PIJL}" fill="#5B2CC9" stroke="#5B2CC9" stroke-width="18" stroke-linejoin="round"/></g></g></svg>'''
import struct
def _h(f):
    b = f.read_bytes(); return struct.unpack("<H", b[28:30])[0] & 0x3fff if b[12:16] == b"VP8 " else 1 + ((struct.unpack("<I", b[21:25])[0] >> 14) & 0x3fff) if b[12:16] == b"VP8L" else 1 + int.from_bytes(b[27:30], "little")
HOOG = {f.stem: _h(f) for f in (W / "assets/app").glob("*.webp")}
def teken(d, b=2): return f'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="{b}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{d}</svg>'
def rpijl(d): return f'<svg viewBox="0 0 32 32" fill="none" stroke="currentColor" stroke-width="3.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{d}"/></svg>'
AFRIT, DOOR, LINKS, RECHTS = rpijl("M11 28V18L23 6M13 5.5h11v11"), rpijl("M16 28V5M8 13l8-8 8 8"), rpijl("M24 28V17a5 5 0 0 0-5-5H6M13 5l-7 7 7 7"), rpijl("M8 28V17a5 5 0 0 1 5-5h13M19 5l7 7-7 7")
BLOK = '<path d="M9 5h19v14H9z" fill="#fff"/><path d="M9 5h4.75v4.67H9zM18.5 5h4.75v4.67H18.5zM13.75 9.67h4.75v4.67h-4.75zM23.25 9.67H28v4.67h-4.75zM9 14.33h4.75V19H9zM18.5 14.33h4.75V19H18.5z" fill="#1C1533"/>'
VLAG = f'<svg viewBox="0 0 32 32" aria-hidden="true"><path d="M7 4v25" stroke="#CDF24E" stroke-width="3.6" stroke-linecap="round"/>{BLOK}</svg>'
I = {k: teken(d) for k, d in dict(
 file='<path d="M5 6h14M4 12h16M3 18h18"/>', ongeval='<path d="M12 4 2.5 20h19zM12 10v4M12 17v.01"/>', auto='<path d="M4 17v-4l2-6h12l2 6v4zM4 13h16M7 17v2M17 17v2M8 15v.01M16 15v.01"/>', obstakel='<path d="M9 4h6l4 15H5zM7.5 10h9M6.3 15h11.4M3 20h18"/>',
 mist='<path d="M7 12a4 4 0 1 1 1-7.9A5 5 0 0 1 17.500 6 3.500 3.500 0 0 1 17 12M4 16h16M7 20h10"/>', glad='<path d="M12 3v18M4.2 7.5l15.6 9M19.8 7.5l-15.6 9M9.500 4.500 12 7l2.500-2.500M9.500 19.500 12 17l2.500 2.500"/>',
 fiets='<path d="M6 12a4 4 0 1 0 0 8 4 4 0 0 0 0-8M18 12a4 4 0 1 0 0 8 4 4 0 0 0 0-8M6 16l4-8h6l2 8M10 8l3 8h-3M9 5.500h3M16 8l-1-3h2"/>', lopen='<path d="M13 3.500v.01M10 21l2-6-2.500-3 1.500-5 3 1 1.500 3 3 1M8 11l1.500-3L13 7.500M12 15l3 2 1 4"/>',
 huis='<path d="M4 11 12 4l8 7v9h-5v-5H9v5H4z"/>', weg='<path d="M4 20 9 4M20 20 15 4M12 5v2M12 11v2M12 17v2"/>', ster='<path d="m12 3.500 2.600 5.400 5.900.8-4.300 4.100 1 5.900-5.200-2.800-5.200 2.800 1-5.900-4.300-4.100 5.900-.8z"/>', klok='<path d="M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 0 0 0-17M12 8v4.500l3 2"/>', bel='<path d="M6 9a6 6 0 0 1 12 0c0 6 3 8 3 8H3s3-2 3-8M10.300 21a2 2 0 0 0 3.400 0"/>',
 route='<path d="M6 16.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 0 0 0-5M18 2.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 0 0 0-5M6 16V9a3 3 0 0 1 3-3h6M18 8v7a3 3 0 0 1-3 3H9"/>', stem='<path d="M4 9v6h4l5 4V5L8 9zM16.500 9a4 4 0 0 1 0 6M19 6.500a8 8 0 0 1 0 11"/>', meld='<path d="M4 5h16v11h-7l-5 4v-4H4zM12 8v3M12 13v.01"/>', scherm='<path d="M3 6h18v11H3zM8 21h8M7 13l3-3 2 2 4-4"/>', p='<path d="M9 20V5h4.500a4.500 4.500 0 0 1 0 9H9"/>', slot='<path d="M5 11h14v9H5zM8 11V8a4 4 0 0 1 8 0v3"/>',
 tel='<path d="M7 3h10v18H7zM11 18h2"/>', server='<path d="M4 4h16v7H4zM4 13h16v7H4zM8 7.500v.01M8 16.500v.01M12 7.500h5M12 16.500h5"/>', kaart='<path d="M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3zM9 3v15M15 6v15"/>', mensen='<path d="M9 5a3 3 0 1 0 0 6 3 3 0 0 0 0-6M3 20c0-4 2.500-6 6-6s6 2 6 6M16 5.500a3 3 0 0 1 0 5.500M17.500 14.500c2.300.7 3.500 2.600 3.500 5.500"/>').items()}
ROBOT = '<g transform="translate(10 7) scale(1.3)" fill="#9B6BFF"><path d="M18 22.5C18 15 23.4 9.5 30.5 9.5S43 15 43 22.5Z"/><rect x="18" y="24.5" width="25" height="18" rx="2"/><rect x="11.5" y="24.5" width="5" height="17" rx="2.5"/><rect x="44.5" y="24.5" width="5" height="17" rx="2.5"/><rect x="22" y="39" width="5.5" height="9" rx="2.5"/><rect x="33.5" y="39" width="5.5" height="9" rx="2.5"/><path d="M22.5 11L19.5 5M38.5 11L41.5 5" fill="none" stroke="#9B6BFF" stroke-width="2" stroke-linecap="round"/><circle cx="25.5" cy="17" r="1.1" fill="#090909"/><circle cx="35.5" cy="17" r="1.1" fill="#090909"/></g>'
def android(t, naar, extra=""):
    x = H[t]
    return f'<a class="winkel" href="{naar}" aria-label="{a(x["voor"])} Android (APK)"{extra}><svg width="164" height="55" viewBox="0 0 246 82" aria-hidden="true"><rect x="1" y="1" width="244" height="80" rx="11" fill="#080808" stroke="#b8b8b8" stroke-width="1.5"/>{ROBOT}<text x="85" y="31" fill="#fff" font-family="Arial, Helvetica, sans-serif" font-size="14.5">{e(x["voor"])}</text><text x="85" y="62" fill="#fff" font-family="Arial, Helvetica, sans-serif" font-size="32" font-weight="600" letter-spacing="-0.6">Android</text></svg></a>'
def a(t): return html.escape(t.replace("'", "’"))
LAADLOGO = '<svg x="15" y="14" width="54" height="54" viewBox="0 0 512 512"><clipPath id="lv"><rect width="512" height="512" rx="115"/></clipPath><g clip-path="url(#lv)"><rect width="512" height="512" fill="#5B2CC9"/><path d="M156 512V152a48 48 0 0 1 48-48h104a48 48 0 0 1 48 48v360z" fill="#fff"/><rect x="196" y="150" width="120" height="26" rx="13" fill="#5B2CC9"/><circle cx="256" cy="278" r="62" fill="#5B2CC9"/><circle cx="256" cy="278" r="30" fill="#CDF24E"/></g></svg>'
def laadvrij(t):
    kop, tekst, punten, knop, bezet, vrij = L[t]
    return f"""<div class="laad r"><div><h2>{e(kop)}</h2><p>{e(tekst)}</p><ul class="lijst">{"".join(f'<li class="vink">{e(b)}</li>' for b in punten)}</ul>
<div class="winkels"><a class="winkel" href="https://laadvrij.lrvdlinden.app/" aria-label="{a(knop)} Laadvrij"><svg width="164" height="55" viewBox="0 0 246 82" aria-hidden="true"><rect x="1" y="1" width="244" height="80" rx="11" fill="#080808" stroke="#b8b8b8" stroke-width="1.5"/>{LAADLOGO}<text x="85" y="31" fill="#fff" font-family="Arial, Helvetica, sans-serif" font-size="14.5">{e(knop)}</text><text x="85" y="62" fill="#fff" font-family="Arial, Helvetica, sans-serif" font-size="32" font-weight="600" letter-spacing="-0.6">Laadvrij</text></svg></a></div></div>
<div class="laadpaal" aria-hidden="true"><div class="lw"><span>{e(bezet)}</span><span>{e(vrij)}</span></div><svg viewBox="0 0 220 300"><rect x="30" y="10" width="160" height="360" rx="36" fill="#1C1533"/><rect class="lk" x="56" y="40" width="108" height="16" rx="8" fill="#CDF24E"/><circle class="lk" cx="110" cy="128" r="38" fill="#CDF24E"/><circle cx="110" cy="128" r="25" fill="#1C1533"/><path class="lk" d="M115 108 98 132h11l-4 16 17-24h-11z" fill="#CDF24E"/></svg></div></div>"""
def rit(t, mini=False):
    x = H[t]; r = x["rit"]; data = a(json.dumps(r, ensure_ascii=False))
    strook = "".join(f"<i>{DOOR}</i>" for _ in range(3)) + f'<i class="goed">{AFRIT}</i>'
    return f"""<div class="rit{' mini' if mini else ' r'}" id="rit" data-fase="afrit" data-weg="{r['weg']}" data-t="{data}"><canvas role="img" aria-label="{a(x['rlabel'])}"></canvas>
<div class="rs" aria-hidden="true"><div class="rs-boven"><div class="rs-kaart"><div class="rs-rij"><i class="rs-pijl"><b class="p-afrit">{AFRIT}</b><b class="p-door">{DOOR}</b><b class="p-links">{LINKS}</b><b class="p-doel"><svg viewBox="0 0 32 32"><path fill="currentColor" d="M16 4 27 27l-11-5.500L5 27z"/></svg></b><b class="p-er">{VLAG}</b></i><div><strong class="rs-af">250 m</strong><span class="rs-kop">{e(r['kop']['afrit'])}</span><span class="rs-regel"><em>{r['weg']}</em><span class="rs-sub">{e(r['sub']['afrit'])}</span></span></div></div>
<div class="rs-stroken">{strook}</div></div><div class="rs-pil"><i></i><span>{e(r['file'])}</span></div></div>
<div class="rs-onder"><div class="rs-aankomst"><strong class="rs-tijd">18:28</strong><span class="rs-rest">8 min</span></div><div class="rs-voorstel"><strong>{e(r['sneller'])}</strong><span>{e(r['via'])}</span><b>{e(r['om'])}</b></div></div>
<div class="rs-snel"><i class="rs-max">100</i><span><b class="rs-kmu">100</b>{r['kmu']}</span></div></div>
<button type="button" id="ritknop" aria-label="{a(r['pauze'])}"></button></div>"""
NAVI = f'<script src="/assets/navi.js?v={V}" defer></script>\n'
def vak(beeld, tekst, soort="", kleur="", i=0):
    return f'<article class="vak {soort} r" style="--i:{i}"><div class="beeld {kleur}">{beeld}</div><div class="t"><h3>{e(tekst[0])}</h3><p>{e(tekst[1])}</p></div></article>'
def autoscherm(t):
    k, tijd, aan = H[t]["auto"]
    return f"""<div class="autos" aria-hidden="true"><svg viewBox="0 0 640 344" preserveAspectRatio="xMidYMid slice"><rect width="640" height="344" fill="#EDEAF3"/><path d="M420-10h240v150L480 120Z" fill="#CBE5D6"/><path d="M60 250Q160 210 240 260T380 360H60Z" fill="#C5DDEA"/><g fill="none" stroke-linecap="round"><path d="M380 360V-20" stroke="#D6CDEE" stroke-width="74"/><path d="M450 360V-20" stroke="#D6CDEE" stroke-width="50"/><path d="M402 250C402 130 470 90 660 70" stroke="#fff" stroke-width="34"/><path class="streep" d="M380 360V-20M450 360V-20" stroke="#fff" stroke-width="4"/><path d="M402 262V238C402 130 470 90 660 70" stroke="#5B2CC9" stroke-width="13"/></g><g fill="#5B2CC9"><circle cx="402" cy="304" r="6" opacity=".7"/><circle cx="402" cy="322" r="5" opacity=".4"/><circle cx="402" cy="337" r="4" opacity=".2"/></g><path d="M402 236l23 50-23-11-23 11z" fill="#1C1533" stroke="#fff" stroke-width="6" stroke-linejoin="round"/><path d="M402 253l10 22-10-5-10 5z" fill="#CDF24E"/></svg>
<div class="ab">{MERK}<i></i><i></i></div><div class="ak">{AFRIT}<b>250 m</b>{e(k)}</div><div class="aa"><b>{tijd}</b>{e(aan)}</div></div>"""
def droid(t):
    x = H[t]; h, m, aan = x["droid"]
    return f'<div class="droid" aria-hidden="true"><ul><li class="l">{I["huis"]}{e(h)}</li><li>{I["weg"]}{e(m)}</li></ul><div class="dm"><p><b>{e(x["rit"]["kop"]["afrit"])}</b><span>250 m</span></p><div class="db"><i></i></div><small>{e(aan)}</small></div></div>'
def tegels(t):
    x = H[t]; out = []
    out.append(vak(f"""<div class="rkeus" aria-hidden="true"><ul>{"".join(f'<li{" class=nu" if i == 0 else ""}><b>{e(a_)}</b><span>{b}</span><em>{e(c)}</em></li>' for i, (a_, b, c) in enumerate(x["rk"]))}</ul><div class="stops"><i></i><s></s><b>1</b><span>{e(x["stop"][0])}</span><s></s><b>2</b><span>{e(x["stop"][1])}</span><s></s><u>{VLAG}</u></div></div>""", x["t_route"], "breed"))
    out.append(vak(f"""<div class="meld" aria-hidden="true"><ul>{"".join(f'<li style="--i:{i}">{I[k]}{e(n)}</li>' for i, (k, n) in enumerate(zip(("file", "ongeval", "auto", "obstakel", "mist", "glad"), x["meld"])))}</ul><div class="stem"><b>{e(x["nog"][0])}</b><span>{e(x["nog"][1])}</span><span>{e(x["nog"][2])}</span></div></div>""", x["t_meld"], "breed", "perzik", 1))
    out.append(f'<article class="vak vol r"><div class="t"><h3>{e(x["t_auto"][0])}</h3><p>{e(x["t_auto"][1])}</p></div><div class="beeld inkt">{autoscherm(t)}</div></article>')
    out.append(vak(f"""<div class="mee" aria-hidden="true"><strong>78</strong><span>{x["rit"]["kmu"]}</span><div class="wis">{"".join(f'<em style="--i:{i}"><i></i>{e(m)}</em>' for i, m in enumerate(x["mee"]))}</div></div>""", x["t_mee"], "", "inkt"))
    out.append(vak('<ul class="iconen drie" aria-hidden="true"><li style="--i:0"><svg viewBox="0 0 48 48"><path d="M24 6 42 42 24 33 6 42z" fill="#1C1533" stroke="#fff" stroke-width="4" stroke-linejoin="round"/><path d="m24 18 7 14-7-3.5L17 32z" fill="#CDF24E"/></svg></li><li style="--i:1"><svg viewBox="0 0 48 48"><rect x="13" y="4" width="22" height="40" rx="9" fill="#5B2CC9" stroke="#fff" stroke-width="3.5"/><path d="M16.5 17q7.5-4.5 15 0l-1.5 5H18zM18 34h12l1.5 4q-7.5 2.5-15 0z" fill="#1C1533"/><path d="M17 8.5h4M27 8.5h4" stroke="#CDF24E" stroke-width="3" stroke-linecap="round"/></svg></li><li style="--i:2"><svg viewBox="0 0 48 48"><path d="M24 3l8 11H16z" fill="#5B2CC9"/><circle cx="24" cy="27" r="16" fill="#5B2CC9" stroke="#fff" stroke-width="4"/><circle cx="24" cy="27" r="6" fill="#CDF24E"/></svg></li></ul>', x["t_icoon"], "", "", 1))
    out.append(vak(f"""<div class="modus" aria-hidden="true"><ul>{"".join(f'<li style="--i:{i}">{I[k]}{e(m[0])}</li>' for i, (k, m) in enumerate(zip(("auto", "fiets", "lopen"), x["modus"])))}</ul><div class="wis">{"".join(f'<p style="--i:{i}"><b>{e(m[1])}</b> {m[2]}</p>' for i, m in enumerate(x["modus"]))}</div></div>""", x["t_modus"], "", "perzik", 2))
    out.append(vak(f"""<div class="pols" aria-hidden="true">{"".join(f'<div style="--i:{i}"><p>{k}{e(m[0])}</p><span>{e(m[1])}</span><b>{e(m[2])}</b></div>' for i, (k, m) in enumerate(zip((RECHTS, AFRIT, ""), x["pols"])))}</div>""", x["t_pols"], "breed"))
    v = x["vert"]
    out.append(vak(f"""<div class="vert" aria-hidden="true"><div>{e(v[0])}<strong>{v[1]}</strong></div><b>{e(v[2])}</b><span>{I["bel"]}{e(v[3])}</span></div>""", x["t_vert"], "breed", "perzik", 1))
    out.append(vak(f"""<svg viewBox="0 0 400 270" width="100%" height="100%" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><rect width="400" height="270" fill="#ECEAF2"/><path d="M250-10h170v90l-160 14z" fill="#CBE5D6"/><g stroke="#fff" stroke-linecap="round"><path d="M-10 96L420 82" stroke-width="16"/><path d="M-10 214L420 200" stroke-width="13"/><path d="M96-10L112 290" stroke-width="14"/><path d="M258-10L276 290" stroke-width="12"/></g><path class="loop" d="M316 85 266 87 271 204 107 210 103 146" fill="none" stroke="#5B2CC9" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/><rect x="72" y="86" width="62" height="62" rx="20" fill="#5B2CC9" stroke="#fff" stroke-width="5"/><text x="103" y="130" text-anchor="middle" font-family="Bricolage,sans-serif" font-weight="700" font-size="38" fill="#fff">P</text><circle cx="318" cy="85" r="14" fill="#1C1533" stroke="#fff" stroke-width="5"/><circle cx="318" cy="85" r="5" fill="#CDF24E"/><rect x="125" y="138" width="128" height="36" rx="18" fill="#1C1533"/><text x="189" y="162" text-anchor="middle" font-family="Figtree,sans-serif" font-weight="700" font-size="16" fill="#fff">{e(x["lopen"])}</text></svg>""", x["t_terug"]))
    out.append(vak(f"""<div class="iphone" aria-hidden="true"><div class="rl"><b>{AFRIT}</b><div><strong>250 m</strong><span>{e(x["rit"]["kop"]["afrit"])}</span></div><em>18:24</em></div><ul><li>{I["huis"]}</li><li class="l">{I["weg"]}</li><li>{I["meld"]}</li><li>{I["p"]}</li></ul></div>""", x["t_iphone"], "", "", 1))
    out.append(vak(droid(t), x["t_droid"], "", "inkt", 2))
    f = x["flits"]
    out.append(f"""<article class="vak vol r"><div class="t"><h3>{e(x["t_flits"][0])}</h3><p>{e(x["t_flits"][1])}</p></div><div class="beeld inkt"><div class="traject" aria-hidden="true"><div class="tk"><i>100</i><div><strong>97</strong><span>{x["rit"]["kmu"]} {e(f[0])}</span></div></div><div class="tb"><i></i></div><div class="tv"><span>{e(f[1])}</span><span>{e(f[2])}</span></div></div></div></article>""")
    return '<div class="bento">' + "\n".join(out) + "</div>"
def tocht(t):
    x, y = H[t], T[t]; baan = '<li class="baan" aria-hidden="true">' + "".join(f'<i class="b" style="--i:{i}"></i>' for i in range(4)) + "</li>"; out = ""
    ic = [("server", "route"), ("server",), ("kaart",), ("server", "mensen")]
    for n, ((naam, wat, waar, hoe), hal) in enumerate(zip(y["pr"], x["haltes"])):
        ket = f'<li><i>{I["tel"]}</i><b>{e(x["toestel"])}</b></li>' + "".join(f'{baan}<li><i>{I[ic[n][j]]}</i><b>{e(b)}</b><span>{e(c)}</span></li>' for j, (b, c) in enumerate(hal))
        out += f'<div class="tp"><h3>{e(naam)}</h3><ul class="lijn">{ket}</ul><dl class="tv3"><div><dt>{e(x["gaat"])}</dt><dd>{e(wat)}</dd></div><div><dt>{e(y["pkop"][2])}</dt><dd>{e(waar)}</dd></div><div><dt>{e(x["hoelang"])}</dt><dd><span class="stand">{e(hoe)}</span></dd></div></dl></div>'
    kn = "".join(f'<button type="button" aria-pressed="false">{e(r[0])}</button>' for r in y["pr"])
    th = "".join(f"<li>{I[k]}{e(n)}</li>" for k, n in zip(("huis", "ster", "route", "p"), x["thuis"]))
    return f"""<div class="tocht"><h2>{e(y["pk"])}</h2><p class="onder">{e(y["pi"])}</p><div class="tk4" hidden>{kn}</div><div aria-live="polite">{out}</div>
<div class="thuis"><div><h3>{e(x["tk"])}</h3><p>{e(x["tt"])} <a href="{pad(t, "privacy")}">{e(y["ph"])}</a></p></div><ul>{th}</ul></div></div>"""
def foto(t, n, alt, k=""): return f'<div class="tel {k}"><img src="/assets/app/{n}.webp?v={V}" width="600" height="{HOOG[n]}" alt="{a(alt)}" loading="lazy"></div>'
def e(t): return html.escape(t, quote=False).replace("'", "’")
def pad(t, p=""): return ("/" if t == "nl" else f"/{t}/") + (p + "/" if p else "")

def pagina(t, p, titel, oms, inhoud, extra="", index=True):
    x = T[t]; canon = URL + pad(t, p); ot = "nl" if t == "nl" else "en"; on = p if index and p else "home"; og = f"{URL}/og/{on}-{ot}.jpg?v={V}"; oa = a(OGALT[on][ot]); m = x["menu"]; thuis = pad(t)
    alt = "".join(f'<link rel="alternate" hreflang="{k}" href="{URL}{pad(k, p)}">' for k in T) + f'<link rel="alternate" hreflang="x-default" href="{URL}{pad("en", p)}">' if index else ""
    talen = "".join(f'<li><a href="{pad(k, p if index else "")}" hreflang="{k}" lang="{k}"{" aria-current=\"true\"" if k == t else ""}>{T[k]["naam"]}</a></li>' for k in T)
    ttl, o = html.escape(titel), html.escape(oms)
    h = f'''<!doctype html>
<!--
{EIG}
-->
<html lang="{t}">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>{ttl}</title><meta name="description" content="{o}">
<meta name="robots" content="{'index, follow, max-image-preview:large' if index else 'noindex'}">
{f'<link rel="canonical" href="{canon}">' if index else ''}{alt}
<meta name="application-name" content="Routevrij"><meta name="apple-mobile-web-app-title" content="Routevrij"><meta name="format-detection" content="telephone=no"><meta name="theme-color" content="#F6F4FB">
<meta property="og:type" content="website"><meta property="og:site_name" content="Routevrij"><meta property="og:locale" content="{LOC[t]}"><meta property="og:title" content="{ttl}"><meta property="og:description" content="{o}"><meta property="og:url" content="{canon}">
<meta property="og:image" content="{og}"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta property="og:image:type" content="image/jpeg"><meta property="og:image:alt" content="{oa}">{"".join(f'<meta property="og:locale:alternate" content="{LOC[k]}">' for k in T if k != t)}
<meta name="twitter:card" content="summary_large_image"><meta name="twitter:title" content="{ttl}"><meta name="twitter:description" content="{o}"><meta name="twitter:image" content="{og}"><meta name="twitter:image:alt" content="{oa}">
<link rel="icon" href="/favicon.ico" sizes="32x32"><link rel="icon" href="/favicon.svg" type="image/svg+xml"><link rel="apple-touch-icon" href="/apple-touch-icon.png"><link rel="manifest" href="/site.webmanifest">
<link rel="preload" href="/assets/fonts/bricolage.woff2" as="font" type="font/woff2" crossorigin><link rel="stylesheet" href="/assets/site.css?v={V}"><script src="/assets/site.js?v={V}" defer></script>
{extra}</head>
<body>
<a class="skip" href="#inhoud">{e(x["skip"])}</a>
<div class="balk"><ul class="w">{"".join(f'<li class="vink">{e(b)}</li>' for b in H[t]["balk"])}</ul></div>
<header><div class="w"><a class="merk" href="{thuis}">{MERK}Routevrij</a><nav aria-label="Routevrij"><ul><li><a href="{thuis}#navigatie">{e(H[t]["mnav"])}</a></li><li><a href="{thuis}#privacy">{e(m[0])}</a></li><li><a href="{thuis}#functies">{e(m[1])}</a></li><li><a href="{thuis}#landen">{e(m[2])}</a></li><li><a href="{thuis}#vragen">{e(m[3])}</a></li><li><a class="knop" href="{thuis}#download">{e(x["download"])}</a></li></ul></nav></div></header>
<main id="inhoud">
{inhoud}
</main>
<footer><div class="w"><div class="k"><div><a class="merk" href="{thuis}">{MERK}Routevrij</a><a class="meer" href="https://lrvdlinden.app">{LR}<span><b>{e(x["meer"])}</b><small>{e(x["meero"])}</small></span></a></div>
<div><h2>{e(x["hulp"])}</h2><ul><li><a href="{pad(t, "support")}">{e(x["sh"])}</a></li><li><a href="{pad(t, "android")}">{e(x["ah"])}</a></li><li><a href="{pad(t, "privacy")}">{e(x["ph"])}</a></li><li><a href="https://lrvdlinden.app/contact">{e(x["contact"])}</a></li></ul></div>
<div><h2>{e(x["taal"])}</h2><ul>{talen}</ul></div></div>
<p class="eind">© <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> · <a href="{pad(t, "support")}#bronnen">{e(x["bronnen"])}</a><br>© 2027 Routevrij · <a href="https://pixelforges.nl">PixelForges</a></p></div></footer>
</body></html>
'''
    f = W / pad(t, p).strip("/") / "index.html" if index else W / "404.html"
    f.parent.mkdir(parents=True, exist_ok=True); f.write_text(h, encoding="utf-8")

def winkels(t):
    x = T[t]
    return f'''<div class="winkels"><span class="winkel" role="img" aria-label="App Store: {a(x["binnenkort"])}"><img src="/assets/app-store-badge.svg" width="165" height="55" alt=""><span class="binnenkort-pil">{e(x["binnenkort"])}</span></span>{android(t, pad(t, "android"))}</div>'''
def kruimel(t, naam, p): return f'<script type="application/ld+json">{json.dumps({"@context": "https://schema.org", "@type": "BreadcrumbList", "itemListElement": [{"@type": "ListItem", "position": 1, "name": "Routevrij", "item": URL + pad(t)}, {"@type": "ListItem", "position": 2, "name": naam, "item": URL + pad(t, p)}]}, ensure_ascii=False)}</script>'
ld = lambda d: f'<script type="application/ld+json">{json.dumps(d, ensure_ascii=False)}</script>'

for t, x in T.items():
    h = H[t]
    def cel(c, k): return f'<td data-k="{a(k)}" class="{"nee" if c.split(",")[0] in ("Nee", "Nein", "Non", "No") else "" if c in ("Ja", "Oui", "Yes") else "half"}"><span>{e(c)}</span></td>'
    landen = "".join(f'<tr><th scope="row">{e(r[0])}</th>' + "".join(cel(c, x["lh"][i + 1]) for i, c in enumerate(r[1:])) + "</tr>" for r in x["l"])
    wijzer = "".join(f"<div>{k}<p><b>{m}</b><span>{e(d)}, {e(s_)}</span></p></div>" for k, (m, d, s_) in zip((RECHTS, LINKS, LINKS, RECHTS, DOOR), h["bocht"])).replace("<p>", "<span>").replace("</p>", "</span>")
    band = "".join(f"<li><i></i>{e(b)}</li>" for b in h["band"]); fotos = [f"{t}-navikeuze", f"{t}-naviklaar"]
    app = {"@context": "https://schema.org", "@type": "MobileApplication", "name": "Routevrij", "url": URL + pad(t), "description": x["oms"], "applicationCategory": "TravelApplication", "operatingSystem": "iOS 17, watchOS 10, Android 8", "inLanguage": list(T), "offers": {"@type": "Offer", "price": "0", "priceCurrency": "EUR"}, "author": {"@type": "Organization", "name": "PixelForges", "url": "https://pixelforges.nl"}}
    vragen = {"@context": "https://schema.org", "@type": "FAQPage", "mainEntity": [{"@type": "Question", "name": q, "acceptedAnswer": {"@type": "Answer", "text": a}} for q, a in x["v"]]}
    sk = "".join(f'<circle cx="256" cy="{350 + i * 34}" r="{24 - i * 1.5}" style="--n:{i}"/>' for i in range(10))
    pagina(t, "", x["titel"], x["oms"], f'''<div class="w hero"><div><h1>{x["h1"].replace("'", "’")}</h1><p class="in">{e(x["in_"])}</p><ul class="lijst">{"".join(f'<li class="vink">{e(b[0])}</li>' for b in h["rp"][:3])}</ul>{winkels(t)}</div>
<div class="toneel">{kaart()}<div class="wijzer" aria-hidden="true">{wijzer}</div><p>{e(x["spoor"])}</p></div></div>
<div class="band" aria-hidden="true"><ul>{band * 4}</ul></div>
<section id="navigatie"><div class="w"><div class="kop r"><h2>{e(h["nk"])}</h2><p>{e(h["ni"])}</p></div>{rit(t)}
<ul class="ritpunten">{"".join(f'<li class="r" style="--i:{i}"><h3>{e(b)}</h3><p>{e(c)}</p></li>' for i, (b, c) in enumerate(h["rp"]))}</ul></div></section>
<section id="privacy" style="padding-top:0"><div class="w">{tocht(t)}</div></section>
<section style="padding-top:0"><div class="w duo"><div class="r"><h2>{e(h["dk"])}</h2><p>{e(h["dt"])}</p><ul class="lijst">{"".join(f'<li class="vink">{e(b)}</li>' for b in h["dl"])}</ul></div><div class="tellen r">{foto(t, fotos[0], h["alt"][0], "a")}{foto(t, fotos[1], h["alt"][1], "b")}</div></div></section>
<section id="functies" style="padding-top:0"><div class="w"><div class="kop r"><h2>{e(x["fk"])}</h2><p>{e(h["fi"])}</p></div>{tegels(t)}</div></section>
<section id="landen"><div class="w"><div class="kop r"><h2>{e(x["lk"])}</h2><p>{e(x["li"])}</p></div><table class="landt r"><thead><tr><td></td>{"".join(f'<th scope="col">{e(k)}</th>' for k in x["lh"][1:])}</tr></thead><tbody>{landen}</tbody></table></div></section>
<section id="laadvrij" style="padding-top:0"><div class="w">{laadvrij(t)}</div></section>
<section id="vragen"><div class="w smal"><h2>{e(x["vk"])}</h2>{"".join(f"<details><summary>{e(q)}</summary><p>{e(b)}</p></details>" for q, b in x["v"])}</div></section>
<section id="download" style="padding-top:0"><div class="w"><div class="slot"><h2>{e(x["slot"])}</h2>{winkels(t)}<svg class="sk" viewBox="90 50 332 640" aria-hidden="true"><path d="{PIJL}" fill="#fff" stroke="#fff" stroke-width="22" stroke-linejoin="round"/><g fill="#CDF24E">{sk}</g></svg></div></div></section>''', NAVI + ld(app) + ld(vragen))
    fe, le = h["feit"], h["leeg"]
    ik = ("route", "stem", "file", "meld", "weg", "scherm", "p", "klok", "slot")
    pagina(t, "android", x["at"], x["ao"], f'''<div class="w apagina"><nav class="kruimel" aria-label="Routevrij"><a href="{pad(t)}">Routevrij</a> › <span aria-current="page">Android</span></nav>
<div class="ahero"><div><h1>{e(h["ah2"])} <em>{e(h["ahs"])}</em></h1><p class="in">{e(h["ai2"])}</p>
<div class="winkels">{android(t, "/download/routevrij.apk", " data-apk hidden download")}<a class="winkel" href="#installeren" data-geen-apk aria-label="Android (APK): {a(x["binnenkort"])}">{android(t, "#").split(">", 1)[1][:-4]}<span class="binnenkort-pil">{e(x["binnenkort"])}</span></a></div>
<dl class="feiten"><div><dt>{e(fe[0])}</dt><dd data-f="versie">{e(le[0])}</dd></div><div><dt>{e(fe[1])}</dt><dd data-f="grootte">{e(le[1])}</dd></div><div><dt>{e(fe[2])}</dt><dd data-f="datum">{e(le[2])}</dd></div><div><dt>{e(fe[3])}</dt><dd>{e(x["aeis"])}</dd></div><div class="vol"><dt>{e(fe[4])}</dt><dd data-f="nieuw">{e(h["eerste"])}</dd></div><div class="vol" data-apk hidden><dt>{e(x["asha"])}</dt><dd class="sha" data-f="sha"></dd></div></dl></div>
<div class="toest"><div class="tel">{rit(t, True)}</div></div></div>
<h2 class="eerst">{e(h["ak"])}</h2><div class="kaartjes">{"".join(f'<div class="kaartje r" style="--i:{i % 3}"><div class="ico">{I[k]}</div><h3>{e(b)}</h3><p>{e(c)}</p></div>' for i, (k, (b, c)) in enumerate(zip(ik, h["ak9"])))}</div>
<h2>{e(h["sk"])}</h2><div class="rij4">{"".join(f'<figure class="r" style="--i:{i}">{foto(t, f"{t}-android-{n}", b)}<figcaption>{e(b)}</figcaption></figure>' for i, (n, b) in enumerate(zip(("bestemming", "navigatie", "melden", "privacy"), h["salt"])))}</div>
<div class="snel2">{vak(droid(t), (h["sn"], h["snt"]), "", "inkt")}{vak(autoscherm(t), h["t_auto"], "", "perzik", 1)}</div>
<h2 id="installeren">{e(h["ik"])}</h2><p class="noot">{e(h["ii"])}</p><ol class="vier">{"".join(f'<li class="r" style="--i:{i % 2}"><h3>{e(b)}</h3><p>{e(c)}{" " + e(h["protect"]) if i == 2 else ""}</p></li>' for i, (b, c) in enumerate(x["astap"]))}</ol><p class="noot">{e(x["aup"])}</p>
{laadvrij(t)}
<h2>{e(h["gk"])}</h2><p>{e(h["gt"])} <a href="{pad(t, "privacy")}">{e(x["ph"])}</a></p><p class="noot">{e(h["hulpvraag"])} <a href="{pad(t, "support")}">{e(x["sh"])}</a></p></div>''', NAVI + kruimel(t, x["ah"], "android"))
    pagina(t, "support", x["st"], x["so"], f'''<div class="w tekst"><h1>{e(x["sh"])}</h1>{"".join(f"<h2>{e(a)}</h2><p>{e(b)}</p>" for a, b in x["s"])}<p class="los">{e(x["scontact"])} <a href="https://lrvdlinden.app/contact">lrvdlinden.app/contact</a>.</p><h2 id="bronnen">{e(x["bronnen"])}</h2><p>{e(x["bron"])}</p></div>''', kruimel(t, x["sh"], "support"))
    pagina(t, "privacy", x["pt"], x["po"], f'''<div class="w tekst"><h1>{e(x["ph"])}</h1><p class="klein">{e(x["pd"])}</p>{"".join(f"<h2>{e(a)}</h2><p>{e(b)}{' <a href=\"https://lrvdlinden.app/contact\">lrvdlinden.app/contact</a>.' if i == len(x['p']) - 1 else ''}</p>" for i, (a, b) in enumerate(x["p"]))}</div>''', kruimel(t, x["ph"], "privacy"))
x = T["en"]
pagina("en", "404", "404 | Routevrij", x["nfo"], "".join(f'<div class="w tekst" lang="{t}"><h{1 if t == "nl" else 2}>{e(y["nf"])}</h{1 if t == "nl" else 2}><p>{e(y["nfo"])} <a href="{pad(t)}">{e(y["nfk"])}</a></p></div>' for t, y in T.items()), index=False)
(W / "robots.txt").write_text(f"User-agent: *\nAllow: /\nSitemap: {URL}/sitemap.xml\n")
rij = lambda t, p: f'<url><loc>{URL}{pad(t, p)}</loc><lastmod>2027-01-01</lastmod>' + "".join(f'<xhtml:link rel="alternate" hreflang="{k}" href="{URL}{pad(k, p)}"/>' for k in T) + "</url>\n"
(W / "sitemap.xml").write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n' + "".join(rij(t, p) for p in ("", "android", "support", "privacy") for t in T) + "</urlset>\n")
(W / "site.webmanifest").write_text(json.dumps({"name": "Routevrij", "short_name": "Routevrij", "start_url": "/", "display": "browser", "background_color": "#F6F4FB", "theme_color": "#5B2CC9", "icons": [{"src": "/assets/icon-192.png", "sizes": "192x192", "type": "image/png"}, {"src": "/assets/icon-512.png", "sizes": "512x512", "type": "image/png"}]}, indent=1))
print("site:", len(list(W.rglob("*.html"))), "pagina's")
