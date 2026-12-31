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
"""Maakt routevrij.lrvdlinden.app in website/, in vier talen.  python3 tools/bouw_site.py   Teksten: tools/teksten.py"""
import html, json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from teksten import T
W = pathlib.Path(__file__).resolve().parent.parent / "website"; URL = "https://routevrij.lrvdlinden.app"; V = "1"
EIG = "\n".join(l[2:] if l.startswith("# ") else "" for l in pathlib.Path(__file__).read_text().split("\n")[1:11])
LOC = {"nl": "nl_NL", "de": "de_DE", "fr": "fr_BE", "en": "en_GB"}
LR = '<svg width="52" height="52" viewBox="0 0 512 512" aria-hidden="true"><rect width="512" height="512" rx="116" fill="#121726"/><path d="M132 146V370H232M292 370V146H340A62 62 0 0 1 340 270H292M338 270L390 370" fill="none" stroke="#fff" stroke-width="46" stroke-linecap="round" stroke-linejoin="round"/><circle cx="404" cy="126" r="34" fill="#4C6BFF"/></svg>'
PIJL = "M256 78L386 316Q394 336 372 330L256 291L140 330Q118 336 126 316Z"
MERK = f'<svg class="logo" viewBox="0 0 512 512" aria-hidden="true"><rect width="512" height="512" rx="116" fill="#5B2CC9"/><path d="{PIJL}" fill="#fff" stroke="#fff" stroke-width="22" stroke-linejoin="round"/><g fill="#CDF24E"><circle cx="256" cy="356" r="27"/><circle cx="256" cy="414" r="19" opacity=".75"/><circle cx="256" cy="458" r="12" opacity=".5"/></g></svg>'
# De route in de kop: de pijl rijdt, en het spoor achter hem verdwijnt.
WEG = "M250 700V560Q250 500 310 500H420Q480 500 480 440V330Q480 270 420 270H230Q170 270 170 210V-40"
STIPPEN = 26
def kaart():
    s = "".join(f'<circle r="{9 if i % 3 else 12}" style="--n:{i}"/>' for i in range(STIPPEN))
    return f'''<svg class="kaart" viewBox="0 0 620 700" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><rect width="620" height="700" fill="#E2D8FB"/>
<path d="M-20 90Q180 140 330 60T640 110V-20H-20Z" fill="#C9BAF3" opacity=".55"/><path d="M620 520Q500 560 470 640T360 720H640Z" fill="#CDF24E" opacity=".5"/>
<g fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round"><g stroke-width="20"><path d="M-20 400H640M90 -20V720M560 -20V720M-20 150H640M-20 610H640"/></g><g stroke-width="12" opacity=".8"><path d="M340 -20V270M340 500V720M170 270V500M-20 330H170M250 400V500M480 150V270"/></g><path id="weg" d="{WEG}" stroke-width="40"/></g>
<g class="spoor" fill="#5B2CC9">{s}</g>
<g class="pijl"><g transform="scale(.23) translate(-256 -225)"><path d="{PIJL}" fill="#5B2CC9" stroke="#fff" stroke-width="64" stroke-linejoin="round"/><path d="{PIJL}" fill="#5B2CC9" stroke="#5B2CC9" stroke-width="18" stroke-linejoin="round"/></g></g></svg>'''
def e(t): return html.escape(t, quote=False).replace("'", "’")
def pad(t, p=""): return ("/" if t == "nl" else f"/{t}/") + (p + "/" if p else "")

