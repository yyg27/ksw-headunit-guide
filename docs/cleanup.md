# Cleanup and speed: unused apps, animations

KSW firmware ships many apps a car never needs: print services, SIM tools, Qualcomm test menus, a Chinese keyboard
and voice assistant. They take RAM and some run in the background. They can be **disabled**, which is fully reversible,
instead of uninstalled.

## 1. See what runs

```sh
adb shell 'dumpsys meminfo | grep -m1 "Free RAM"'
adb shell 'pm list packages -d'                          # already disabled
adb shell 'pm list packages | sort' > packages.txt         # everything, to read through
adb shell 'dumpsys activity processes | grep -E "^ *\*APP\*|ProcessRecord" | head -40'   # what is running now
```

## 2. Disable, don't uninstall

```sh
adb shell pm disable-user --user 0 <package>     # undo: adb shell pm enable <package>
```

`disable-user` keeps the app on the system partition and its data; `pm enable` brings it back exactly as it was. An
uninstall of a system app can't always be undone without a reset. Write down every package you disable.

`tools/debloat.sh <ip>` does this from a list: it disables the safe ones, asks about each optional one, checks each
package exists on your unit first, logs every change to `debloat_log.txt`, and `tools/debloat.sh <ip> --undo` turns
them all back on.

### What was disabled on the test unit

All of these were off for weeks of daily use without a problem:

| Package | What it is |
|---|---|
| `com.android.egg`, `com.android.protips` | Android easter egg, tips widget |
| `com.android.dreams.basic`, `com.android.dreams.phototable`, `com.android.wallpaper.livepicker` | screensavers, live wallpaper picker |
| `com.android.bips`, `com.android.printservice.recommendation`, `com.android.printspooler` | printing |
| `com.android.cellbroadcastreceiver`, `com.android.stk` | SIM alerts and SIM toolkit (no SIM in the unit) |
| `com.android.traceur`, `com.google.android.feedback` | tracing tool, Google feedback |
| `com.dsi.ant.server` | ANT+ fitness sensors |
| `com.qualcomm.factory`, `com.qualcomm.qti.qmmi`, `com.qualcomm.qti.modemtestmode`, `com.qualcomm.qti.poweroffalarm`, `com.qualcomm.qti.qms.service.telemetry` | Qualcomm test menus, power-off alarm, telemetry (not KSW's factory settings) |
| `com.iflytek.inputmethod.google` | Chinese keyboard: only after another keyboard (Gboard) is the active one |
| `com.txznet.txz` | TXZ, KSW's Chinese voice assistant. **The voice button's short press goes to it** ([steering keys](steering-keys.md)): with TXZ off, a short press does nothing |
| `com.zoulou.dab` | DAB radio app (no DAB tuner on the test unit) |

Asked one by one and kept on the test unit: SpeedPlay phone mirroring, ES File Explorer (KSW's File Manager card may
open it), MX Player, the Google app (Maps voice search uses it), YouTube Music.

Free RAM afterwards: about 1.9 GB.

### Never disable

KSW's own apps and services (`com.wits.*`: launcher, CenterService, media, Bluetooth, A/C), anything for the CAN bus,
audio, the cameras (reverse, DVR app), Bluetooth and telephony, Google Play services, the system UI, the keyboard you
use, and the CarPlay app (ZLink). Some of these are what keeps the unit talking to the car.

Some apps come back by themselves: on the test unit KSW enabled ZLink again at every boot after it was disabled.
Check with `pm list packages -d` after a reboot.

## 3. Faster animations

```sh
adb shell settings put global window_animation_scale 0.5
adb shell settings put global transition_animation_scale 0.5
adb shell settings put global animator_duration_scale 0.5
```

`0` turns them off; `1` is the default and the undo. The same switches are in Developer options.

## Checked so far

| Firmware | Disabled | Free RAM after |
|---|---|---|
| `Ksw-Q-Userdebug_OS_v2.8.3` | the 21 in the table | about 1.9 GB |
