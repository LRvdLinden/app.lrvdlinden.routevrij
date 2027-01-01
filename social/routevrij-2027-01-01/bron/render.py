#!/usr/bin/env python3
"""Rendert reel.html. Proef: render.py frames 0 1.5 … | film: render.py film <map>"""
import pathlib,shutil,subprocess,sys
from concurrent.futures import ProcessPoolExecutor
from playwright.sync_api import sync_playwright
D=pathlib.Path(__file__).resolve().parent; FPS=30; N=35*FPS
def neem(lijst):
    with sync_playwright() as p:
        b=p.chromium.launch(args=['--allow-file-access-from-files']); g=b.new_page(viewport={'width':1080,'height':1920}); g.on('pageerror',lambda e:print('FOUT',e))
        g.goto((D/'reel.html').as_uri()+'?stil'); g.evaluate('klaar')
        for t,doel in lijst: g.evaluate(f'render({t})'); g.screenshot(path=str(doel))
        b.close()
def main():
    if sys.argv[1]=='frames':
        m=D/'proef'; shutil.rmtree(m,ignore_errors=True); m.mkdir(); neem([(float(t),m/f'{float(t):05.2f}.png') for t in sys.argv[2:]]); return
    uit=pathlib.Path(sys.argv[2]); uit.mkdir(parents=True,exist_ok=True); W=D/'beelden'; shutil.rmtree(W,ignore_errors=True); W.mkdir()
    with ProcessPoolExecutor(4) as e: list(e.map(neem,[[(i/FPS,W/f'{i:04d}.png') for i in range(k,min(k+90,N))] for k in range(0,N,90)]))
    subprocess.run(['ffmpeg','-y','-v','error','-framerate',str(FPS),'-i',str(W/'%04d.png'),'-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-shortest','-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p','-c:v','libx264','-preset','slow','-crf','17','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:a','aac','-b:a','128k','-movflags','+faststart',str(uit/'instagram-reel-1080x1920.mp4')],check=True)
if __name__=='__main__': main()