def pagina(t, p, titel, oms, inhoud, extra="", index=True):
    x = T[t]; canon = URL + pad(t, p); og = f"{URL}/og/{t}.jpg?v={V}"; m = x["menu"]; thuis = pad(t)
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
<meta property="og:image" content="{og}"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta property="og:image:alt" content="{ttl}">
<meta name="twitter:card" content="summary_large_image"><meta name="twitter:title" content="{ttl}"><meta name="twitter:description" content="{o}"><meta name="twitter:image" content="{og}">
<link rel="icon" href="/favicon.ico" sizes="32x32"><link rel="icon" href="/favicon.svg" type="image/svg+xml"><link rel="apple-touch-icon" href="/apple-touch-icon.png"><link rel="manifest" href="/site.webmanifest">
<link rel="preload" href="/assets/fonts/bricolage.woff2" as="font" type="font/woff2" crossorigin><link rel="stylesheet" href="/assets/site.css?v={V}"><script src="/assets/site.js?v={V}" defer></script>
{extra}</head>
<body>
<a class="skip" href="#inhoud">{e(x["skip"])}</a>
<header><div class="w"><a class="merk" href="{thuis}">{MERK}Routevrij</a><nav aria-label="Routevrij"><ul><li><a href="{thuis}#privacy">{e(m[0])}</a></li><li><a href="{thuis}#functies">{e(m[1])}</a></li><li><a href="{thuis}#landen">{e(m[2])}</a></li><li><a href="{thuis}#vragen">{e(m[3])}</a></li></ul></nav><a class="knop klein" href="{thuis}#download">{e(x["download"])}</a></div></header>
<main id="inhoud">
{inhoud}
</main>
<footer><div class="w"><div class="k"><div><a class="merk" href="{thuis}">{MERK}Routevrij</a><a class="meer" href="https://lrvdlinden.app">{LR}<span><b>{e(x["meer"])}</b><small>{e(x["meero"])}</small></span></a></div>
<div><h2>{e(x["hulp"])}</h2><ul><li><a href="{pad(t, "support")}">{e(x["sh"])}</a></li><li><a href="{pad(t, "android")}">{e(x["ah"])}</a></li><li><a href="{pad(t, "privacy")}">{e(x["ph"])}</a></li><li><a href="https://lrvdlinden.app/contact">{e(x["contact"])}</a></li></ul></div>
<div><h2>{e(x["taal"])}</h2><ul>{talen}</ul></div></div>
<p class="eind">© <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> · <a href="{pad(t, "support")}#bronnen">{e(x["bronnen"])}</a><br>© 2026 Routevrij · <a href="https://pixelforges.nl">PixelForges</a></p></div></footer>
</body></html>
'''
    f = W / pad(t, p).strip("/") / "index.html" if index else W / "404.html"
    f.parent.mkdir(parents=True, exist_ok=True); f.write_text(h, encoding="utf-8")

def winkels(t):
    x = T[t]
    return f'''<div class="winkels"><span class="winkel" role="img" aria-label="App Store: {e(x["binnenkort"])}"><img src="/assets/app-store-badge.svg" width="165" height="55" alt=""><span class="pil">{e(x["binnenkort"])}</span></span><a class="knop donker" href="{pad(t, "android")}"><span>{e(x["android_knop"])}<small>{e(x["apk"])}</small></span></a></div>'''
def kruimel(t, naam, p): return f'<script type="application/ld+json">{json.dumps({"@context": "https://schema.org", "@type": "BreadcrumbList", "itemListElement": [{"@type": "ListItem", "position": 1, "name": "Routevrij", "item": URL + pad(t)}, {"@type": "ListItem", "position": 2, "name": naam, "item": URL + pad(t, p)}]}, ensure_ascii=False)}</script>'
ld = lambda d: f'<script type="application/ld+json">{json.dumps(d, ensure_ascii=False)}</script>'

for t, x in T.items():
    kop = x["pkop"]
    rijen = "".join(f'<tr><th scope="row">{e(a)}</th><td data-k="{e(kop[1])}">{e(b)}</td><td data-k="{e(kop[2])}">{e(c)}</td><td data-k="{e(kop[3])}"><span class="stand">{e(d)}</span></td></tr>' for a, b, c, d in x["pr"])
    landen = "".join(f'<tr><th scope="row">{e(r[0])}</th>' + "".join(f'<td data-k="{e(x["lh"][i + 1])}">{e(c)}</td>' for i, c in enumerate(r[1:])) + "</tr>" for r in x["l"])
    app = {"@context": "https://schema.org", "@type": "MobileApplication", "name": "Routevrij", "url": URL + pad(t), "description": x["oms"], "applicationCategory": "TravelApplication", "operatingSystem": "iOS 17, watchOS 10, Android 8", "inLanguage": list(T), "offers": {"@type": "Offer", "price": "0", "priceCurrency": "EUR"}, "author": {"@type": "Organization", "name": "PixelForges", "url": "https://pixelforges.nl"}}
    vragen = {"@context": "https://schema.org", "@type": "FAQPage", "mainEntity": [{"@type": "Question", "name": q, "acceptedAnswer": {"@type": "Answer", "text": a}} for q, a in x["v"]]}
    pagina(t, "", x["titel"], x["oms"], f'''<section class="hero"><div class="w"><div class="tekst"><h1>{x["h1"].replace("'", "’")}</h1><p class="in">{e(x["in_"])}</p>{winkels(t)}<ul class="punten">{"".join(f"<li>{e(a)}</li>" for a in x["punten"])}</ul></div>
