#!/usr/bin/env bash
# Installs KSW overlays on the unit with one reboot, or removes them with --remove.
# Usage: overlay/install.sh <unit-ip> [launcher] [media] [airc] [--remove]   (no names = all three)
# Puts each APK in /system/app like the community KswOverlay installer (needs verity off and adb root).
set -eu
D="${1:?give the IP}:5555"; shift
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/adb-connect.sh"
remove=0; names=()
for x in "$@"; do [ "$x" = --remove ] && remove=1 || names+=("$x"); done
[ ${#names[@]} -gt 0 ] || names=(launcher media airc)

apk_of() { [ "$1" = launcher ] && echo "$ROOT/overlay/out/KswTrOverlay.apk" || echo "$ROOT/overlay/$1/out/KswTr-$1.apk"; }
pkg_of() { aapt2 dump badging "$1" | sed -n "s/^package: name='\([^']*\)'.*/\1/p"; }
pkgs=()
for n in "${names[@]}"; do
  apk=$(apk_of "$n")
  [ $remove = 1 ] && [ ! -f "$apk" ] && { pkgs+=(""); continue; }   # removing needs no APK: the folder goes, the reboot unloads it
  [ -f "$apk" ] || { echo "Build it first: overlay/build.sh $([ "$n" = launcher ] || echo "$n")" >&2; exit 1; }
  pkgs+=("$(pkg_of "$apk")")
done

connect
T=90 a remount >/dev/null
for i in "${!names[@]}"; do
  apk=$(apk_of "${names[$i]}"); dir=/system/app/$(basename "$apk" .apk)
  if [ $remove = 1 ]; then
    sh "${pkgs[$i]:+cmd overlay disable ${pkgs[$i]} >/dev/null 2>&1;} rm -rf $dir"; echo "removed ${names[$i]}"
  else
    sh "mkdir -p $dir"; a push "$apk" "$dir/$(basename "$apk")" >/dev/null
    sh "chmod 755 $dir; chmod 644 $dir/*.apk; restorecon -R $dir"; echo "installed ${names[$i]} (${pkgs[$i]})"
  fi
done
sh sync
echo "Rebooting..."; a reboot || true
[ $remove = 1 ] && exit 0
sleep 40; connect
for p in "${pkgs[@]}"; do
  case $p in com.yyg.ksw.card.*) continue ;; esac   # card colours stay off: the theme app picks one
  sh "for i in 1 2 3 4 5 6; do cmd overlay list | grep -q $p && break; sleep 5; done; cmd overlay enable $p"
done
sh "am force-stop com.wits.ksw; am force-stop com.wits.ksw.media; cmd overlay list | grep -E 'com.yyg.ksw.overlay|^com.wits'"
echo "Done. Undo: overlay/install.sh ${D%:*} ${names[*]} --remove"
