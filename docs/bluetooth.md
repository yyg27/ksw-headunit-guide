# Bluetooth: one chip, two stacks

KSW units can run two different Bluetooth stacks, and on some units they share one radio. Which one is on decides
what your phone sees, whether calls go through the unit, and whether wireless CarPlay can work.

| Stack | What it is | Name phones see (test unit) |
|---|---|---|
| KSW's own (`gocsdk` daemon + `com.wits.ksw.bt`) | Calls, phone book and music through KSW's phone screen | the name set in KSW settings (`BMW320d`) |
| Android's | Normal Android Bluetooth: what ZLink (CarPlay) and other apps use | `QCOM-BTD` |

## 1. Which one is running on yours?

```sh
adb shell 'ps -A | grep gocsdk'                                # running = KSW's stack holds the radio
adb shell 'dumpsys bluetooth_manager | grep -m1 "state:"'       # ON = Android's stack is up
adb shell 'getprop | grep -iE "gocsdk|bt"'                     # e.g. vendor.disable.gocsdk
adb shell 'settings list system | grep -iE "bt_type|bluetooth"'
adb shell 'logcat -d | grep -iE "gocsdk|bt_firmware|hci" | tail -20'
```

| What you see | Meaning |
|---|---|
| `gocsdk` running, Android BT off | Normal KSW setup: phone pairs with KSW's name |
| `gocsdk` running, Android BT keeps crashing / restarting | Both want the same radio. On the test unit Android's firmware download failed and restarted in a loop while `gocsdk` ran |
| No `gocsdk`, Android BT `ON` | Android owns the radio: CarPlay apps can use it; KSW's name is gone |
| `gocsdk` running but KSW's name never shows up | Check the Bluetooth type setting (section 2) |

On the test unit (Qualcomm "pronto" radio) `gocsdk` holds the radio's channels `/dev/smd2` and `/dev/smd3`.

## 2. The Bluetooth type setting

Factory settings → Function has a phone / Bluetooth type (`BT_Type` in Android's system settings on the test unit).

| `BT_Type` | Meaning |
|---|---|
| `1` (OEM) | KSW's phone card opens the **car's own** phone screen. KSW then turns its own Bluetooth off at boot on purpose (`com.wits.ksw.bt` sends `AT#P0` to `gocsdk`): calls and music go through the car's original Bluetooth |
| other values | KSW's own phone screen and Bluetooth (check what your firmware lists) |

So with `BT_Type=1` an invisible KSW Bluetooth is expected, not a fault.

## 3. Switching between them (until the next reboot)

Give the radio to Android (KSW's own script for this is `disable_gocsdk.sh` on the test unit):

```sh
adb root
adb shell setprop vendor.disable.gocsdk 1
adb shell svc bluetooth enable
```

`tools/android-bt.sh <ip>` does these and tells you whether `gocsdk` really stopped.

Back to KSW: `svc bluetooth disable; setprop vendor.disable.gocsdk 0; start gocsdk`. On the test unit `gocsdk` came
back but kept its radio off until KSW's Bluetooth switch was turned on on the screen; setting its flags over adb did
nothing. A reboot also restores everything.

A boot script that stops `gocsdk` on every boot makes the switch permanent. It also means KSW's Bluetooth never
appears, so only do it if you use Android's stack every day.

## 4. Wi-Fi drops while Bluetooth works

On units where Wi-Fi and Bluetooth share the chip (the test unit's pronto does), every Bluetooth pairing or scan drops
Wi-Fi for a while. adb over Wi-Fi drops with it. For a Bluetooth test, start a log on the unit first and pull it later:

```sh
adb shell 'nohup logcat -v time -f /sdcard/bt_test.log >/dev/null 2>&1 &'
```

## Units checked so far

| Firmware | Radio | `BT_Type` | KSW name visible | Android BT usable |
|---|---|---|---|---|
| `Ksw-Q-Userdebug_OS_v2.8.3` | Qualcomm pronto (shared with Wi-Fi) | 1 (OEM) | no, by design | yes, after stopping `gocsdk` |
