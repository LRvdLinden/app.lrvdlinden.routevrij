# © 2026 PixelForges. Alle rechten voorbehouden / All rights reserved. https://pixelforges.nl · hallo@pixelforges.nl
"""Deelafbeeldingen (1200x630) per taal in website/og/.  python3 tools/og.py  (vraagt Playwright met Chrome)"""
import pathlib, sys
from playwright.sync_api import sync_playwright
sys.path.insert(0, str(pathlib.Path(__file__).parent)); from teksten import T
W = pathlib.Path(__file__).resolve().parent.parent / "website"; svg = (W / "favicon.svg").read_text()
with sync_playwright() as p:
    b = p.chromium.launch(channel="chrome", args=["--no-sandbox"]); g = b.new_page(viewport={"width": 1200, "height": 630})
    for t, x in T.items():
        (W / "og/_.html").write_text(f'''<meta charset=utf-8><style>@font-face{{font-family:B;src:url(../assets/fonts/bricolage.woff2);font-weight:200 800}}body{{margin:0;width:1200px;height:630px;background:#5B2CC9;color:#fff;font:700 108px/.98 B;letter-spacing:-.04em;display:grid;grid-template-columns:1fr 330px;align-items:center;gap:40px;padding:0 80px;box-sizing:border-box}}em{{font-style:normal;color:#CDF24E}}small{{display:block;font-size:38px;letter-spacing:-.01em;margin-top:38px}}svg{{width:380px}}rect{{fill:none}}</style><div>{x["h1"]}<small>Routevrij</small></div>{svg}''')
        g.goto(f"file://{W}/og/_.html"); g.wait_for_timeout(300); g.screenshot(path=str(W / f"og/{t}.jpg"), type="jpeg", quality=88)
    (W / "og/_.html").unlink(); b.close()
