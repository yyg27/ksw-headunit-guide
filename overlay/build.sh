#!/usr/bin/env bash
# Builds and signs a KSW overlay. Usage: overlay/build.sh [dir]   (dir = media, airc, ...; none = the launcher)
# Output: overlay/out/KswTrOverlay.apk for the launcher, overlay/<dir>/out/KswTr-<dir>.apk for the others.
# Needs aapt2, zipalign, apksigner (yay -S android-sdk-build-tools) and keytool (Java).
# First run: IP=<unit-ip> overlay/build.sh (pulls the unit's framework once). Optional: TARGET=<the unit's KswPLauncher.apk> to check every overlaid name exists in it.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT/overlay/${1:-.}"
NAME=KswTrOverlay; [ "${1:-.}" = . ] || NAME="KswTr-$(basename "$1")"
FW=${FW:-$ROOT/cache/framework-res.apk}                          # the unit's own copy, pulled once
if [ ! -f "$FW" ]; then
  [ -n "${IP:-}" ] || { echo "Need the unit's framework-res.apk once: run with IP=<unit-ip>, or set FW=<path>" >&2; exit 1; }
  mkdir -p "$(dirname "$FW")"; adb connect "$IP:5555" >/dev/null
  adb -s "$IP:5555" pull /system/framework/framework-res.apk "$FW" >/dev/null || exit 1
fi
KS=${KS:-$HOME/.config/ksw-overlay/overlay.jks}                  # signing key, kept out of the repo
rm -rf out && mkdir -p out
cp -r res out/res
# The unit runs tr-TR and the launcher ships values-tr-rTR, which beats plain values-tr: overlay both.
[ ! -d res/values-tr ] || { mkdir -p out/res/values-tr-rTR && cp res/values-tr/*.xml out/res/values-tr-rTR/; }

if [ -n "${TARGET:-}" ]; then
  aapt2 dump resources "$TARGET" | grep -oE 'string/[A-Za-z0-9_]+' | sort -u > out/target.txt
  grep -ohE '<string name="[^"]+"' res/*/strings.xml | sed -E 's/<string name="(.*)"/string\/\1/' | sort -u > out/ours.txt
  missing=$(comm -23 out/ours.txt out/target.txt)
  [ -z "$missing" ] && echo "all overlaid strings exist in $TARGET" || { echo "not in target (ignored on the unit):"; echo "$missing"; }
fi

aapt2 compile --dir out/res -o out/res.zip
# --no-resource-removal: keep strings that only exist in values-tr; the target app holds the defaults
aapt2 link -o out/unsigned.apk --manifest AndroidManifest.xml -I "$FW" out/res.zip --no-auto-version --no-resource-removal
zipalign -f -p 4 out/unsigned.apk out/aligned.apk
if [ ! -f "$KS" ]; then
  mkdir -p "$(dirname "$KS")"
  keytool -genkeypair -keystore "$KS" -storepass android -keypass android -alias overlay \
    -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=ksw-overlay" >/dev/null
fi
apksigner sign --ks "$KS" --ks-pass pass:android --ks-key-alias overlay --out "out/$NAME.apk" out/aligned.apk
apksigner verify "out/$NAME.apk"
echo "built: $(pwd)/out/$NAME.apk ($(du -h "out/$NAME.apk" | cut -f1))"