<figure>{kaart()}<figcaption>{e(x["spoor"])}</figcaption></figure></div></section>
<section id="privacy"><div class="w"><h2>{e(x["pk"])}</h2><p class="onder">{e(x["pi"])}</p><table class="lijst"><thead><tr>{"".join(f'<th scope="col">{e(k)}</th>' for k in kop)}</tr></thead><tbody>{rijen}</tbody></table><p class="blijft">{e(x["blijft"])} <a href="{pad(t, "privacy")}">{e(x["ph"])}</a></p></div></section>
<section id="functies" class="paars"><div class="w"><h2>{e(x["fk"])}</h2><dl>{"".join(f"<div><dt>{e(a)}</dt><dd>{e(b)}</dd></div>" for a, b in x["f"])}</dl></div></section>
<section id="landen"><div class="w"><h2>{e(x["lk"])}</h2><p class="onder">{e(x["li"])}</p><table class="lijst landen"><thead><tr><td></td>{"".join(f'<th scope="col">{e(k)}</th>' for k in x["lh"][1:])}</tr></thead><tbody>{landen}</tbody></table></div></section>
<section id="vragen"><div class="w smal"><h2>{e(x["vk"])}</h2>{"".join(f"<details><summary>{e(q)}</summary><p>{e(a)}</p></details>" for q, a in x["v"])}</div></section>
<section id="download" class="slot"><div class="w"><h2>{e(x["slot"])}</h2>{winkels(t)}</div></section>''', ld(app) + ld(vragen))
    pagina(t, "android", x["at"], x["ao"], f'''<div class="w smal blad"><h1>{e(x["ah"])}</h1><p class="in">{e(x["ai"])}</p>
<div class="haal" data-android><a class="knop" href="/download/routevrij.apk" download hidden>{e(x["aknop"])}</a><p data-wacht>{e(x["awacht"])}</p><p class="klein">{e(x["aeis"])}<span data-info hidden> · {e(x["aver"])} <span data-v></span> · <span data-mb></span> MB</span></p></div>
<ol class="stap">{"".join(f"<li><h2>{e(a)}</h2><p>{e(b)}</p></li>" for a, b in x["astap"])}</ol><p>{e(x["aup"])}</p><p class="sha" data-sha hidden>{e(x["asha"])}<br><code></code></p></div>''', kruimel(t, x["ah"], "android"))
    pagina(t, "support", x["st"], x["so"], f'''<div class="w smal blad"><h1>{e(x["sh"])}</h1>{"".join(f"<h2>{e(a)}</h2><p>{e(b)}</p>" for a, b in x["s"])}<p class="los">{e(x["scontact"])} <a href="https://lrvdlinden.app/contact">lrvdlinden.app/contact</a>.</p><h2 id="bronnen">{e(x["bronnen"])}</h2><p>{e(x["bron"])}</p></div>''', kruimel(t, x["sh"], "support"))
    pagina(t, "privacy", x["pt"], x["po"], f'''<div class="w smal blad"><h1>{e(x["ph"])}</h1><p class="klein">{e(x["pd"])}</p>{"".join(f"<h2>{e(a)}</h2><p>{e(b)}{' <a href=\"https://lrvdlinden.app/contact\">lrvdlinden.app/contact</a>.' if i == len(x['p']) - 1 else ''}</p>" for i, (a, b) in enumerate(x["p"]))}</div>''', kruimel(t, x["ph"], "privacy"))
x = T["en"]
pagina("en", "404", "404 | Routevrij", x["nfo"], "".join(f'<div class="w smal blad" lang="{t}"><h{1 if t == "nl" else 2}>{e(y["nf"])}</h{1 if t == "nl" else 2}><p>{e(y["nfo"])} <a href="{pad(t)}">{e(y["nfk"])}</a></p></div>' for t, y in T.items()), index=False)
(W / "robots.txt").write_text(f"User-agent: *\nAllow: /\nSitemap: {URL}/sitemap.xml\n")
rij = lambda t, p: f'<url><loc>{URL}{pad(t, p)}</loc><lastmod>2026-12-31</lastmod>' + "".join(f'<xhtml:link rel="alternate" hreflang="{k}" href="{URL}{pad(k, p)}"/>' for k in T) + "</url>\n"
(W / "sitemap.xml").write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n' + "".join(rij(t, p) for p in ("", "android", "support", "privacy") for t in T) + "</urlset>\n")
(W / "site.webmanifest").write_text(json.dumps({"name": "Routevrij", "short_name": "Routevrij", "start_url": "/", "display": "browser", "background_color": "#F6F4FB", "theme_color": "#5B2CC9", "icons": [{"src": "/assets/icon-192.png", "sizes": "192x192", "type": "image/png"}, {"src": "/assets/icon-512.png", "sizes": "512x512", "type": "image/png"}]}, indent=1))
print("site:", len(list(W.rglob("*.html"))), "pagina's")
