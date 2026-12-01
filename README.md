# KSW Android head unit notes

What one owner learned taking apart an aftermarket **KSW** Android head unit: how to get in, where the car's data is,
what the bundled apps really do, and how to change the look. Written so other KSW owners don't have to find it all again.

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

## Contents

| Topic | |
|---|---|
| [Car data without OBD](docs/car-data.md) | Speed, rpm, fuel litres, doors, belt, handbrake, headlights, A/C: KSW already logs them as JSON |
| [Dash cam shows "No signal"](docs/dash-cam.md) | Find out what kind of camera you have and which app it needs |
| Access: adb, root, writing `/system` | coming |
| Bluetooth: one chip, two stacks | coming (KSW turns its own Bluetooth off on purpose when the phone setting is "OEM") |
| Wireless CarPlay with ZLink | coming |
| Fixing the translations with an overlay | coming |
| Home screen cards: colours and pictures | coming |
| Boot animation | coming |
| Dark mode that follows the headlights | coming |

## Before you change anything

- **Back up first**: settings, package lists, the KSW config in `/mnt/vendor/persist/OEM/`, and partition images.
- **Keep the engine running** for longer sessions. Ignition on with the engine off drains the battery fast.
- Never edit the car type, CAN, screen or audio parts of KSW's factory config.
- Disable apps (`pm disable-user`), don't uninstall them, so every change can be undone.

## License

MIT. Not affiliated with KSW, BMW or any app vendor named here. Everything is from the owner's own unit and its
public firmware; use at your own risk.
