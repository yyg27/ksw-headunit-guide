# Home screen cards: colours and pictures

KSW's BMW styles show the home screen as a row of cards. Only some styles have a built-in colour choice (on the test
firmware: `ALS_ID7_UI` and `BMW_ID8_UI`, skins blue / yellow / red). For the others, the cards' images can be
replaced with an overlay, the same way as [the translations](translations.md).

## 1. Find your style's card images

```sh
adb shell wm density                                  # 160 = mdpi; the launcher picks images for this density
adb pull $(adb shell pm path com.wits.ksw | sed 's/package://') launcher.apk
unzip -l launcher.apk | grep -E 'drawable-.*dpi.*/id6_' | head   # use your style's prefix: id6_, id7_, ...
```

On the test unit (ID6 style, 1280x480, mdpi) every card has three images in `res/drawable-mdpi-v4/`:

| File | State |
|---|---|
| `id6_<card>_n.png` | normal |
| `id6_<card>_f.png` | selected (focused by the iDrive knob) |
| `id6_<card>_d.png` | pressed |

Each is 334x416; the red header of the selected/pressed card is the **top 76 px**. Your style's names, sizes and
header height may differ: open a few images and measure before you paint.

## 2. Repaint and pack

For the ID6 style, `overlay/cards/make.sh` does sections 2-4: 24 ready colours (`--list`), one overlay each, all in one
category; `photo` with `CARPIC=<317x297 png>` puts your car on the Car card. Install with
`overlay/install.sh <ip> card-<name> ...`. The steps behind it:

Change only what you mean to: on the test unit the header's red was swapped for the new colour, keeping its shading,
and the card art below the header kept its own reds. One way, with ImageMagick:

```sh
# in.png out.png #rrggbb: recolour saturated pixels in the top 76 px, keep their light and dark
magick in.png \
  \( -clone 0 -alpha off -channel R -separate +channel +level-colors "black,#3fa9f5" \) \
  \( -clone 0 -alpha off -colorspace HSL -channel G -separate +channel -threshold 30% \
     -fill black -draw "rectangle 0,76 10000,10000" \) \
  \( -clone 1,2 -alpha off -compose copy_opacity -composite \) -delete 1,2 \
  -compose over -composite out.png
```

Put the results in the overlay's `res/drawable-mdpi/` (same file names) and build and install it as in
[Translations](translations.md) section 2-3. Don't share packs that contain KSW's own artwork.

## 3. Several colours, one at a time

Give each colour overlay the same **category** in its manifest:

```xml
<overlay android:targetPackage="com.wits.ksw" android:category="your.name.card" android:priority="20" />
```

Then switching is one command, which turns that one on and the others in the category off:

```sh
adb shell cmd overlay enable-exclusive --category your.name.card.blue
adb shell am force-stop com.wits.ksw         # the launcher redraws with the new images
```

All off = the original. An app can do the same switch if it is a privileged app with `CHANGE_OVERLAY_PACKAGES`
([Access](access.md), privileged apps). It should work with the iDrive knob, not only touch: every tile focusable, a
clear focus frame. This guide's `theme-app/` ("Home Theme") is such an app: it lists the colour overlays installed
in the category and switches with the knob or touch (`theme-app/build.sh`, `theme-app/install.sh <ip>`).

## 4. Your own car on the Car card

The Car card's picture area on the test unit is at x 8, y 78, 317x297 in each `id6_car_*` image. Paste your picture
there in all three states and pack them in their own overlay with a lower priority (e.g. 15) than the colours, so a
colour overlay doesn't hide it. If the colour overlays also replace `id6_car_*`, build them with your picture too.
Mind the number plate if you share it.

## Checked so far

| Firmware / style | Images | Header | Built-in colour choice |
|---|---|---|---|
| `Ksw-Q-Userdebug_OS_v2.8.3`, `BMW_EVO_ID6` | `drawable-mdpi-v4/id6_*_{n,f,d}.png`, 334x416 | top 76 px | no |
