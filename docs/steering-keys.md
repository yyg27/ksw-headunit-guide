# Steering wheel buttons, the iDrive knob and the voice button

KSW units get the car's buttons from the CAN bus through their MCU, not from an Android input device. So
`adb shell getevent` usually shows **nothing** when you press them, and that is not a fault. This page shows how to see
what your buttons send, what KSW does with each, and how your own app can react to the voice button.

## How a button press travels

1. The car sends the press on CAN; the unit's MCU turns it into a key message.
2. KSW's CenterService (`com.wits.pms`) logs it as
   `KswMcuListener: --Mcu toString-----[ cmdType:A1 - data:17-<key>-<01 down | 00 up> ]`.
3. CenterService then either **injects a normal Android key event** (apps get it like a keyboard key) or **handles the
   key itself** (opens an app, sends a broadcast) and Android never sees a key.

## 1. Record what your buttons send

```sh
tools/capture-keys.sh <unit-ip> 90     # press each button once, slowly, in an order you write down
```

It prints how many raw input events came in (expect 0), the MCU key codes it saw (`17-<key>-01`), and the Android key
codes or KSW actions that followed. Everything goes to `backups/keys_<date>/`. By hand:

```sh
adb logcat -v time | grep -E 'cmdType:A1|handleKeyEvent|TxzMessage'
```

On the test unit (BMW F30, NBT EVO iDrive, `BMW_EVO_ID6` UI) this is what came out. Other cars and MCU firmwares may
use other codes: record yours.

| Control | MCU key | What the app on screen gets |
|---|---|---|
| iDrive knob turn right / left | `06` / `07` | `KEYCODE_DPAD_DOWN` (20) / `DPAD_UP` (19), repeated on a fast turn |
| Knob press | `05` | `KEYCODE_ENTER` (66) |
| Knob push left / right | `03` / `04` | `DPAD_LEFT` (21) / `DPAD_RIGHT` (22) (the F30 knob has no up/down push) |
| BACK | `0C` | `KEYCODE_BACK` (4) |
| MENU | `08` | `KEYCODE_HOME` (3); KSW keeps it. Held down, it switches between the car's own iDrive screen and Android |
| Skip rocker back / forward, press | `17` / `18`, `19` | `MEDIA_PREVIOUS` (88) / `MEDIA_NEXT` (87), `MEDIA_PLAY_PAUSE` (85) |
| Voice button, short press | `14` | no key: KSW sends a broadcast (section 2) |
| Voice button, long press | `0E` (repeats about once a second while held) | no key: KSW opens the navigation app |
| Phone | `11` | KSW switches to the car's own phone screen |
| Volume | none | never reaches the unit: the car's own amplifier handles it |

So an app made for the unit should work with DPAD up/down/left/right, ENTER and BACK, with focus visible on screen:
that is all the knob gives it.

## 2. The voice button

Factory settings → **Voice Key Selection** (`Voice_key` in Android's system settings) decides what KSW does with it.
The menu labels on the test unit:

| `Voice_key` | Label |
|---|---|
| 0 | Not used |
| 1 | Short press does nothing, long press opens NAVI |
| 2 | Short press opens Voice Command, long press opens NAVI |
| 3 | Short press opens NAVI, long press does nothing |
| 4 | HiCar voice function key |

Changing the value with `settings put system Voice_key ...` did nothing on the test unit: change it in the factory menu.

```sh
adb shell 'settings get system Voice_key; settings get system NaviApp'
```

- **Long press** → KSW opens the app in `NaviApp` (Google Maps on the test unit). That is why "the voice button
  opens Maps": it was held a little too long.
- **Short press** ("Voice Command") → KSW sends a broadcast meant for its own voice app, TXZ (`com.txznet.txz`):
  action `com.txznet.adapter.recv`, string extra `action` = `txz.window.open`. If TXZ is missing, disabled (it is on
  most cleanup lists, see [Cleanup](cleanup.md)) or doesn't work on your firmware, nothing visible happens: on the
  test unit it had been disabled. Check: `adb logcat | grep TxzMessage` shows
  `keyType: 2400 - action: txz.window.open` on each short press.

Making it the Android assistant doesn't help: the button never reaches Android as a key, so no assistant is called.

### Reacting to the short press in your own app

The broadcast is not protected, so any app can receive it. Android 8+ doesn't deliver such implicit broadcasts to
receivers declared in the manifest, so register it at runtime, in something that keeps running (a foreground service,
or your `VoiceInteractionService` if your app is the assistant):

```kotlin
private val voiceButton = object : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.getStringExtra("action") == "txz.window.open") { /* open your voice screen */ }
    }
}
// in onCreate / onReady:
registerReceiver(voiceButton, IntentFilter("com.txznet.adapter.recv"))
```

Status on the test unit: the broadcast is confirmed in the log; an app reacting to it is written but not yet tried in
the car.
