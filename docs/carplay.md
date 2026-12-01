# Wireless CarPlay with ZLink: status and findings

**Not working on the test unit yet.** This page is what was found so far: how the pieces fit, where to look on your
unit, and where the test unit stopped. Wired CarPlay couldn't be tested (the test iPhone's port is broken).

## How it is meant to work

KSW units use **ZLink** (`com.zjinnova.zlink`) for CarPlay and Android Auto, plus a native helper daemon (`z-link` /
"btopt" on the test unit). Wireless CarPlay goes in this order:

1. The iPhone pairs with the unit over **Bluetooth** (Android's stack, not KSW's; see [Bluetooth](bluetooth.md)).
2. The unit reads the iPhone's services and finds the CarPlay one (UUID `02030302-1d19-415f-86f2-22a2106a0a77`).
3. ZLink opens a Bluetooth (RFCOMM) channel to the iPhone's CarPlay service and passes the phone's details to the
   daemon.
4. The daemon asks ZLink for the unit's **Wi-Fi access point** details (message `0x0607`, every 5 s, until answered).
5. ZLink starts the unit's AP and answers (`0x0608`: SSID, password, band, interface).
6. The iPhone joins that Wi-Fi and CarPlay runs over it.

## 1. Check your unit

```sh
adb shell 'pm list packages -f | grep -i zlink'              # which ZLink, from where (/system = factory)
adb shell 'dumpsys package com.zjinnova.zlink | grep -E "versionName|privateFlags|TETHER|OVERRIDE_WIFI"'
adb shell 'ls /system/bin | grep -i link'                    # the daemon
adb shell 'ps -A | grep -iE "gocsdk|zlink"'                   # gocsdk running = Android BT can't work (Bluetooth page)
adb shell 'ls -d /dev/i2c-*'                                  # the Apple authentication chip sits on one of these
```

Things that block it, each found on the test unit:

| Blocker | How to see it |
|---|---|
| KSW's Bluetooth (`gocsdk`) holds the radio | Android BT crash-loops; the iPhone only sees KSW's name |
| ZLink isn't licensed / activated | ZLink's own screen asks for activation (the factory copy on the test unit did) |
| ZLink can't start the AP | it is installed in `/data`, so `TETHER_PRIVILEGED` and `OVERRIDE_WIFI_CONFIG` aren't granted. Fix: install it as a privileged app with those permissions whitelisted ([Access](access.md), privileged apps) |
| Pairing stored no services | log: `uuid is null`; ZLink never opens the CarPlay channel |
| The AP is never started | the daemon logs `request_AP_info` again and again, ZLink never answers |

## 2. Watch a test

Bluetooth drops adb over Wi-Fi, and the iPhone hotspot your laptop may use goes away when the iPhone joins the unit's
Wi-Fi. Log on the unit and read it afterwards:

```sh
adb shell 'nohup logcat -v time -f /sdcard/carplay.log >/dev/null 2>&1 &'
# ... the test ...
adb pull /sdcard/carplay.log
grep -cE 'uuid-carplay matched|uuid is null|request_AP_info|Got AP name' carplay.log
```

| Seen in the log | The step that worked |
|---|---|
| `uuid-carplay matched` | 2: the CarPlay service was found |
| `request_AP_info` | 4: the daemon is waiting for the AP |
| `Got AP name` | 5: the AP is up; anything after that is Wi-Fi or the iPhone |

**Pairing tip:** on the test unit, a fresh pairing read the iPhone's services while the bond was still in progress
(`in bonding state, return busy`) and stored none. When the iPhone reconnected to an already paired unit, the services
were read and the CarPlay one matched. So: pair, then turn the iPhone's Bluetooth off and on, and only then look for
`uuid-carplay matched`.

## Where the test unit stopped

| | |
|---|---|
| ZLink | factory 4.0.7 (wanted activation), then 5.3.8 installed as a privileged app, activated |
| Bluetooth | `gocsdk` stopped, iPhone paired with Android's stack, Apple authentication OK |
| Reached | step 4: the CarPlay channel opened, the daemon asked for the AP, ZLink never answered or started the AP |
| Suspects | the licence features ZLink reports, a switch in ZLink that blocks starting the AP (its code mentions `allowEnableApAction`), the pairing problem above |

The daemon and ZLink 5.3.8's own library carry the same build commit, so a protocol mismatch between them is
unlikely. ZLink's Java code is packed (NetEase), so it can't be read with jadx as is.

Got wireless CarPlay working on a KSW unit? The steps, ZLink version and log lines would help everyone: add them in an
issue.
