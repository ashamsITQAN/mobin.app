#!/usr/bin/env bash
apk="$1"; app="$2"
unzip -l "$apk" | grep -E "ornaments/|juz-names/(01|30)" > list.txt
adb install -r "$apk"; adb root; sleep 3; adb wait-for-device
f=/data/data/$app/shared_prefs/FlutterSharedPreferences.xml
adb shell am start -n "$app/app.mobin.mobin.MainActivity"; sleep 25
put() {
  adb shell am force-stop "$app"; sleep 2
  adb shell "grep -v 'iqra-$1\"' $f | sed 's#</map>#<string name=\"flutter.iqra-$1\">$2</string></map>#' > /data/local/tmp/p.xml && cat /data/local/tmp/p.xml > $f"
}
adb shell input keyevent KEYCODE_BACK; sleep 3
adb logcat -c
put page 50; put ornament m1441; put ornframe-m1441 1
adb shell am start -n "$app/app.mobin.mobin.MainActivity"; sleep 18; adb exec-out screencap -p > screen-1.png
put ornframe-m1441 0; put ornament m1443
adb shell am start -n "$app/app.mobin.mobin.MainActivity"; sleep 15; adb exec-out screencap -p > screen-2.png
tap() { adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb exec-out cat /sdcard/u.xml > u.xml
python3 - "$1" <<'P' > tap.txt
import re,sys
t=open('u.xml',encoding='utf-8',errors='replace').read()
for n in re.findall(r'<node[^>]*>',t):
    if re.search(sys.argv[1],n):
        a,b,c,e=map(int,re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n).groups());print((a+c)//2,(b+e)//2);break
P
echo "tap $1: $(cat tap.txt)"; [ -s tap.txt ] && adb shell input tap $(cat tap.txt); sleep 4; }
{ tap 'الإعدادات'; tap 'عرض المصحف'; adb exec-out screencap -p > screen-3.png; tap 'مصحف ١٤٤١'; sleep 3; adb exec-out screencap -p > screen-4.png; } > taps.txt 2>&1
adb logcat -d > logcat.txt
block() { sed 's/%/%25/g' | awk 'BEGIN{ORS="%0A"} {print}'; }
echo "::notice title=list::$(block < list.txt)"
echo "::notice title=taps::$(block < taps.txt)"
echo "::notice title=app::$(grep -E 'flutter' logcat.txt | head -40 | block)"
pip install -q pillow >/dev/null 2>&1 || pip install -q --break-system-packages pillow >/dev/null 2>&1
python3 - <<'P'
import base64,io,glob
from PIL import Image
for f in sorted(glob.glob('screen-*.png')):
    b=io.BytesIO();Image.open(f).convert('RGB').resize((540,1200),Image.LANCZOS).save(b,'JPEG',quality=60)
    s=base64.b64encode(b.getvalue()).decode()
    for i in range(0,len(s),3000): print('SHOT',f,s[i:i+3000])
P
exit 0
