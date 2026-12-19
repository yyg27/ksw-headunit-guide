#!/usr/bin/env bash
# Installs a boot animation on the unit, or puts the original back.
# Usage: bootanim/install.sh <unit-ip> <bootanimation.zip>     # install
#        bootanim/install.sh <unit-ip> --restore               # original from the oldest tools/backup.sh run
#        bootanim/install.sh <unit-ip> --preview               # play what is installed now, no reboot
# Replaces every boot animation the unit has (KSW keeps one in /mnt/vendor/persist; /system/media is checked too).
# Writes into the existing file with cat, so owner, mode and SELinux label stay as they were.
set -eu
D="${1:?give the IP}:5555"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/adb-connect.sh"
ORIGINAL=$(ls "$ROOT"/backups/*/config/bootanimation.zip 2>/dev/null | head -1)   # tools/backup.sh's oldest copy
PATHS="/mnt/vendor/persist/bootanimation.zip /system/media/bootanimation.zip /oem/media/bootanimation.zip /product/media/bootanimation.zip"

preview() {  # bootanim stops by itself only at boot; ask it to exit after one run
  sh 'setprop service.bootanim.exit 0; start bootanim; sleep 10; setprop service.bootanim.exit 1; stop bootanim'
}

connect
if [ "${2:?give a zip, --restore or --preview}" = "--preview" ]; then preview; exit 0; fi
ZIP=$2; [ "$ZIP" = "--restore" ] && ZIP=${ORIGINAL:?no original in backups/*/config/: run tools/backup.sh before the first install}
[ -f "$ZIP" ] || { echo "No such file: $ZIP" >&2; exit 1; }

found=$(sh "for p in $PATHS; do [ -f \$p ] && echo \$p; done" | tr -d '\r')
[ -n "$found" ] || { echo "No boot animation found on the unit in: $PATHS" >&2; exit 1; }
echo "Boot animations on the unit:"; sh "ls -laZ $found"
case "$found" in *"/system/"*|*"/product/"*) T=90 a remount >/dev/null ;; esac

size=$(stat -c %s "$ZIP")
for p in $found; do   # persist is small and holds KSW's own config: never fill it (keep 1 MB free)
  room=$(sh "echo \$(( \$(df -k ${p%/*} | tail -1 | awk '{print \$(NF-2)}') * 1024 + \$(stat -c %s $p) ))" | tr -d '\r')
  [ "$size" -lt $((room - 1048576)) ] || { echo "No room for $ZIP ($size bytes) in $p ($room bytes with the old file)" >&2; exit 1; }
done

T=300 a push "$ZIP" /data/local/tmp/bootanimation.zip >/dev/null
want=$(sha256sum "$ZIP" | cut -d' ' -f1)
for p in $found; do
  backup="/sdcard/ksw_bootanim_backup$(echo "$p" | tr / _)"
  sh "[ -f $backup ] || cp $p $backup"                  # first install only: keep the unit's own file
  sh "cat /data/local/tmp/bootanimation.zip > $p && sync"
  got=$(sh "sha256sum $p" | cut -d' ' -f1)
  [ "$got" = "$want" ] && echo "  OK   $p" || { echo "  FAIL $p (checksum differs)" >&2; exit 1; }
done
sh 'rm -f /data/local/tmp/bootanimation.zip'
echo "Playing it once on the unit's screen (10 s)..."
preview
echo "Done. It shows on the next boot. Undo: bootanim/install.sh ${D%:*} --restore"
