# © 2026 PixelForges. Alle rechten voorbehouden / All rights reserved. https://pixelforges.nl · hallo@pixelforges.nl
"""Deelafbeeldingen (1200x630) in website/og/, per pagina in het Nederlands en Engels.  python3 tools/og.py  (vraagt Playwright met Chrome)
Duitse en Franse pagina's gebruiken de Engelse afbeelding. Eerst bouw_site.py draaien; daarna daar V verhogen."""
import functools, http.server, pathlib, re, threading
from playwright.sync_api import sync_playwright
W = pathlib.Path(__file__).resolve().parent.parent / "website"
# kop (em = accent) en regel eronder
OG = {"home": dict(nl=("Navigeren zonder <em>volger</em>", "Gratis, zonder account en zonder reclame"), en=("Navigate without a <em>follower</em>", "Free, without an account or ads")),
      "android": dict(nl=("Routevrij voor <em>Android</em>", "Rechtstreeks van onze site, zonder Google-account"), en=("Routevrij for <em>Android</em>", "Straight from our site, without a Google account")),
      "privacy": dict(nl=("Wat achter je ligt, <em>verdwijnt</em>", "Lees welke gegevens de app gebruikt en hoe lang"), en=("What is behind you <em>disappears</em>", "Read which data the app uses and for how long")),
      "support": dict(nl=("Hulp nodig <em>onderweg?</em>", "Geen stem, locatie of files? Zo los je het op"), en=("Need help on <em>the road?</em>", "No voice, location or traffic? Here is the fix"))}
CSS = """*{animation:none!important;transition:none!important}body{width:1200px;height:630px;overflow:hidden;position:relative;background:var(--b);color:var(--k)}
.og{position:absolute;z-index:5;left:0;top:0;bottom:0;width:600px;padding:62px 0 0 70px;box-sizing:border-box}.og .merk{font-size:40px;gap:16px;color:inherit}.og .merk .logo{width:66px;height:66px}
.og h1{font-size:92px;line-height:.97;letter-spacing:-.045em;margin:62px 0 0;text-wrap:balance}.og em{font-style:normal;color:var(--a);display:block}.og p{position:absolute;left:70px;bottom:58px;font-size:29px;line-height:1.3;font-weight:600;max-width:440px;text-wrap:balance}
#rit,.r{opacity:1!important}#ritknop{display:none}.tel{box-shadow:0 30px 70px rgba(28,21,51,.4)}
.home{--b:#5B2CC9;--k:#fff;--a:#CDF24E}.home .og{background:#5B2CC9;border-radius:0 64px 64px 0;width:640px;box-shadow:0 0 60px rgba(28,21,51,.3)}.home #rit{position:absolute;left:470px;top:0;width:730px;height:630px;border-radius:0;margin:0}.home .rs{inset:28px 28px 28px auto;width:334px}.home .rs-pil,.home .rs-onder{display:none}.home .og .logo rect{fill:#44209A}.rs-max{color:#1C1533}.home .rs-snel{transform:scale(1.25);transform-origin:100% 100%}
.android{--b:#E2D8FB;--k:#1C1533;--a:#5B2CC9}.android .tel{position:absolute;right:96px;top:44px;width:390px;border-radius:60px;transform:rotate(5deg)}.android .tel #rit{height:760px;border-radius:50px}.android .bot{position:absolute;left:612px;bottom:44px;width:190px;height:190px;border-radius:52px;background:#1C1533;z-index:4;transform:rotate(-6deg);display:grid;place-items:center}.android .bot svg{width:160px;height:160px}
.privacy{--b:#1C1533;--k:#fff;--a:#CDF24E}.privacy svg.spoorweg{position:absolute;inset:0;width:1200px;height:630px}
.support{--b:#FFE6D1;--k:#1C1533;--a:#9A3F00}.support .tel{position:absolute;width:300px}.support .t1{right:292px;top:120px;transform:rotate(-6deg)}.support .t2{right:58px;top:54px;transform:rotate(5deg)}"""
PIJL = "M256 78L386 316Q394 336 372 330L256 291L140 330Q118 336 126 316Z"
def spoor():  # grote pijl, met stippen die steeds verder oplossen
    import math
    s, n = "", 17
    for i in range(n):
        u = i / (n - 1); x, y = (1 - u) ** 2 * 985 + 2 * (1 - u) * u * 935 + u * u * 560, (1 - u) ** 2 * 330 + 2 * (1 - u) * u * 590 + u * u * 585
        s += f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{27 - 16 * u:.1f}" opacity="{(1 - u) ** 1.25:.2f}"/>'
    return f'<svg class="spoorweg" viewBox="0 0 1200 630"><path d="M985 -40V330Q960 585 560 585H-20" fill="none" stroke="#2A2047" stroke-width="128"/><g fill="#CDF24E">{s}</g><g transform="translate(985 190) rotate(3) scale(1.02) translate(-256 -215)"><path d="{PIJL}" fill="#fff" stroke="#fff" stroke-width="22" stroke-linejoin="round"/></g></svg>'
def stuk(html, a, b): i = html.index(a); return html[i:html.index(b, i) + len(b)]
class Stil(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *_): pass
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Stil, directory=str(W))); threading.Thread(target=srv.serve_forever, daemon=True).start()
for f in (W / "og").glob("*.jpg"): f.unlink()
with sync_playwright() as p:
    b = p.chromium.launch(channel="chrome", args=["--no-sandbox"]); g = b.new_page(viewport={"width": 1200, "height": 630})
    for n, talen in OG.items():
        for t, (kop, regel) in talen.items():
            m = "" if t == "nl" else "en/"; home = (W / m / "index.html").read_text(); droid = (W / m / "android/index.html").read_text()
            merk = re.search(r'<svg class="logo".*?</svg>', home, re.S)[0]; knop = '" id="ritknop"'
            rit = lambda h: stuk(h, '<div class="rit', "</button></div>"); js = '<script src="/assets/navi.js"></script>'
            beeld = {"home": lambda: rit(home) + js, "privacy": spoor,
                     "android": lambda: f'<div class="tel">{rit(droid)}</div><div class="bot"><svg viewBox="8 2 62 62">' + re.search(r'<g transform="translate\(10 7\) scale\(1.3\)".*?</g>', droid, re.S)[0].replace("translate(10 7) scale(1.3)", "translate(-1 -2) scale(1.3)") + "</svg></div>" + js,
                     "support": lambda: f'<div class="tel t1"><img src="/assets/app/{t}-navikeuze.webp"></div><div class="tel t2"><img src="/assets/app/{t}-naviklaar.webp"></div>'}[n]()
            (W / "og/_.html").write_text(f'<!doctype html><html lang="{t}"><meta charset="utf-8"><link rel="stylesheet" href="/assets/site.css"><style>{CSS}</style><body class="{n}"><div class="og"><div class="merk">{merk}Routevrij</div><h1>{kop}</h1><p>{regel}</p></div>{beeld}', encoding="utf-8")
            g.goto(f"http://127.0.0.1:{srv.server_port}/og/_.html?{n}-{t}"); g.evaluate("document.fonts.ready"); g.wait_for_timeout(500)
            if js in beeld: g.evaluate(f"document.getElementById('rit').toon({3300 if n == 'home' else 5200})"); g.wait_for_timeout(500)
            g.screenshot(path=str(W / f"og/{n}-{t}.jpg"), type="jpeg", quality=88)
    (W / "og/_.html").unlink(); b.close()
