# Dark mode that follows the headlights

KSW dims the screen when the headlights are on, but Android's own dark mode stays as it is, so apps like Google Maps
stay bright at night. KSW already reports the headlights in the log ([Car data](car-data.md)): the `ill` field of the
type 1 status line. A small boot script can turn dark mode on and off with it.

## 1. Check that your car sends it

Turn the headlights on and off while watching:

```sh
adb logcat -v time -s IPowerManagerAppService:I | grep -o '\\"ill\\":[01]'
```

`ill` should change with the lights. If it never does, your car or CAN profile doesn't send it, and this page doesn't
apply. Also check that the unit accepts the dark mode command: `adb shell cmd uimode night yes` (and `no`).

## 2. The script

`/system/bin/night_mode.sh`:

```sh
#!/system/bin/sh
# Android dark mode while the headlights are on. Screen brightness stays with KSW.
ill_of() { echo "$1" | sed -n 's/.*\\"ill\\":\([01]\).*/\1/p'; }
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
```

`/system/etc/init/night-mode.rc`:

```
service nightmode /system/bin/sh /system/bin/night_mode.sh
    class late_start
    user root
    group root
    disabled
    seclabel u:r:adbd:s0

on property:sys.boot_completed=1
    start nightmode
```

The `seclabel` is the one KSW's own boot scripts use on the test unit; check yours
(`grep seclabel /system/etc/init/*.rc`) and use the same.

## 3. Install

`dark-mode/install.sh <ip>` does this (it tests the parser on your laptop first). By hand:

Needs writable `/system` ([Access](access.md)):

```sh
adb root && adb remount
adb push night_mode.sh /system/bin/
adb push night-mode.rc /system/etc/init/
adb shell 'chmod 755 /system/bin/night_mode.sh; chmod 644 /system/etc/init/night-mode.rc
  restorecon /system/bin/night_mode.sh /system/etc/init/night-mode.rc'
adb reboot
adb logcat -d | grep night_mode         # "started", then "headlights 1/0" when you switch them
```

Undo: delete both files, reboot.

If an app or the screen flickers or restarts at dusk, look for many `headlights` lines close together: some cars
switch `ill` often (auto lights, tunnels), and every dark mode change makes apps redraw.

## Checked so far

| Car | `ill` follows the headlights | Works |
|---|---|---|
| BMW F30 (2018), test unit | yes | yes |
