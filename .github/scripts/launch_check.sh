#!/usr/bin/env bash
# Installs the app on the emulator, opens it, waits, and says whether it is still running; what Android logged about
# a crash goes to the run's annotations (::error::), each line by itself. Used by .github/workflows/mobile-launch.yml.
apk="$1"; app="$2"
adb install -r "$apk"
adb logcat -c
adb shell monkey -p "$app" -c android.intent.category.LAUNCHER 1
sleep 25
if adb shell pidof "$app" >/dev/null; then echo "::notice::the app is still running after 25 seconds"; else echo "::error::the app is not running after 25 seconds"; fi
adb logcat -d > logcat.txt
# (a run keeps only ten error annotations of a step: each is one block, its lines joined)
block() { sed 's/%/%25/g' | awk 'BEGIN{ORS="%0A"} {print}'; }
echo "::error title=crash::$(grep -A60 'FATAL EXCEPTION' logcat.txt | head -70 | block)"
echo "::error title=causes::$(grep -E 'Caused by|UnsatisfiedLinkError|NoSuchMethodError|NoClassDefFoundError|ClassNotFoundException|IllegalStateException' logcat.txt | head -30 | block)"
echo "::error title=native::$(grep -E 'Fatal signal|F DEBUG|Abort message|libc   :' logcat.txt | head -40 | block)"
echo "::error title=app::$(grep -iE 'mobin|flutter' logcat.txt | grep -v 'I ActivityManager: Start proc' | head -40 | block)"
grep -c . logcat.txt
# The app's own sound and video files, made and read back on this Android (MediaSelfTest.kt)
adb shell am force-stop "$app"
adb logcat -c
adb shell am start -n "$app/app.mobin.mobin.MainActivity" --es selftest mp4
for i in $(seq 1 30); do sleep 3; adb logcat -d | grep -q MP4SELFTEST && break; done
r=$(adb logcat -d | grep MP4SELFTEST | tail -1)
case "$r" in *"MP4SELFTEST ok"*) echo "::notice title=mp4::$r";; *) echo "::error title=mp4::${r:-no answer from the self test}$(adb logcat -d | grep -E 'MobinMedia|MediaCodec|CCodec|AndroidRuntime' | tail -30 | block)";; esac
# The phone's three buttons over the app: what is drawn at the foot of the screen, read from the screen itself. Each line is
# a height above the foot and the colour there at the left edge, away from the buttons; one colour in the buttons' room and
# just above it means that Android laid no band of its own there (lib/app.dart).
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton
sleep 5
adb shell am force-stop "$app"
adb shell am start -n "$app/app.mobin.mobin.MainActivity"
sleep 25
adb shell input keyevent KEYCODE_BACK # (the welcome of a first visit)
sleep 5
# (where there was no welcome to close, back has left the app: it is brought to the front again)
adb shell dumpsys window | grep mCurrentFocus | grep -q "$app" || { adb shell am start -n "$app/app.mobin.mobin.MainActivity"; sleep 15; }
adb exec-out screencap > screen.raw
echo "::notice title=buttons::$(adb shell dumpsys window | grep -iE 'type=navigationBars|mCurrentFocus' | head -4 | block)$(python3 - <<'P' | block
import struct
d = open('screen.raw', 'rb').read()
w, h = struct.unpack('<II', d[:8])
head = len(d) - w * h * 4
at = lambda x, y: '#%02x%02x%02x' % tuple(d[head + (y * w + x) * 4:][:3])
print(w, 'x', h)
last = None
for y in range(h - 1, h - 420, -1):
    c = at(6, y)
    if last is None or max(abs(int(c[i:i+2], 16) - int(last[i:i+2], 16)) for i in (1, 3, 5)) > 6: print(h - 1 - y, c); last = c
