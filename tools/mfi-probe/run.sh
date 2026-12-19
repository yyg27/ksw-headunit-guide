#!/usr/bin/env bash
# Builds mfi-probe, puts it on the unit and reads the Apple chip's ID registers (read-only) ([CarPlay](../../docs/carplay.md)).
# Usage: tools/mfi-probe/run.sh <unit-ip> [/dev/i2c-N]   (default: the bus ZLink's persist.zj.mfi.channel names, else 5)
# Stop every CarPlay app first, so only the probe talks to the chip.
set -eu
D="${1:?give the IP}:5555"
HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/../adb-connect.sh"
connect
DEV=${2:-/dev/i2c-$(sh 'getprop persist.zj.mfi.channel' | tr -d '\r' | grep -E '^[0-9]+$' || echo 5)}
"$HERE/build.sh" >/dev/null
a push "$HERE/mfi-probe" /data/local/tmp/mfi-probe >/dev/null
sh "chmod 755 /data/local/tmp/mfi-probe; /data/local/tmp/mfi-probe $DEV" | tr -d '\r'
