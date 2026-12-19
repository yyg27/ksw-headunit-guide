#!/usr/bin/env bash
# Builds card colour overlays: the ID6 home cards' red "selected/pressed" header repainted in other colours.
# The images come from the unit's own launcher every time (KSW's artwork stays out of git).
# For the BMW_EVO_ID6 UI (its id6_* card images). First run: IP=<unit-ip> overlay/cards/make.sh ... (pulls the launcher once)
# Usage: overlay/cards/make.sh --list                  # the 24 colours
#        overlay/cards/make.sh orange ice silver       # build these: overlay/card-<name>/out/KswTr-card-<name>.apk
#        CARPIC=car.png overlay/cards/make.sh photo orange   # "photo": the Car card shows your own car (317x297 png)
# With "photo" (or once overlay/card-photo exists) the colour overlays use your photo on the Car card too, since they
# also replace its selected/pressed images. Mind the number plate if you share the picture.
# All are in one overlay category, so only one is on at a time; none on = the original red.
# Each overlay carries its name in English and Turkish (its own string, values/ and values-tr/) and its colour as
# meta-data "color": theme-app reads its tiles from them, so the colours live only here.
# Install: overlay/install.sh <ip> card-orange card-ice ...   Switch: the theme app (theme-app/), or adb:
#   cmd overlay enable-exclusive --category com.yyg.ksw.card.orange
set -euo pipefail   # a failed overlay build must stop it, not hide behind "| tail -1"
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
APK=${APK:-$ROOT/cache/KswPLauncher.apk}               # the unit's launcher, pulled once
CARPIC=${CARPIC:-$ROOT/cache/car_card.png}               # the Car card picture, 317x297
# name|hex|Turkish label|English label (number = position in the preview image)
COLOURS='red|#ff2a1a|1 Kırmızı (orijinal)|Red (original)
orange|#ff6a13|2 BMW turuncusu|BMW orange
amber|#ffb000|3 Kehribar|Amber
champagne|#c8a964|4 Şampanya altını|Champagne gold
bordeaux|#9c1f30|5 Bordo|Bordeaux
mblue|#3fa9f5|6 M açık mavi|M light blue
estoril|#2160d0|7 Estoril mavisi|Estoril blue
ice|#8fc7ff|8 Buz mavisi|Ice blue
teal|#20c8c8|9 Turkuaz|Teal
amethyst|#7a5ce0|10 Ametist moru|Amethyst purple
emerald|#2eae72|11 Zümrüt yeşili|Emerald green
silver|#e8ecf0|12 Gümüş beyaz|Silver white
pink|#ff3d7f|13 Pembe|Pink
neonpink|#ff2fd0|14 Neon pembe|Neon pink
neonpurple|#b04cff|15 Neon mor|Neon purple
navy|#2b2d8c|16 Gece laciverti|Midnight navy
cyan|#00e5ff|17 Neon camgöbeği|Neon cyan
neongreen|#38f07a|18 Neon yeşil|Neon green
lime|#a6e22e|19 Limon yeşili|Lime green
khaki|#556b2f|20 Haki|Khaki
yellow|#ffe14d|21 Sarı|Yellow
copper|#c87533|22 Bakır|Copper
cognac|#8a5a3c|23 Konyak|Cognac
graphite|#6e7780|24 Grafit|Graphite'

