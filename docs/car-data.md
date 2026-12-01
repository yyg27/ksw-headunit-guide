# Car data without OBD

KSW's CenterService (`com.wits.pms`) receives the car's state from the unit's MCU, which listens on the CAN bus, and
announces every change to its own apps. It also writes each announcement to the system log. So speed, rpm, the fuel
in the tank, doors, seat belt, handbrake, headlights and the A/C state can be read from logcat, with no OBD adapter
and no extra hardware.

## The log line

Tag `IPowerManagerAppService`, message `sendStatus Msg:` followed by JSON. The JSON has a `type` and a `jsonArg`,
which is itself JSON in a string:

```
I IPowerManagerAppService: sendStatus Msg: {"jsonArg":"{\"acc\":1,\"ccd\":0,\"dormant\":false,\"epb\":0,\"ill\":0,\"lastMode\":0,\"rlight\":0,\"screenSwitch\":2,\"topApp\":\"\"}","type":1}
```

| `type` | What `jsonArg` holds |
|---|---|
| 1 | System state: ignition, headlights, handbrake, sleep, reverse camera |
| 3 | Bluetooth phone: connected, in a call, playing music |
| 5 | Car data (`carData`), A/C (`acData`), media, EQ and more |

A line is written when a value changes, so a value that stays the same doesn't repeat. On a real drive with the test
car moving, the median gap between car data lines was 0.2 s, 90% came within 1.3 s, and the longest gap was 17 s
(steady cruising). An app should keep the last value of each field and not expect a fixed rate.

### Type 1, system state

| Field | Meaning |
|---|---|
| `acc` | Ignition: 1 on, 0 off |
| `ill` | Headlights (illumination line): 1 on |
| `epb` | Handbrake: 8 when on (it is that bit of the MCU byte), 0 off |
| `dormant` | KSW has put the unit to sleep |
| `ccd` | Reverse camera state |
| `screenSwitch`, `lastMode`, `topApp` | Launcher state |
| `rlight` | Not identified yet |

### Type 5, `carData`

| Field | Meaning | On the test car |
|---|---|---|
| `speed` | km/h | ✓ |
| `engineTurnS` | Engine rpm | ✓ |
| `oilSum` | Fuel in the tank, most likely litres (the name is a translation slip; still being checked against a fill-up) | ✓ |
| `airTemperature` | Outside temperature, °C | ✓ |
| `carDoor` | Doors, one bit per door | ✓ |
| `handbrake`, `safetyBelt` | true / false | ✓ |
| `signalLeft`, `signalRight`, `signalDouble` | Indicators, hazards | ✓ |
| `carGear` | Gear / selector | — |
| `mileage`, `oilWear` | Odometer, fuel consumption | always 0: the MCU doesn't send them for this car |

Which fields carry data depends on the car and on the CAN profile set in KSW's factory settings. On the test car
range and consumption aren't sent, so an app has to work them out from `oilSum` over time.

`acData` holds the climate panel: `AC_Switch`, `autoSwitch`, `leftTmp`, `rightTmp`, fan `speed`, `mode`, `sync`, and so on.

In the firmware, these fields are filled from MCU frames in `KswMcuListener` (CenterService); e.g. speed, rpm and
fuel come from one frame as big-endian 16-bit values.

## Reading it

From a computer, over adb:

```sh
adb logcat -v time -s IPowerManagerAppService:I | grep 'sendStatus'
```

In Python, the JSON is decoded twice because `jsonArg` is a string:

```python
import json, re

def parse(line):
    m = re.search(r'sendStatus Msg: (\{.*\})\s*$', line)
    if not m:
        return None
    outer = json.loads(m.group(1))
    return outer["type"], json.loads(outer["jsonArg"])

line = r'I IPowerManagerAppService: sendStatus Msg: {"jsonArg":"{\"acc\":1,\"ill\":1}","type":1}'
assert parse(line) == (1, {"acc": 1, "ill": 1})
```

From an app on the unit: reading other apps' log lines needs `android.permission.READ_LOGS`. It is a development
permission, so it can be granted once over adb:

```sh
adb shell pm grant <your.package> android.permission.READ_LOGS
```

Then run `logcat -s IPowerManagerAppService:I` from the app and parse its output. The community
[StandaloneDashboard](https://github.com/KswCarProject/StandaloneDashboard) app does exactly this.

## What it can't give you

Only what the MCU forwards: body and dashboard values. Nothing from inside the engine (boost, oil temperature,
fault codes, DPF). Those need the car's diagnostic port (OBD adapter, or ENET on BMWs).
