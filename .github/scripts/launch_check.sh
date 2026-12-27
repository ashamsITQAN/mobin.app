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
exit 0
