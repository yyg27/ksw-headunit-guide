#!/usr/bin/env bash
# Gives the Bluetooth radio to Android's stack: stops KSW's gocsdk and turns Android Bluetooth on ([Bluetooth](../docs/bluetooth.md)).
# Until the next reboot only: a reboot brings KSW's Bluetooth back. Needs adb root.
# Usage: tools/android-bt.sh <unit-ip>
set -eu
D="${1:?give the IP}:5555"
. "$(cd "$(dirname "$0")" && pwd)/adb-connect.sh"
connect
sh '
setprop vendor.disable.gocsdk 1      # KSW'"'"'s own hook (disable_gocsdk.sh on the test unit): stops gocsdk
sleep 3
svc bluetooth enable
sleep 8
dumpsys bluetooth_manager | sed -n 2,5p
ps -A | grep -q gocsdk && echo "WARNING: gocsdk is still running: this firmware may use another switch" || echo "gocsdk stopped"
'
