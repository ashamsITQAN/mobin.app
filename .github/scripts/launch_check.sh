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
grep -n -A40 "FATAL EXCEPTION\|AndroidRuntime\|Fatal signal\|DEBUG   :\|UnsatisfiedLinkError\|libc++\|E flutter" logcat.txt | head -120 | while IFS= read -r line; do echo "::error::${line//%/%25}"; done
grep -c . logcat.txt
exit 0
