# Fixing the translations with an overlay

KSW's launcher and apps ship machine translations for many languages, often poor ones, and some leftover Chinese.
You can't edit the launcher itself: it is signed with the firmware's platform key and runs as the system user, so a
re-signed copy won't install. An **overlay** (a runtime resource overlay, RRO) can replace its strings, images, colours
and layouts without touching its code.

## 1. Find what to overlay

```sh
adb shell getprop persist.sys.locale                       # your language, e.g. tr-TR
adb shell pm path com.wits.ksw                             # the launcher; also com.wits.ksw.media, ...airc
adb pull <that path> launcher.apk
aapt2 dump resources launcher.apk | grep -oE 'config [a-z]{2}(-r[A-Z]{2})?' | sort -u   # its language folders
aapt2 dump resources launcher.apk | grep -A1 'string/<name>'   # one string, all languages
```

Look at the screen, find the bad text in the dump, note its resource name. Things that mattered on the test unit:

- **The exact language folder.** The unit runs `tr-TR` and the launcher ships `values-tr-rTR`, which beats a plain
  `values-tr`. Your overlay has to cover the folder the app uses (or both).
- **Arrays.** Some menus read a `string-array`, not single strings (the ID6 settings menu reads `set_id6_function`). An
  overlaid array must keep the **same number of items** as the original.
- **Each UI style has its own strings.** Only overlay the ones your UI (ID6, ID7, ...) shows.
- **Other KSW apps** (media player `com.wits.ksw.media`, A/C `com.wits.ksw.airc`) need their own overlay each.

## 2. Build it

This guide's `overlay/` is a finished Turkish one (launcher in `overlay/res/`, media player and A/C in `overlay/media/`,
`overlay/airc/`): `IP=<unit-ip> overlay/build.sh [media|airc]` builds it, `overlay/install.sh <ip>` installs it with
one reboot, `--remove` takes it off. For another language, put your strings in place of the `values-tr` files. By hand:

An overlay is a code-free APK with your `res/` folder and this manifest:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="your.name.ksw.overlay"
    android:versionCode="1" android:versionName="1.0">
    <overlay android:targetPackage="com.wits.ksw" android:priority="10" />
    <application android:hasCode="false" android:label="KSW text overlay" />
</manifest>
```

```sh
adb pull /system/framework/framework-res.apk          # link against the unit's own framework
aapt2 compile --dir res -o res.zip
aapt2 link -o unsigned.apk --manifest AndroidManifest.xml -I framework-res.apk res.zip \
  --no-auto-version --no-resource-removal
zipalign -f -p 4 unsigned.apk aligned.apk
apksigner sign --ks your.jks --out overlay.apk aligned.apk   # any key of yours
```

**`--no-resource-removal` matters:** without it aapt2 silently drops strings that only exist in a language folder,
and the overlay changes nothing. Check the names exist in the target before you install:
`aapt2 dump resources launcher.apk | grep -c 'string/<name>'` (names it doesn't have are ignored on the unit).

## 3. Install it

The test unit had it in `/system/app`, as the community KSW overlay installer does (needs writable `/system`, see
[Access](access.md)); a plain `adb install` wasn't tried:

```sh
adb root && adb remount
adb shell mkdir -p /system/app/KswOverlay
adb push overlay.apk /system/app/KswOverlay/
adb shell 'chmod 755 /system/app/KswOverlay; chmod 644 /system/app/KswOverlay/*.apk; restorecon -R /system/app/KswOverlay'
adb reboot
adb shell cmd overlay list com.wits.ksw                 # [ ] your.name.ksw.overlay
adb shell cmd overlay enable your.name.ksw.overlay
adb shell am force-stop com.wits.ksw                    # the launcher reloads with the new text
```

Undo: `cmd overlay disable <package>`, delete the folder, reboot.

## Checked so far

| Firmware | Launcher language folder | Overlay from `/system/app` | Note |
|---|---|---|---|
| `Ksw-Q-Userdebug_OS_v2.8.3`, ID6 | `values-tr-rTR` | works | Turkish: 222 of 279 community strings existed in this launcher; settings menu tabs: 7, not 9 |