print('darkest in the last 100 rows:', min((sum(d[head + (y * w + x) * 4:][:3]), at(x, y)) for y in range(h - 100, h) for x in range(0, w, 2)))
P
)"
# The clock over the app, with the phone's look and the app's look alike and opposed: in each of the four, the ground of the
# clock's strip and the darkest and lightest dot in it (the clock and the signs must stand out from the ground).
n=0
clock() {
  sleep 4; adb exec-out screencap > screen.raw; n=$((n + 1)); adb exec-out screencap -p > "screen-$n.png"
  python3 - "$1" <<'P'
import struct, sys
d = open('screen.raw', 'rb').read()
w, h = struct.unpack('<II', d[:8])
head = len(d) - w * h * 4
lum = lambda x, y: sum(d[head + (y * w + x) * 4:][:3]) // 3
strip = [lum(x, y) for y in range(8, 110) for x in range(w)]
print(sys.argv[1], '| ground', lum(3, 4), '| darkest', min(strip), '| lightest', max(strip), '| page', lum(3, h // 2))
P
}
theme() { # the bar's own button of day and night, found by its name on the screen
  adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb exec-out cat /sdcard/u.xml > u.xml
  python3 - <<'P' > tap.txt
import re
t = open('u.xml', encoding='utf-8', errors='replace').read()
for n in re.findall(r'<node[^>]*>', t):
    if re.search(r'الوضع (الليلي|النهاري)', n):
        a, b, c, e = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n).groups())
        print((a + c) // 2, (b + e) // 2)
        break
P
  if [ -s tap.txt ]; then adb shell input tap $(cat tap.txt); else echo "no button found: $(grep -o 'content-desc="[^"]\+"' u.xml | head -12 | tr '\n' ' ')"; fi
}
{
  adb shell cmd uimode night no; clock "phone light, app follows"
  theme; clock "phone light, app dark"
  adb shell cmd uimode night yes; clock "phone dark, app dark"
  theme; clock "phone dark, app light"
  adb shell input swipe 500 1500 500 700 150; clock "phone dark, app light, full screen"
} > clock.txt 2>&1
echo "::notice title=clock::$(block < clock.txt)"
# «إخفاء شريط الحالة»: chosen in the app's own store (the emulator lets root write it), in full screen Android's own status bar
# must be gone and the page in its place, the hour in its head; the bar back on leaving. Then with a camera's hole in the
# corner (Android has none to emulate in the middle): the page under it. Then the app's bar at the foot of the screen.
{
  adb root; sleep 3; adb wait-for-device
  f=/data/data/$app/shared_prefs/FlutterSharedPreferences.xml
  put() { # the app opened anew with a setting of its own
    adb shell am force-stop "$app"; sleep 2
    adb shell "grep -v 'iqra-$1' $f | sed 's#</map>#<string name=\"flutter.iqra-$1\">$2</string></map>#' > /data/local/tmp/p.xml && cat /data/local/tmp/p.xml > $f"
    echo "$1: $(adb shell "grep -c 'iqra-$1' $f")"
    adb shell am start -n "$app/app.mobin.mobin.MainActivity"; sleep 15
  }
  state() { echo "$1: $(adb shell dumpsys window | grep -oiE 'type=statusBars[^}]*visible=(true|false)' | grep -oE 'visible=.*' | sort -u | tr '\n' ' ')"; }
  first=$n
  put statbar hide
  clock "with the bar"; state "with the bar"
  adb shell input swipe 500 1500 500 700 150; clock "full screen, status bar put away"; state "full screen"
  adb shell input swipe 500 700 500 1500 150; clock "left full screen"; state "left"
  adb shell cmd overlay enable com.android.internal.display.cutout.emulation.hole; sleep 5
  adb shell input swipe 500 1500 500 700 150; clock "a hole in the corner, full screen"; state "corner hole"
  adb shell cmd overlay disable com.android.internal.display.cutout.emulation.hole; sleep 3
  put bar-at foot; clock "the bar at the foot"
  adb shell input swipe 500 700 500 1500 150; clock "the bar at the foot, full screen"; state "foot, full screen"
  adb logcat -d | grep -iE 'E flutter' | tail -5
} > status.txt 2>&1
echo "::notice title=status::$(block < status.txt)"
# (the pictures of these steps, small, in the run's own notes: a session that cannot reach the run's files can read them)
pip install -q pillow >/dev/null 2>&1 || pip install -q --break-system-packages pillow >/dev/null 2>&1
echo "::notice title=screens::$(python3 - $((first + 1)) "$n" <<'P'
import base64, io, sys
from PIL import Image
ims = [Image.open(f'screen-{i}.png').convert('RGB').resize((210, 467), Image.LANCZOS) for i in range(int(sys.argv[1]), int(sys.argv[2]) + 1)]
s = Image.new('RGB', (215 * len(ims), 467), (200, 0, 0))
for i, m in enumerate(ims): s.paste(m, (215 * i, 0))
for q in (60, 45, 30, 20):
    b = io.BytesIO(); s.save(b, 'JPEG', quality=q, optimize=True)
    if len(b.getvalue()) < 44000: break
print(base64.b64encode(b.getvalue()).decode())
P
)"
exit 0