[ "${1:-}" = --list ] && { echo "$COLOURS" | awk -F'|' '{printf "%-11s %s  %-26s %s\n", $1, $2, $3, $4}'; exit 0; }
[ $# -gt 0 ] || { echo "Name the colours to build (see --list)" >&2; exit 1; }
if [ ! -f "$APK" ]; then
  [ -n "${IP:-}" ] || { echo "Need the unit's launcher once: run with IP=<unit-ip>, or set APK=<path>" >&2; exit 1; }
  mkdir -p "$(dirname "$APK")"; adb connect "$IP:5555" >/dev/null
  adb -s "$IP:5555" pull "$(adb -s "$IP:5555" shell pm path com.wits.ksw | tr -d '\r' | sed 's/package://')" "$APK" >/dev/null || exit 1
fi

# in out hex: the red header's shape (its red channel) repainted in the colour. Only saturated pixels in the
# header strip (top 76 px) change; card art below keeps its own reds.
tint() {
  magick "$1" \
    \( -clone 0 -alpha off -channel R -separate +channel +level-colors "black,$3" \) \
    \( -clone 0 -alpha off -colorspace HSL -channel G -separate +channel -threshold 30% \
       -fill black -draw "rectangle 0,76 10000,10000" \) \
    \( -clone 1,2 -alpha off -compose copy_opacity -composite \) -delete 1,2 \
    -compose over -composite "$2"
}

src=$(mktemp -d); trap 'rm -rf "$src"' EXIT
unzip -q -o "$APK" 'res/drawable-mdpi-v4/id6_*_[fd].png' 'res/drawable-mdpi-v4/id6_car_n.png' -d "$src"   # unit is mdpi
I="$src/res/drawable-mdpi-v4"
n=$(ls "$I" | wc -l); [ "$n" -gt 20 ] || { echo "only $n card images found in $APK" >&2; exit 1; }

# Your car photo into the Car card's picture area (x 8, y 78, 317x297).
car_photo() {
  [ -f "$CARPIC" ] || { echo "\"photo\" needs CARPIC=<your 317x297 png>" >&2; exit 1; }
  for st in n f d; do magick "$I/id6_car_$st.png" "$CARPIC" -geometry +8+78 -compose over -composite "$I/id6_car_$st.png"; done
}
# Without "photo": reuse the car images built last time, so the CARPIC given then isn't needed again.
case " $* " in *" photo "*) car_photo ;; *) [ ! -d "$ROOT/overlay/card-photo" ] || cp "$ROOT"/overlay/card-photo/res/drawable-mdpi/id6_car_[nfd].png "$I/" ;; esac

for c in "$@"; do
  [ "$c" = red ] && { echo "red is the original: no overlay needed"; continue; }
  if [ "$c" = photo ]; then   # always on, below the colours (priority 15 < 20); not in the colour category
    d="$ROOT/overlay/card-photo"; rm -rf "$d"; mkdir -p "$d/res/drawable-mdpi"
    cat > "$d/AndroidManifest.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by overlay/cards/make.sh: the Car card shows your own car. -->
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.yyg.ksw.carphoto"
    android:versionCode="1" android:versionName="1.0">
    <overlay android:targetPackage="com.wits.ksw" android:priority="15" />
    <application android:hasCode="false" android:label="KSW car photo" />
</manifest>
EOF
    cp "$I"/id6_car_[nfd].png "$d/res/drawable-mdpi/"
    "$ROOT/overlay/build.sh" card-photo 2>/dev/null | tail -1
    continue
  fi
  hex=$(echo "$COLOURS" | awk -F'|' -v c="$c" '$1 == c {print $2}')
  tr=$(echo "$COLOURS" | awk -F'|' -v c="$c" '$1 == c {sub(/^[0-9]+ /, "", $3); print $3}')
  en=$(echo "$COLOURS" | awk -F'|' -v c="$c" '$1 == c {print $4}')
  [ -n "$hex" ] || { echo "unknown colour: $c (see --list)" >&2; exit 1; }
  d="$ROOT/overlay/card-$c"; rm -rf "$d"; mkdir -p "$d/res/drawable-mdpi"
  cat > "$d/AndroidManifest.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by overlay/cards/make.sh: ID6 card header in $c ($hex). -->
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.yyg.ksw.card.$c"
    android:versionCode="1" android:versionName="1.0">
    <overlay android:targetPackage="com.wits.ksw" android:category="com.yyg.ksw.card" android:priority="20" />
    <application android:hasCode="false" android:label="@string/ksw_card_colour_name">
        <meta-data android:name="color" android:value="$hex" />
    </application>
</manifest>
EOF
  # The name in its own string (unique, so it overlays nothing in the launcher); values-tr also lands in tr-rTR.
  mkdir -p "$d/res/values" "$d/res/values-tr"
  printf '<resources><string name="ksw_card_colour_name">%s</string></resources>\n' "$en" > "$d/res/values/strings.xml"
  printf '<resources><string name="ksw_card_colour_name">%s</string></resources>\n' "$tr" > "$d/res/values-tr/strings.xml"
  for f in "$I"/id6_*_[fd].png; do tint "$f" "$d/res/drawable-mdpi/$(basename "$f")" "$hex"; done
  "$ROOT/overlay/build.sh" "card-$c" 2>/dev/null | tail -1
done
