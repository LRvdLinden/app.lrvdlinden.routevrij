"""Maakt de banners en de omslag van de reel. banners.py <map>"""
import pathlib,sys
from playwright.sync_api import sync_playwright
D=pathlib.Path(__file__).resolve().parent; U=pathlib.Path(sys.argv[1]); M={'v':(1080,1080,'instagram-facebook-post-1080x1080'),'p':(1080,1350,'instagram-facebook-post-1080x1350'),'st':(1080,1920,'story-1080x1920'),'om':(1080,1920,'reel-cover-1080x1920')}
with sync_playwright() as p:
    b=p.chromium.launch(args=['--allow-file-access-from-files'])
    for app,fs in (('laadvrij',('v','p','st')),('routevrij',('v','p','st','om'))):
        (U/app).mkdir(parents=True,exist_ok=True)
        for f in fs:
            w,h,n=M[f]; g=b.new_page(viewport={'width':w,'height':h}); g.on('pageerror',lambda e:print('FOUT',e)); g.goto((D/'banner.html').as_uri()+f'?app={app}&f={f}'); g.evaluate('document.fonts.ready'); g.wait_for_timeout(350); g.screenshot(path=str(U/app/f'{n}.png')); g.close()
