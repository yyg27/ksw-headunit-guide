# KSW Android head unit notes

What one owner learned taking apart an aftermarket **KSW** Android head unit: how to get in, where the car's data is,
what the bundled apps really do, and how to change the look. Written so other KSW owners don't have to find it all again.

Most people come for one of these: a dash cam that shows "No signal", a slow unit full of apps nobody uses, or the
car's speed, rpm and fuel without an OBD adapter.

KSW units replace or sit in front of the factory screen in many BMW, Mercedes and Audi models, and run a custom
Android with KSW's own launcher (`com.wits.ksw`) and a "CenterService" (`com.wits.pms`) that talks to the car through
a small microcontroller (MCU) on the CAN bus.

## Tested on

| | |
|---|---|
| Car | BMW F30 3 Series (2018), factory NBT Evo ID6 iDrive kept behind the unit |
| Unit | KSW, Qualcomm Snapdragon 625 (`msm8953`), Android 10, build `Ksw-Q-Userdebug_OS_v2.8.3` |
| UI | `BMW_EVO_ID6` (the unit also offers ID5 and ID7 styles) |

Other KSW units share most of the software, but check each step on yours. Notes say when something was seen only on
this unit.

## Start here

1. **[Access](docs/access.md)**: turn on adb and check what your firmware allows (root, writing `/system`). Every
   other page builds on it.
2. **Back up**: `tools/backup.sh <ip>` before the first change (see "Before you change anything" below).
3. Pick a page. Most start with read-only commands that show which case your unit is, then the steps for it.

## Contents

**Getting started**

| | |
|---|---|
| [Access: adb, root, writing `/system`](docs/access.md) | What your firmware allows, adb over Wi-Fi, backups, boot scripts, privileged apps |
| [Cleanup and speed](docs/cleanup.md) | Disable unused apps reversibly (what was safe on the test unit, what never to touch), faster animations |

**Things that don't work**

| | |
|---|---|
| [Dash cam shows "No signal"](docs/dash-cam.md) | Find out what kind of camera you have and which app it needs |
| [Bluetooth: one chip, two stacks](docs/bluetooth.md) | KSW's Bluetooth vs Android's, why KSW's name may be gone on purpose |
| [Wireless CarPlay](docs/carplay.md) | ZLink stops at the Wi-Fi step on the test unit; the open-source xcertplay showed CarPlay but stuttered on 2.4 GHz. How it fits together and how to test |

**Car data and buttons**

| | |
|---|---|
| [Car data without OBD](docs/car-data.md) | Speed, rpm, fuel litres, doors, belt, handbrake, headlights, A/C: KSW already logs them as JSON |
| [Steering wheel buttons and the voice button](docs/steering-keys.md) | What each button sends (`getevent` stays empty), why the voice button opens Maps, catching its short press in your app |

**Look**

| | |
|---|---|
| [Fixing the translations](docs/translations.md) | Replace the launcher's strings with an overlay |
| [Home screen cards](docs/home-cards.md) | Card colours and your own car picture, switched with one command |
| [Boot animation](docs/boot-animation.md) | Where KSW keeps it and how to replace it safely |
| [Dark mode that follows the headlights](docs/dark-mode.md) | A small boot script reading the headlight line |

## Tools

Scripts that do what the pages describe, run from this folder on a Linux laptop with `adb` (the unit on the same
Wi-Fi, `adb root` available). They were only tried on Linux; macOS and Windows (WSL) are untested. Each takes the unit's IP; the connect helper finds the unit again if its address changes.

| Tool | What it does |
|---|---|
| `tools/backup.sh <ip> [--quick]` | Read-only backup: settings, packages, KSW config, apps' prefs, partition images (each checked; `--quick` skips them) |
| `tools/debloat.sh <ip>` | Disables unused apps reversibly and logs them; `--undo` turns them back on ([cleanup](docs/cleanup.md)) |
| `tools/android-bt.sh <ip>` | Gives the Bluetooth radio to Android's stack until the next reboot ([Bluetooth](docs/bluetooth.md)) |
| `tools/mfi-probe/run.sh <ip>` | Reads the Apple (MFi) chip CarPlay needs, with the timing it wants ([CarPlay](docs/carplay.md)) |
| `tools/xcertplay-try.sh <ip> <apk>` | One wireless CarPlay try with xcertplay, logged on the unit and counted ([CarPlay](docs/carplay.md)) |
| `tools/capture-keys.sh <ip>` | Records what the steering wheel buttons and the knob send ([steering keys](docs/steering-keys.md)) |
| `tools/guide-check.sh <ip>` | Runs every page's read-only check command and saves the output |
| `overlay/build.sh`, `overlay/install.sh <ip>` | Builds and installs the translation overlays ([translations](docs/translations.md)) |
| `overlay/cards/make.sh` | Card colour overlays and your own car photo ([home cards](docs/home-cards.md)) |
| `theme-app/build.sh`, `theme-app/install.sh <ip>` | "Home Theme": picks the card colour with the knob or touch ([home cards](docs/home-cards.md)) |
| `bootanim/install.sh <ip> <zip>` | Replaces the boot animation, keeps the original ([boot animation](docs/boot-animation.md)) |
| `dark-mode/install.sh <ip>` | Dark mode that follows the headlights ([dark mode](docs/dark-mode.md)) |

### What the tools need

`adb`, Android build-tools (`aapt2`, `zipalign`, `apksigner`, `d8`), an Android platform jar (`android.jar`, only for
the theme app), a JDK, ImageMagick 7 (`magick`, only for the card colours), and the Android NDK (only for `tools/mfi-probe`).

**Arch Linux** (the build-tools and platform come from the AUR):

```sh
sudo pacman -S --needed android-tools jdk-openjdk imagemagick
yay -S android-sdk-build-tools android-platform
yay -S android-ndk          # only for tools/mfi-probe; then: export NDK=/opt/android-ndk
```

**Debian / Ubuntu** (the Google SDK installers are in Ubuntu's `multiverse` and Debian's `contrib`; they download
the tools from Google while installing):

```sh
sudo apt install adb default-jdk google-android-build-tools-34.0.0-installer google-android-platform-34-installer
export PATH="/usr/lib/android-sdk/build-tools/34.0.0:$PATH"   # put this line in ~/.bashrc too
```

The NDK (only for `tools/mfi-probe`): download it from developer.android.com/ndk, unpack it and
`export NDK=<that folder>`.

Ubuntu 24.04 and older Debian only ship ImageMagick 6 (`convert`, no `magick`). For the card colours, take the
ImageMagick 7 AppImage from imagemagick.org and save it as `magick` somewhere on your `PATH`.

## Before you change anything

- **Back up first**: settings, package lists, the KSW config in `/mnt/vendor/persist/OEM/`, and partition images.
- **Keep the engine running** for longer sessions. Ignition on with the engine off drains the battery fast.
- Never edit the car type, CAN, screen or audio parts of KSW's factory config.
- Disable apps (`pm disable-user`), don't uninstall them, so every change can be undone.

## Add your unit

Most pages end with a "checked so far" table. Ran a page's check commands on your unit? Open an issue or a pull request
with the output and a row for the table, even when your result differs: that is the useful part.

## License

MIT. Not affiliated with KSW, BMW or any app vendor named here. Everything is from the owner's own unit and its
public firmware; use at your own risk.
