#!/usr/bin/env bash
# Installs the card colour picker as a privileged system app (it needs CHANGE_OVERLAY_PACKAGES), then reboots once.
# Needs /system writable (verity off, adb root). Build first: theme-app/build.sh
# Usage: theme-app/install.sh <unit-ip>      Undo: delete /system/priv-app/KswTheme and the permissions file, reboot.
set -eu
D="${1:?give the IP}:5555"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/adb-connect.sh"
APK="$ROOT/theme-app/out/KswTheme.apk"
[ -f "$APK" ] || { echo "Build it first: theme-app/build.sh" >&2; exit 1; }
connect
T=90 a remount >/dev/null
sh 'mkdir -p /system/priv-app/KswTheme'
a push "$APK" /system/priv-app/KswTheme/KswTheme.apk >/dev/null
a push "$ROOT/theme-app/privapp-permissions-ksw-theme.xml" /system/etc/permissions/privapp-permissions-ksw-theme.xml >/dev/null
sh 'chmod 755 /system/priv-app/KswTheme; chmod 644 /system/priv-app/KswTheme/KswTheme.apk /system/etc/permissions/privapp-permissions-ksw-theme.xml
    restorecon -R /system/priv-app/KswTheme /system/etc/permissions/privapp-permissions-ksw-theme.xml; sync'
echo "Installed. Rebooting; it then shows as \"Home Theme\" in the app list."
a reboot || true
