#!/usr/bin/env bash
# Runs the public KSW guide's read-only check commands on the unit, as the pages write them, and saves the output,
# so you can see what each page's checks print on your unit. Changes nothing.
# Usage: tools/guide-check.sh <unit-ip>
set -u
D="${1:?give the unit IP}:5555"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/adb-connect.sh"
OUT="$ROOT/backups/guide_check_$(date +%Y%m%d_%H%M%S).txt"
connect || exit 1

run() {  # page | command (run on the unit)
  printf '\n### %s\n$ %s\n' "$1" "$2"
  T=60 sh "$2" 2>&1 | tr -d '\r'
  echo "[exit ${PIPESTATUS[0]}]"
}
{
run access 'getprop ro.build.type; getprop ro.boot.verifiedbootstate; getprop ro.boot.veritymode; getprop ro.control_privapp_permissions; getprop ro.build.display.id'
run access 'ls -l /dev/block/by-name/ | head -5'
run access 'grep seclabel /system/etc/init/*.rc'
run access 'settings list system | grep -iE "dvr|bt_|ui|voice"'
run dash-cam 'for d in /sys/bus/usb/devices/*; do [ -f $d/idVendor ] || continue
  echo "$(cat $d/idVendor):$(cat $d/idProduct)  $(cat $d/product 2>/dev/null)  class: $(cat $d/*:*/bInterfaceClass 2>/dev/null | tr "\n" " ")"; done'
run dash-cam 'dumpsys mount | grep -A3 DiskInfo'
run dash-cam 'for v in /storage/*; do echo "== $v"; ls -la $v; done'
run dash-cam 'settings get system DVR_Type'
run bluetooth 'ps -A | grep gocsdk'
run bluetooth 'dumpsys bluetooth_manager | grep -m1 "state:"'
run bluetooth 'getprop | grep -iE "gocsdk|bt"'
run bluetooth 'settings list system | grep -iE "bt_type|bluetooth"'
run translations 'getprop persist.sys.locale'
run translations 'pm path com.wits.ksw'
run translations 'cmd overlay list com.wits.ksw'
run home-cards 'wm density'
run dark-mode 'logcat -d -v time -s IPowerManagerAppService:I | grep -o "\\\\\"ill\\\\\":[01]" | sort | uniq -c'
run boot-animation 'for p in /mnt/vendor/persist/bootanimation.zip /system/media/bootanimation.zip /oem/media/bootanimation.zip /product/media/bootanimation.zip; do [ -f $p ] && ls -laZ $p; done'
run boot-animation 'df /mnt/vendor/persist; wm size'
run carplay 'pm list packages -f | grep -i zlink'
run carplay 'dumpsys package com.zjinnova.zlink | grep -E "versionName|privateFlags|TETHER|OVERRIDE_WIFI"'
run carplay 'ls /system/bin | grep -i link; ps -A | grep -iE "gocsdk|zlink"; ls -d /dev/i2c-*'
run carplay 'getprop persist.zj.mfi.channel; ls -l /dev/i2c-*'
run steering-keys 'settings get system Voice_key; settings get system NaviApp'
run steering-keys 'logcat -d -v time | grep -E "cmdType:A1|TxzMessage" | tail -20'
} > "$OUT"

# Laptop-side commands from translations.md / home-cards.md, on the launcher the unit runs now
apk="$ROOT/backups/guide_check_launcher.apk"
rm -f "$apk"   # a pull cut off by the timeout leaves a broken zip behind
T=300 a pull "$(sh 'pm path com.wits.ksw' | tr -d '\r' | sed 's/package://')" "$apk" >/dev/null &&
{ printf '\n### translations (laptop)\n'; aapt2 dump resources "$apk" | grep -oE 'config [a-z]{2}(-r[A-Z]{2})?' | sort -u | head
  printf '\n### home-cards (laptop)\n'; unzip -l "$apk" | grep -E 'drawable-.*dpi.*/id6_' | head -5; } >> "$OUT"

echo "Saved: $OUT"
echo "Commands that failed or printed nothing:"
awk '/^### /{p=$0} /^\$ /{c=$0; n=0; next} /^\[exit /{if ($2 != "0]" || n == 0) print "  " p "  " c; next} {n++}' "$OUT"
