#!/usr/bin/env bash
# Disables unused apps on the unit, reversibly (pm disable-user, never uninstall). Logs every change to debloat_log.txt.
# Usage: tools/debloat.sh <unit-ip>          # safe list, then asks about each optional app
#        tools/debloat.sh <unit-ip> --undo   # re-enables everything this script disabled
# Never touches KSW (com.wits.*), the dash cam app (com.ankai.cardvr), Bluetooth, telephony, Google Play services, Maps, Chrome, ZLink or system UI.
set -u
D="${1:?give the IP}:5555"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
LOG="$ROOT/debloat_log.txt"
. "$ROOT/tools/adb-connect.sh"

# package | why it can go
SAFE="
com.android.egg|Android version easter egg
com.android.dreams.basic|screensaver
com.android.dreams.phototable|photo screensaver
com.android.protips|home screen tips widget
com.android.wallpaper.livepicker|live wallpaper picker
com.android.bips|built-in print service
com.android.printservice.recommendation|print service suggestions
com.android.printspooler|print queue
com.android.cellbroadcastreceiver|SIM emergency alerts (no SIM in the unit)
com.android.stk|SIM toolkit (no SIM)
com.android.traceur|system tracing tool
com.dsi.ant.server|ANT+ fitness sensor service
com.google.android.feedback|Google 'User feedback'
com.qualcomm.factory|Qualcomm factory test app (not the KSW factory settings)
com.qualcomm.qti.qmmi|Qualcomm hardware test menu
com.qualcomm.qti.modemtestmode|modem test mode
com.qualcomm.qti.poweroffalarm|power-off alarm clock
com.qualcomm.qti.qms.service.telemetry|Qualcomm telemetry
com.iflytek.inputmethod.google|Chinese keyboard (Gboard is the active keyboard)
com.txznet.txz|Chinese voice assistant, off in factory settings but still listening
com.zoulou.dab|DAB-Z digital radio
"
OPTIONAL="
com.suding.speedplay|SpeedPlay phone mirroring (ZLink is used instead)
com.estrongs.android.pop|ES File Explorer (old adware history): the File Manager card may open it
com.mxtech.videoplayer.ad|MX Player video player
com.google.android.googlequicksearchbox|Google app, 3 background processes: Maps voice search uses it
com.google.android.apps.youtube.music|YouTube Music
"

free_ram() { sh "dumpsys meminfo | grep -m1 'Free RAM'" | tr -d '\r' | sed 's/^ *//'; }

connect || exit 1

if [ "${2:-}" = "--undo" ]; then
  [ -f "$LOG" ] || { echo "Nothing to undo: $LOG does not exist."; exit 0; }
  grep -E '^[0-9-]+ [0-9:]+ disabled ' "$LOG" | awk '{print $4}' | sort -u | while read -r pkg; do
    if sh "pm enable $pkg" </dev/null | grep -q enabled; then
      echo "$(date '+%F %T') enabled $pkg" >> "$LOG"; echo "  enabled $pkg"
    else
      echo "  FAILED to enable $pkg"
    fi
  done
  exit 0
fi

installed=$(sh 'pm list packages' | tr -d '\r' | sed 's/^package://')
disabled_now=$(sh 'pm list packages -d' | tr -d '\r' | sed 's/^package://')
before=$(free_ram)

disable() {  # pkg why
  grep -qx "$1" <<< "$installed" || { echo "  -    $1 (not installed)"; return; }
  grep -qx "$1" <<< "$disabled_now" && { echo "  -    $1 (already disabled)"; return; }
  if sh "pm disable-user --user 0 $1" </dev/null | grep -q 'disabled-user'; then
    echo "$(date '+%F %T') disabled $1 # $2" >> "$LOG"; echo "  OFF  $1  ($2)"
  else
    echo "  FAIL $1"
  fi
}

echo "Safe list:"
while IFS='|' read -r pkg why; do [ -n "$pkg" ] && disable "$pkg" "$why"; done <<< "$SAFE"

echo -e "\nOptional (y = disable):"
while IFS='|' read -r pkg why; do
  [ -n "$pkg" ] || continue
  grep -qx "$pkg" <<< "$installed" || continue
  ans=""; read -rp "  $pkg — $why. Disable? [y/N] " ans </dev/tty 2>/dev/null || true   # no terminal: keep the app
  [[ $ans == [yY] ]] && disable "$pkg" "$why"
done <<< "$OPTIONAL"

echo -e "\nBefore: $before\nAfter:  $(free_ram)   (settles after a reboot)"
echo "Log: $LOG    Undo everything: tools/debloat.sh ${D%:*} --undo"
