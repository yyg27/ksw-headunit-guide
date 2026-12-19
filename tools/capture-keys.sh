#!/usr/bin/env bash
# Records what the steering wheel buttons and the iDrive knob send, for remapping them later.
# KSW gets them from the car (CAN via the MCU) and may inject them as Android key events or handle them itself,
# so this records both the raw input devices (getevent) and KSW's own key log lines.
# Usage: tools/capture-keys.sh <unit-ip> [seconds]   (default 90; press each button once, slowly, in a known order)
set -u
D="${1:?give the IP}:5555"; SECS=${2:-90}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/adb-connect.sh"
OUT="$ROOT/backups/keys_$(date +%Y%m%d_%H%M%S)"; mkdir -p "$OUT"
connect || exit 1
sh 'getevent -pl' > "$OUT/devices.txt"
START=$(sh "date '+%m-%d %H:%M:%S.000'" | tr -d '\r')   # read from here on, without clearing the unit's log
echo "Recording $SECS s. Press each button now, one at a time, a second apart."
T=$((SECS + 10)) a shell "timeout $SECS getevent -lt" > "$OUT/getevent.txt"
sh "logcat -d -v time -T '$START'" | grep -E 'cmdType:A1|handleKeyEvent|TxzMessage|KEYCODE_|keyCode=' > "$OUT/logcat_keys.txt"   # A1 = the MCU's key lines
echo "raw key events:  $(grep -c 'EV_KEY' "$OUT/getevent.txt")"
grep 'EV_KEY' "$OUT/getevent.txt" | awk '{print $(NF-1), $NF}' | sort | uniq -c | sort -rn | head -20
echo "KSW key log lines: $(wc -l < "$OUT/logcat_keys.txt")"
echo "MCU keys pressed (cmdType:A1 data:17-<key>-01):"
grep -oE 'cmdType:A1 - data:17-[0-9A-F]{2}-01' "$OUT/logcat_keys.txt" | cut -d- -f3 | sort | uniq -c
grep -oE 'keyCode=[A-Z_0-9]+|KEYCODE_[A-Z_0-9]+|action: txz\.[a-z.]+' "$OUT/logcat_keys.txt" | sort | uniq -c | sort -rn | head -20
echo "Everything: $OUT"
