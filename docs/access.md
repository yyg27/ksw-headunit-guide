# Access: adb, root, writing `/system`

Every other page needs adb. Most need root, and some need to write `/system`. How far you can go depends on how your
unit's firmware was built, so check first.

## 1. Check what your firmware allows

Turn on developer options first: Settings → About device → tap **Build number** seven times, then Settings → System →
Developer options → **USB debugging** (and **Wireless debugging** if it is there). Connect over USB once, then:

```sh
adb shell getprop ro.build.type                 # userdebug = adb root works; user = no root this way
adb shell getprop ro.boot.verifiedbootstate     # orange = bootloader unlocked; green = locked
adb shell getprop ro.boot.veritymode            # enforcing = /system is protected until verity is off
adb shell getprop ro.control_privapp_permissions  # enforcing = see "privileged apps" below
adb shell getprop ro.build.display.id           # the firmware name, for the table at the end
```

| `ro.build.type` | Bootloader | What you can do |
|---|---|---|
| `userdebug` | unlocked (`orange`) | Everything on this guide: `adb root`, `adb remount`, writing `/system` |
| `userdebug` | locked (`green`) | `adb root` works; writing `/system` may fail after verity is off. Stop there unless you can unlock it |
| `user` | any | No `adb root`. Pages that only read logs or install normal apps still work; root needs Magisk, which is outside this guide |

## 2. adb over Wi-Fi

The unit is in the dashboard, so a cable is awkward. Put the unit and the laptop on the same Wi-Fi (a phone hotspot
works), then once over USB:

```sh
adb tcpip 5555
adb connect <unit-ip>:5555        # the IP is in Settings → Wi-Fi → the network
adb root && adb connect <unit-ip>:5555   # adb root restarts adbd, so connect again
```

"Connection refused" means wireless adb is off: connect over USB and run `adb tcpip 5555` again. A reboot may turn it
off. On units where Bluetooth and Wi-Fi share one chip, adb over Wi-Fi drops for a while during every Bluetooth
pairing or scan ([Bluetooth](bluetooth.md)).

## 3. Back up before writing anything

`tools/backup.sh <ip>` does all of this read-only and checks each partition image against the unit (`--quick` skips
the images). By hand:

```sh
adb shell 'ls -l /dev/block/by-name/'                        # the partition names
adb shell 'dd if=/dev/block/by-name/system of=/sdcard/system.img'   # repeat per partition you will touch
adb pull /sdcard/system.img
adb pull /mnt/vendor/persist/OEM/                            # KSW's config: factory_config.xml, FACTORY_SETTINGS
adb shell settings list system > settings_system.txt         # also secure and global
adb shell pm list packages -f > packages.txt
```

Keep `factory_config.xml` somewhere off the laptop too. It holds the car type, CAN, screen and audio settings; a wrong
value there can leave the unit not talking to the car.

## 4. Writing `/system`

```sh
adb root
adb disable-verity        # once; needs a reboot
adb reboot
adb root && adb remount   # /system is writable until the next reboot
```

Undo: `adb enable-verity` and a reboot (files you added stay; delete them first).

### Boot scripts

KSW starts its own helpers from `.rc` files in `/system/etc/init/`. You can add your own the same way: a `.rc` file
there plus a script in `/system/bin/`. Look at KSW's files for the SELinux label they run under
(`grep seclabel /system/etc/init/*.rc`) and use the same.

**To switch a boot script off, move it out of `/system/etc/init/`.** On the test unit init still ran a file renamed to
`zlink-bt.rc.off` inside that folder.

### Privileged apps

An app in `/system/priv-app/` gets privileged permissions only if they are listed in an XML file in
`/system/etc/permissions/`. With `ro.control_privapp_permissions=enforcing`, **a privileged permission the app asks
for but the list doesn't name stops the unit from booting** (boot loop). Before you reboot, check every permission
the app asks for (`aapt2 dump permissions app.apk`) against your list. Have the partition backup and a working USB adb
before the first try.

## 5. KSW's settings

- **Factory settings** (car type, CAN, DVR, Bluetooth type, UI style): in KSW settings, behind a code. The test unit
  uses `1314`; other firmware may use another.
- Many of them are mirrored in Android's system settings, so they can be read and changed over adb:
  `adb shell settings list system | grep -iE 'dvr|bt_|ui|voice'`.
- The files are in `/mnt/vendor/persist/OEM/`.

## Units checked so far

| Firmware (`ro.build.display.id`) | SoC | Android | Build type | Bootloader | `/system` writable |
|---|---|---|---|---|---|
| `Ksw-Q-Userdebug_OS_v2.8.3` | Snapdragon 625 (`msm8953`) | 10 | userdebug | unlocked | yes, after `disable-verity` |

Checked yours? Add a row (issue or pull request) with the output of the commands in section 1.
