#!/usr/bin/env bash
# Read-only full backup of the KSW unit. Changes nothing on the device (apart from adb root).
# Usage: tools/backup.sh <unit-ip>            # full
#        tools/backup.sh <unit-ip> --quick    # no partition images (they rarely change; ~2 min instead of ~10)
# Exits non-zero if the unit can't be reached as root or a partition image doesn't match the device.
set -u
IP=${1:?give the IP: tools/backup.sh <unit-ip>}
QUICK=0; [ "${2:-}" = --quick ] && QUICK=1
D="$IP:5555"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/backups/$(date +%Y%m%d_%H%M%S)"
. "$ROOT/tools/adb-connect.sh"

connect || exit 1
mkdir -p "$OUT"/{info,config,apk,partitions,prefs}

echo "[1] info"
sh getprop > "$OUT/info/getprop.txt"
for ns in system secure global; do sh settings list $ns > "$OUT/info/settings_$ns.txt"; done
sh pm list packages -f -U > "$OUT/info/packages_all.txt"
sh pm list packages -d > "$OUT/info/packages_disabled.txt"
sh pm list packages -3 > "$OUT/info/packages_third_party.txt"
sh cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN > "$OUT/info/launcher.txt"
sh df -h > "$OUT/info/df.txt"
sh ls -la /dev/block/bootdevice/by-name > "$OUT/info/partition_table.txt"
sh service list > "$OUT/info/service_list.txt"
sh ps -A > "$OUT/info/ps.txt"
for s in activity package window display media.audio_flinger audio input usb wifi location; do
  sh dumpsys $s > "$OUT/info/dumpsys_$s.txt" 2>&1
done
T=300 sh dumpsys > "$OUT/info/dumpsys_all.txt" 2>&1
T=300 sh logcat -d -b all > "$OUT/info/logcat_snapshot.txt"

echo "[2] config"
a pull /mnt/vendor/persist/OEM "$OUT/config/" >/dev/null
a pull /system/wits "$OUT/config/" >/dev/null
for f in /system/bin/init_wits.sh /system/bin/init_wits_factory.sh /system/bin/wits_backlog.sh \
         /system/build.prop /vendor/build.prop /mnt/vendor/persist/bootanimation.zip \
         /sdcard/CANBus_Log_CAN0.txt /data/system/packages.xml; do
  a pull "$f" "$OUT/config/" >/dev/null 2>&1 || echo "  missing: $f"
done

echo "[3] prefs (KSW/wits/zlink app settings)"
for p in $(sh 'ls -d /data/data/com.wits.* /data/user_de/0/com.wits.* /data/data/com.zjinnova.* /data/data/com.szchoiceway.* /data/user_de/0/com.android.settings 2>/dev/null' | tr -d '\r'); do
  dst="$OUT/prefs/$(echo "$p" | tr / _)"
  mkdir -p "$dst"; a pull "$p/shared_prefs" "$dst/" >/dev/null 2>&1
  a pull "$p/databases" "$dst/" >/dev/null 2>&1
done

echo "[4] apks (KSW/vendor only)"
sh pm list packages -f | tr -d '\r' | sed 's/^package://' | grep -iE 'wits|ksw|zjinnova|zlink|szchoiceway|txz' | while read -r l; do
  path=${l%=*}; pkg=${l##*=}
  T=600 a pull "$path" "$OUT/apk/$pkg.apk" >/dev/null 2>&1 || echo "  could not pull: $pkg"
done

failed=0
if [ "$QUICK" = 1 ]; then
  last=$(ls -d "$ROOT"/backups/*/partitions/boot.img 2>/dev/null | tail -1)
  echo "[5] partition images skipped (--quick); last full set: ${last%/boot.img}"
  [ -n "$last" ] || echo "    none yet: run one full backup without --quick first" >&2
fi
[ "$QUICK" = 1 ] || echo "[5] partition images (for recovery), each checked against the device"
for b in boot recovery dtbo vbmeta persist splash devinfo; do
  [ "$QUICK" = 1 ] && break
  dev=/dev/block/bootdevice/by-name/$b
  case "$(sh "[ -e $dev ] && echo y || echo n" | tr -d '\r')" in
    n) continue ;;
    y) ;;
    *) echo "  FAIL $b (no answer from the unit)"; failed=1; continue ;;
  esac
  T=600 a exec-out "dd if=$dev 2>/dev/null" > "$OUT/partitions/$b.img"
  if [ "$b" = persist ]; then   # mounted and written by KSW while we read: a second read can differ, so check the size
    want=$(T=60 sh "blockdev --getsize64 $dev" | tr -d '\r'); got=$(stat -c %s "$OUT/partitions/$b.img")
  else
    want=$(T=300 sh "dd if=$dev 2>/dev/null | sha256sum" | cut -d' ' -f1)
    got=$(sha256sum "$OUT/partitions/$b.img" | cut -d' ' -f1)
  fi
  if [ -n "$want" ] && [ "$want" = "$got" ]; then echo "  OK   $b"; else echo "  FAIL $b (image does not match the device)"; failed=1; fi
done
[ "$QUICK" = 1 ] || (cd "$OUT/partitions" && sha256sum ./*.img > SHA256SUMS 2>/dev/null)

cp "$OUT/config/OEM/factory_config.xml" "$OUT/factory_config.ORIGINAL.xml" 2>/dev/null
[ -s "$OUT/factory_config.ORIGINAL.xml" ] || { echo "  FAIL factory_config.xml was not pulled"; failed=1; }
for f in getprop settings_system settings_secure settings_global packages_all; do   # empty = adb dropped mid-backup
  [ -s "$OUT/info/$f.txt" ] || { echo "  FAIL info/$f.txt is empty"; failed=1; }
done
du -sh "$OUT"
if [ "$failed" != 0 ]; then
  echo "BACKUP INCOMPLETE: $OUT — do not rely on it, run the script again." >&2
  exit 1
fi
echo "Done: $OUT"
echo "REMINDER: copy $OUT/factory_config.ORIGINAL.xml and partitions/ off the laptop too."
