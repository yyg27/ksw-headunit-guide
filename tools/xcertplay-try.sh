#!/usr/bin/env bash
# One wireless CarPlay try with xcertplay (open-source receiver) on the unit's own Apple chip ([CarPlay](../docs/carplay.md)).
# Engine running; laptop and unit on the same Wi-Fi. It logs on the unit (adb over Wi-Fi drops while Bluetooth works
# and when a hotspot comes up), asks you for the taps on the unit and the iPhone, then pulls and counts the logs.
# Usage: tools/xcertplay-try.sh <unit-ip> <xcertplay.apk> [/dev/i2c-N]
#        (bus default: the one ZLink's persist.zj.mfi.channel names, else 5)
# Everything it changes lasts until the next reboot (Bluetooth owner, ZLink stopped, the chip's file mode), except the
# installed app. Undo: adb shell pm uninstall <package>, then reboot.
set -u
D="${1:?give the IP}:5555"
APK="${2:?give the xcertplay APK}"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/adb-connect.sh"
[ -f "$APK" ] || { echo "No such file: $APK" >&2; exit 1; }
PKG=$(aapt2 dump badging "$APK" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
LOG=/sdcard/xcertplay_try.log
OUT="$ROOT/backups/xcertplay_try_$(date +%Y%m%d_%H%M%S)"; mkdir -p "$OUT"
say() { printf '\n\033[1;33m== %s\033[0m\n' "$*"; }
ask() { read -rp $'\n>>> '"$1"' (Enter) '; }
connect || exit 1
I2C=${3:-/dev/i2c-$(sh 'getprop persist.zj.mfi.channel' | tr -d '\r' | grep -E '^[0-9]+$' || echo 5)}

say "1) The Apple chip's node: $I2C"
sh "ls -l $I2C; getenforce" | tr -d '\r' | tee "$OUT/i2c.txt"

say "2) Android Bluetooth on, ZLink stopped (its daemon would try its own Bluetooth link to the iPhone), log on the unit"
"$ROOT/tools/android-bt.sh" "${D%:*}" || exit 1
sh 'am force-stop com.zjinnova.zlink 2>/dev/null; pkill -x z-link; true'
# own call and [l]: a pkill -f with the plain pattern would match this shell's command line and kill it
sh "pkill -f '[l]ogcat .*-f $LOG'; rm -f $LOG*"
sh "nohup logcat -v time -r 20480 -n 2 -f $LOG >/dev/null 2>&1 &"

say "3) Install $PKG, permissions, chip access"
T=180 a install -r "$APK" | tail -1
for p in RECORD_AUDIO ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION; do sh "pm grant $PKG android.permission.$p" 2>&1 | head -1; done
sh "chmod 666 $I2C; ls -l $I2C"   # the node is usually media:media 660: a normal app gets errno 13 without this
sh "monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1"

say "4) In the app's settings (gear, top right)"
echo "   MFi / certificate target: I2C, device $I2C."
echo "   Wi-Fi session: try Wi-Fi P2P (5 GHz) first. If it errors, turn on the unit's own hotspot on 5 GHz"
echo "   (Settings → Hotspot) and pick Manual hotspot with its name, password, 5 GHz and WPA2."
echo "   LocalOnlyHotspot may come up on 2.4 GHz, where it shares the band with Bluetooth: it stuttered on the test unit."
echo "   Then Save & Reconnect."
ask "Settings saved"

say "5) iPhone"
echo "   Pair with the unit's Android Bluetooth name if needed (confirm on both), then Bluetooth off, 5 s, on."
echo "   Keep Wi-Fi on; tap Use if it asks about CarPlay. Wait 2 minutes, note what the unit shows."
echo "   Once a hotspot is up the unit leaves your Wi-Fi: put it back on your network before going on."
ask "Done, and the unit is back on the same Wi-Fi as this laptop"
connect || exit 1

say "6) Result"
T=300 a pull "$LOG" "$OUT/logcat.log" >/dev/null
for f in $(sh "find /sdcard/Android/data/$PKG -name '*.log' 2>/dev/null" | tr -d '\r'); do
  T=60 a pull "$f" "$OUT/app_${f##*/}" >/dev/null && echo "   pulled $f"
done
cat "$OUT"/*.log 2>/dev/null > "$OUT/all.txt"
for k in 'coprocessor ready' 'errno' 'rfcomm' '0x5702' '0x5703' '0x4300' '0x4301' 'rendered first frame' \
         'audio playback started' 'permission denied' 'exception'; do
  printf '   %-22s %s\n' "$k" "$(grep -ci "$k" "$OUT/all.txt"; true)"
done
grep 'video stats' "$OUT/all.txt" | tail -3 | sed 's/^/   /'
echo "   Reading: 'coprocessor ready' = the chip answered, errno lines after it = chip timing; no rfcomm = Bluetooth;"
echo "   0x5702 without 0x5703 = Wi-Fi step; 0x4301 = session started; 'rendered first frame' = picture on screen;"
echo "   low inputFps in 'video stats' = frames don't arrive (Wi-Fi band or link)."
echo "   Read the app log in full before concluding. Files: $OUT"
