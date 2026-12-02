#!/system/bin/sh
# Follows the headlights: Android dark mode while they are on, light mode when off.
# KSW logs every status change as `sendStatus Msg: {"jsonArg":"{\"acc\":1,...,\"ill\":1,...}","type":1}`;
# "ill" is the headlight (illumination) line from the car. Screen brightness stays with KSW.
# Test the parser on a laptop: sh night_mode.sh --test
ill_of() { echo "$1" | sed -n 's/.*\\"ill\\":\([01]\).*/\1/p'; }

if [ "${1:-}" = --test ]; then
  on='I IPowerManagerAppService: sendStatus Msg: {"jsonArg":"{\"acc\":1,\"ccd\":0,\"dormant\":false,\"epb\":0,\"ill\":1,\"lastMode\":0}","type":1}'
  off='{"jsonArg":"{\"acc\":1,\"ill\":0,\"rlight\":0}","type":1}'
  car='{"jsonArg":"{\"carData\":{\"speed\":42}}","type":2}'
  [ "$(ill_of "$on")" = 1 ] && [ "$(ill_of "$off")" = 0 ] && [ -z "$(ill_of "$car")" ] && echo "parser OK" && exit 0
  echo "parser FAILED"; exit 1
fi

log -t night_mode "started"
last=
while true; do   # logcat can end (buffer cleared, logd restart): start it again
  logcat -v raw -T 1 -s IPowerManagerAppService:I | while read -r line; do
    case $line in *'"ill\'*) ;; *) continue ;; esac
    ill=$(ill_of "$line")
    [ -z "$ill" ] || [ "$ill" = "$last" ] && continue
    last=$ill
    if [ "$ill" = 1 ]; then cmd uimode night yes; else cmd uimode night no; fi
    log -t night_mode "headlights $ill"
  done
  sleep 5
done
