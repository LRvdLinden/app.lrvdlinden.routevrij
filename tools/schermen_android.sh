#!/usr/bin/env bash
# Hoort bij .github/workflows/schermen-android.yml
P=app.lrvdlinden.routevrij; mkdir -p uit
tik() { python3 - "$1" <<'P'
import re,subprocess,sys
s=subprocess.run("adb shell uiautomator dump /sdcard/u.xml >/dev/null; adb shell cat /sdcard/u.xml",shell=True,capture_output=True,text=True).stdout
m=next((x for x in re.findall(r"<node[^>]*>",s) if f'content-desc="{sys.argv[1]}"' in x or f'text="{sys.argv[1]}"' in x),None)
if not m: print("niet gevonden:",sys.argv[1]); sys.exit()
a=list(map(int,re.findall(r"\d+",re.search(r'bounds="([^"]+)"',m)[1]))); subprocess.run(["adb","shell","input","tap",str((a[0]+a[2])//2),str((a[1]+a[3])//2)])
P
}
foto() { adb exec-out screencap -p > "uit/$1.png"; }
if [ "$UITGAVE" = true ]; then
  # de verkleinde uitgave zoals een gebruiker hem krijgt (de emulator staat op Engels)
  adb install -r -g android/proef.apk; adb logcat -c; adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 > /dev/null; sleep 12; foto u1-welkom
  tik Skip; sleep 50; foto u2-begin; tik "Satellite view"; sleep 3; foto u3-vraag; tik "Turn on"; sleep 30; foto u4-foto; tik "3D map"; sleep 8; foto u5-3d; tik "Settings"; sleep 3; foto u6-instellingen
  adb shell pidof $P > /dev/null && echo "uitgave: draait" > uit/verslag.txt || echo "uitgave: gestopt" > uit/verslag.txt; adb logcat -d | grep -E "FATAL|AndroidRuntime|Mbgl.* E " | tail -60 > uit/log.txt; exit 0
fi
adb install -r -g android/app/build/outputs/apk/debug/app-debug.apk
adb logcat -c
neem() { adb shell am force-stop $P; adb shell am start -n $P/.DemoRitActivity --es scherm navi --es taal nl "${@:2}" > /dev/null; sleep "${WACHT:-22}"; adb exec-out screencap -p > "uit/$1.png"; adb shell pidof $P > /dev/null || echo "$1: app gestopt" | tee -a uit/verslag.txt; }
WACHT=40 neem navi
if [ "$SCHERMEN" = kaarten ]; then
  for k in normaal 3d satelliet; do neem begin-$k --es begin 52.2136,5.9636 --es kaart $k; neem rit-$k --es scherm rijstrook --es kaart $k; neem auto-$k --es scherm rijstrook --ez auto true --es kaart $k; done
  neem rit-de --es scherm rijstrook --es kaart satelliet --es taal de; neem melden --ez melden true; adb shell input swipe 900 1500 150 1500 250; sleep 2; adb exec-out screencap -p > uit/melden2.png
  adb logcat -d | grep -E "AndroidRuntime|Mbgl.* [EW] |FATAL" | tail -40 > uit/log.txt; exit 0; fi
neem begin --es begin 52.2136,5.9636; neem begin-3d --es begin 52.2136,5.9636 --es kaart 3d; neem begin-3d-donker --es begin 52.2136,5.9636 --es kaart 3d --ez donker true
neem begin-foto --es begin 52.2136,5.9636 --es kaart satelliet; neem begin-foto-3d --es begin 52.2136,5.9636 --es kaart satelliet --ez donker true
neem foto-gent --es begin 51.054,3.725 --es kaart satelliet; neem foto-keulen --es begin 50.94,6.96 --es kaart satelliet --es taal de; neem foto-grens --es begin 51.83,6.10 --es kaart satelliet
# de knoppen zelf: satelliet, 3D en weer terug
adb shell am force-stop $P; adb shell am start -n $P/.DemoRitActivity --es begin 52.2136,5.9636 --es taal nl > /dev/null; sleep 20
B=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1 | cut -dx -f1); adb shell uiautomator dump /sdcard/u.xml > /dev/null; adb shell cat /sdcard/u.xml > uit/u.xml
tik Satellietbeeld; sleep 3; foto tik-1-vraag; tik "Zet aan"; sleep 15; foto tik-2-foto; tik "Kaart in 3D"; sleep 8; foto tik-3-3d; tik "Kaart in 3D"; sleep 4; tik Satellietbeeld; sleep 10; foto tik-4-terug; tik "Navigeren of meerijden"; sleep 4; foto tik-5-navigeren
adb logcat -d | grep -E "AndroidRuntime|FATAL|Mbgl" | tail -60 > uit/log.txt
exit 0
