"""Neemt de navigatie van routevrij.lrvdlinden.app beeld voor beeld op (30 fps) naar nav/."""
import http.server,threading,re,pathlib
from playwright.sync_api import sync_playwright as P
W='/home/claude/app.lrvdlinden.routevrij/website'; D=pathlib.Path(__file__).parent; (D/'nav').mkdir(exist_ok=True)
t=open(W+'/index.html').read(); i=t.index('<div class="rit r" id="rit"'); j=t.index('<ul class="ritpunten">',i)
pagina='<!doctype html><html lang="nl"><meta charset="utf-8"><link rel="stylesheet" href="/assets/site.css"><style>body{margin:0;background:#EDEAF3}#rit{position:fixed!important;inset:0!important;width:520px!important;height:530px!important;margin:0!important;border-radius:0!important;opacity:1!important;transform:none!important}#ritknop,.ritknop{display:none!important}.rs-boven{width:100%!important}</style>'+t[i:j]+'<script src="/assets/navi.js"></script>'
(D/'navi.html').write_text(pagina)
class H(http.server.SimpleHTTPRequestHandler):
  def translate_path(s,p): return str(D/'navi.html') if p.startswith('/navi.html') else W+p.split('?')[0]
  def log_message(s,*a): pass
threading.Thread(target=http.server.ThreadingHTTPServer(('127.0.0.1',8178),H).serve_forever,daemon=True).start()
import sys
with P() as p:
  b=p.chromium.launch(); g=b.new_page(viewport={'width':520,'height':530},device_scale_factor=1.862); g.on('pageerror',lambda e:print('FOUT',e)); g.goto('http://127.0.0.1:8178/navi.html'); g.evaluate("document.fonts.ready"); g.wait_for_timeout(500)
  zet="t=>{const r=document.getElementById('rit');r.toon(t);r.getAnimations({subtree:true}).forEach(a=>a.finish())}"
  if len(sys.argv)>1:
    for s in range(0,32,2): g.evaluate(zet,s*1000); g.wait_for_timeout(120); g.screenshot(path=f'/tmp/s/p{s:02d}.png')
    raise SystemExit
  for naam,delen in (('a',[(0.0,4.25,5.4)]),('b',[(11.2,14.1,3.2),(14.1,15.9,1.2)]),('c',[(25.6,29.2,3.1)])):
    g.evaluate(zet,delen[0][0]*1000); g.wait_for_timeout(200); k=0
    if naam=='c': g.add_style_tag(content='#rit canvas{transform:translateY(62px)}')
    for v,t,d in delen:
      for i in range(round(d*30)):
        g.evaluate("""([t,s])=>{const r=document.getElementById('rit');r.toon(t);r.getAnimations({subtree:true}).forEach(a=>{a.pause();const e=a.effect.getComputedTiming().endTime,c=(+a.currentTime||0)+s;c>=e?a.finish():a.currentTime=c})}""",[(v+(t-v)*i/(d*30))*1000,1000/30])
        g.screenshot(path=str(D/f'nav/{naam}{k:03d}.jpg'),type='jpeg',quality=93); k+=1
    print(naam,k)
