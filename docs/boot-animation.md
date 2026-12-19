# Boot animation

KSW units often keep their boot animation outside `/system`, so replacing `/system/media/bootanimation.zip` may do
nothing. Find where yours lives first.

## 1. Find it

```sh
adb root
adb shell 'for p in /mnt/vendor/persist/bootanimation.zip /system/media/bootanimation.zip \
  /oem/media/bootanimation.zip /product/media/bootanimation.zip; do [ -f $p ] && ls -laZ $p; done'
adb shell 'find / -name "bootanimation*.zip" 2>/dev/null'     # if none of the above
adb shell wm size                                             # the size to make yours
```

On the test unit the only copy was `/mnt/vendor/persist/bootanimation.zip` (1280x480, 30 fps, 250 frames). `persist`
is a small partition: check the free space (`adb shell df /mnt/vendor/persist`) before you put a bigger file there.

**Back up the original** before anything else: `adb pull <its path>`.

## 2. Make one

The standard Android format: a zip **without compression** holding `desc.txt` and folders of frames.

```
desc.txt:
1280 480 30          # width height fps
p 1 0 part0          # play part0 once
p 0 0 part1          # then loop part1 until boot is done
```

```sh
cd anim && zip -0 -r ../bootanimation.zip desc.txt part0 part1    # -0 = stored; compressed zips don't play
```

Frames are numbered images (`image001.jpg`, ...) at the screen size. Keep the frame count and size reasonable; a slow
unit drops frames.

## 3. Install and preview

`bootanim/install.sh <ip> <zip>` does this for every copy it finds, checks the free space and the checksum, and keeps
your backup as the original (`--restore`, `--preview`). By hand:

Write into the existing file instead of replacing it, so its owner, mode and SELinux label stay as they were:

```sh
adb push bootanimation.zip /data/local/tmp/
adb shell 'cat /data/local/tmp/bootanimation.zip > /mnt/vendor/persist/bootanimation.zip && sync'
adb shell sha256sum /mnt/vendor/persist/bootanimation.zip       # must match the file on your computer
# play it once without rebooting:
adb shell 'setprop service.bootanim.exit 0; start bootanim; sleep 10; setprop service.bootanim.exit 1; stop bootanim'
```

For a copy under `/system`, `adb remount` first ([Access](access.md)). Undo: write the original back the same way.

## Checked so far

| Firmware | Location | Original |
|---|---|---|
| `Ksw-Q-Userdebug_OS_v2.8.3` | `/mnt/vendor/persist/bootanimation.zip` (only copy) | 1280x480, 30 fps, 250 frames |
