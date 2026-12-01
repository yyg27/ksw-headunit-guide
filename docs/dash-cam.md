# Dash cam shows "No signal"

Many KSW units come with a front dash cam with ADAS (lane and collision warnings) plugged into a USB port behind the
unit, and the DVR/ADAS app `com.ankai.cardvr`. A common complaint: the DVR card says "No signal", or the app opens
with no picture, and camera viewer apps don't help either.

Dash cams sold with these units differ, so this page doesn't give one recipe. It shows how to find out what kind of
camera you have and what it needs. The test unit's camera is the worked example; the table at the end collects the
cameras people have checked.

## 1. What kind of camera is it?

List the USB devices with their interface class:

```sh
adb shell 'for d in /sys/bus/usb/devices/*; do [ -f $d/idVendor ] || continue
  echo "$(cat $d/idVendor):$(cat $d/idProduct)  $(cat $d/product 2>/dev/null)  class: $(cat $d/*:*/bInterfaceClass 2>/dev/null | tr "\n" " ")"; done'
```

The camera is usually the entry that isn't a hub, your phone, or a USB stick you plugged in. Its class tells you which
section to read:

| Class | What the camera is | Go to |
|---|---|---|
| `0e` | A real USB video (UVC) camera | [2a](#2a-uvc-camera-class-0e) |
| `08` | A USB **disk**: the camera talks through a file on it | [2b](#2b-usb-disk-class-08) |
| not in the list | An analog camera on the unit's video input, or not connected | [2c](#2c-analog-or-not-seen) |

Don't trust the product name. The test camera calls itself **"GENERAL - UVC"** but is class `08`. A `/dev/video0` may
also exist without a UVC camera: it belongs to the unit's own analog inputs.

## 2a. UVC camera (class `0e`)

Android sees it as a camera. Any USB camera app that supports UVC shows the picture. KSW's `com.ankai.cardvr` may not
use it, because that app talks to disk-type cameras (2b). Set the DVR card to open the UVC app you chose (section 3).

## 2b. USB disk (class `08`)

The camera shows up as a small disk (often vfat, a few GB). Its apps send commands and receive video by reading and
writing a special file on that disk, so the camera only works with an app that knows its file. Look at what the disk
holds:

```sh
adb shell dumpsys mount | grep -A3 DiskInfo          # the small USB disk is the camera
adb shell 'for v in /storage/*; do echo "== $v"; ls -la $v; done'
```

Then:

| What's on the camera disk | What to do |
|---|---|
| An `.apk` | That is the camera's own app. Install it and point the DVR card at it (below and section 3) |
| `akfile` or `yzfile` (root or one folder down) | KSW's own `com.ankai.cardvr` speaks this camera's protocol: check the DVR settings (section 3) |
| Some other odd file, no APK | The file's name identifies the protocol. Search for it, check the table at the end, and the seller's download page |

Installing the camera's own app:

```sh
adb pull /storage/<camera-disk>/<app>.apk camera.apk
aapt2 dump badging camera.apk | grep package:       # its package name, needed for section 3
adb install camera.apk
```

Grant it storage (and microphone, if it records sound) in Android's app settings, or with `adb shell pm grant`.
Keep a copy of the APK off the camera: it may be the only place it comes from.

**Worked example (test unit):** USB ID `1902:3241`, class `08`, a 2 GB vfat disk labelled `Buildwin`. The disk had no
`akfile`/`yzfile` but held `DVR.apk` (`com.fvision.camera`, "Traffic safety guard", `0330_v1.7.4`), its special file
`VSFILE` (300 KB) and `Android/data/com.fvision.camera/`. Installing `DVR.apk` gave a live picture at once.

### Why the special file matters (for the curious)

Read from `libdvr.so` in `com.ankai.cardvr`; the fvision app works the same way with `VSFILE`. The app passes the
file's path to the native library, which checks the app's signature, refuses an empty file, and opens it with
`O_RDWR|O_DIRECT` (no cache) and a 256 KB buffer. Commands and preview frames then go through reads and writes of the
file's sectors, and the camera's firmware answers in them. So only the camera can create the file, copying it to
another disk does nothing, and an app that looks for a different file name never connects. `com.ankai.cardvr` looks
for the names in its `assets/dvr.json`; if none is found its log stops after `load: security` and never shows
`connecting:`.

## 2c. Analog or not seen

If no new USB device appears, the camera is either on the unit's analog (CVBS) video input or not connected. For an
analog camera the DVR card must open the analog input (`DVR_Type` = 1, section 3). If it still shows "No signal",
check the wiring and the camera's power.

## 3. Tell the DVR card what to open

In KSW's factory settings → Function → DVR, or over adb:

| Setting | Meaning |
|---|---|
| `DVR_Type` = 1 | The DVR card opens the analog (CVBS) video input |
| `DVR_Type` = 2 | The DVR card opens the USB DVR app named in `DVRApk_PackageName` |
| `DVRApk_PackageName` | Package of that app; `com.ankai.cardvr` by default |

```sh
adb shell settings get system DVR_Type
adb shell settings put system DVR_Type 2
adb shell settings put system DVRApk_PackageName <package from 2a/2b>
```

Undo: put back `com.ankai.cardvr` (or the value `get` showed before) and uninstall the camera app.

## Dead ends on the test unit (not the cause there)

- **The licence:** `com.ankai.cardvr`'s encrypted `my.ini` only holds its ADAS server settings; its "ready" flag is
  always set.
- **USB permission:** giving the app a default permission for the device changed nothing; it never opens the USB
  device directly.
- **UVC camera apps:** they can't see a class `08` camera.
- **`LOST.DIR`:** the app only uses it to order the disks it scans; every mounted removable disk is checked.

## Cameras checked so far

| USB ID | Name it reports | Class | On its disk | App that works |
|---|---|---|---|---|
| `1902:3241` | GENERAL - UVC | `08` | `DVR.apk`, `VSFILE` | `com.fvision.camera` (from the camera disk) |

Checked yours? Add a row (open an issue or a pull request) with the output of the commands in sections 1 and 2b.
