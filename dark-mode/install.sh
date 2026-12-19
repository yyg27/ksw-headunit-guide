#!/usr/bin/env bash
# Installs the boot service that turns Android dark mode on while the headlights are on (see night_mode.sh).
# Needs /system writable (verity off, adb root). Starts on the next boot.
# Usage: dark-mode/install.sh <unit-ip>      Undo: delete /system/etc/init/night-mode.rc and /system/bin/night_mode.sh, reboot.
set -eu
D="${1:?give the IP}:5555"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/adb-connect.sh"
command sh "$ROOT/dark-mode/night_mode.sh" --test   # command: skip adb-connect.sh's sh(); the parser, on this laptop, before anything goes to the unit
connect
T=90 a remount >/dev/null
a push "$ROOT/dark-mode/night-mode.rc" /system/etc/init/night-mode.rc >/dev/null
a push "$ROOT/dark-mode/night_mode.sh" /system/bin/night_mode.sh >/dev/null
sh 'chmod 644 /system/etc/init/night-mode.rc; chmod 755 /system/bin/night_mode.sh; chown root:shell /system/bin/night_mode.sh
    restorecon /system/etc/init/night-mode.rc /system/bin/night_mode.sh; sync'
echo "Installed, starts on the next boot. Check: adb shell logcat -d | grep night_mode"
