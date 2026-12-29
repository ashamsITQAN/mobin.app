#!/usr/bin/env bash
# On the emulator: plays a recitation with the app's own player (mobile/tool/sound_check.dart), locks the screen, and says
# what Android shows of it: the media session and the notice, with their buttons. Used by .github/workflows/mobile-sound.yml.
apk="$1"; app="$2"
block() { sed 's/%/%25/g' | awk 'BEGIN{ORS="%0A"} {print}'; }
echo "::notice title=pictures in the app::$(unzip -l "$apk" | grep -oE 'res/.*' | wc -l) files; named: $("$(ls "$ANDROID_HOME"/build-tools/*/aapt2 | sort -V | tail -1)" dump resources "$apk" | grep -oE 'drawable/(audio_service_[a-z_]+|ic_recitation)' | sort -u | tr '\n' ' ')"
adb install -r "$apk"
adb logcat -c
adb shell monkey -p "$app" -c android.intent.category.LAUNCHER 1
sleep 25
adb shell input keyevent 26
sleep 8
echo "::notice title=player::$(adb logcat -d | grep -E 'SOUNDCHECK|IllegalArgument|ForegroundService' | head -20 | block)"
s=$(adb shell dumpsys media_session | grep -A25 "$app")
echo "::notice title=media session::$(echo "$s" | head -40 | block)"
n=$(adb shell dumpsys notification --noredact | grep -A60 "NotificationRecord.*$app")
echo "::notice title=notice::$(echo "$n" | grep -E 'NotificationRecord|channel=|category|actions|\[[0-9]\]|android.title|android.text|largeIcon|mediaSession|vis=' | head -30 | block)"
echo "$n" | grep -q 'android.mediaSession' && echo "$s" | grep -q 'state=PLAYING' || { echo "::error::Android shows no controls for the recitation"; exit 1; }
