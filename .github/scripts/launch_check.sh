#!/usr/bin/env bash
apk="$1"; app="$2"
adb() { timeout 60 "$ANDROID_HOME/platform-tools/adb" "$@"; }
pip install -q pillow >/dev/null 2>&1 || pip install -q --break-system-packages pillow >/dev/null 2>&1
shot() { adb exec-out screencap -p > "screen-$1.png"; python3 - "screen-$1.png" <<'P'
import base64,io,sys
from PIL import Image
try:
    b=io.BytesIO();Image.open(sys.argv[1]).convert('RGB').resize((540,1200),Image.LANCZOS).save(b,'JPEG',quality=60)
    s=base64.b64encode(b.getvalue()).decode()
    for i in range(0,len(s),3000): print('SHOT',sys.argv[1],s[i:i+3000])
except Exception as e: print('no shot',sys.argv[1],e)
P
}
adb install -r "$apk"; adb root; sleep 3; adb wait-for-device
f=/data/data/$app/shared_prefs/FlutterSharedPreferences.xml
open() { adb shell am start -n "$app/app.mobin.mobin.MainActivity"; sleep 20; }
put() { adb shell am force-stop "$app"; sleep 1
  adb shell "grep -v 'iqra-$1\"' $f | sed 's#</map>#<string name=\"flutter.iqra-$1\">$2</string></map>#' > /data/local/tmp/p.xml && cat /data/local/tmp/p.xml > $f"; }
log() { adb get-state >/dev/null 2>&1 || { echo "emulator gone at $1"; exit 0; }; echo "== $1 pid $(adb shell pidof $app)"; adb logcat -d | grep -E 'flutter|Fatal|FATAL|DEBUG' | tail -25; adb logcat -c; }
open; adb shell input keyevent KEYCODE_BACK; sleep 3; adb logcat -c
put page 50; put ornament m1441; open; shot 1; log "theme, no border"
put ornframe-m1441 1; open; shot 2; log "1441 border"
n=3; for t in m1443 m1405g m1414; do put ornament $t; put ornframe-$t 1; put book 1; open; shot $n; log "$t border, book"; n=$((n+1)); done
exit 0
