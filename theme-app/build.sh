#!/usr/bin/env bash
# Builds the card colour picker (theme-app/out/KswTheme.apk) without Gradle: javac -> d8 -> aapt2 -> sign.
# Needs javac (sudo pacman -S jdk-openjdk), an Android platform jar, d8/aapt2/zipalign/apksigner (build-tools).
# Install: theme-app/install.sh <unit-ip>   (privileged system app, one reboot)
set -eu
cd "$(dirname "$0")"
JAR=${JAR:-$(ls -d "$HOME"/Android/Sdk/platforms/android-*/android.jar /opt/android-sdk/platforms/android-*/android.jar /usr/lib/android-sdk/platforms/android-*/android.jar 2>/dev/null | tail -1)}
KS=${KS:-$HOME/.config/ksw-overlay/overlay.jks}                  # same key as the overlays, kept out of the repo
command -v javac >/dev/null || { echo "javac missing: sudo pacman -S --needed jdk-openjdk" >&2; exit 1; }
[ -f "$JAR" ] || { echo "No Android platform jar (android.jar); set JAR=" >&2; exit 1; }
[ -f "$KS" ] || { echo "No signing key $KS: run overlay/build.sh once, it creates it" >&2; exit 1; }

rm -rf out && mkdir -p out/classes out/dex out/gen
aapt2 compile --dir res -o out/res.zip                            # English in values/, Turkish in values-tr/
aapt2 link -o out/unsigned.apk --manifest AndroidManifest.xml -I "$JAR" out/res.zip --java out/gen
# The unit enforces the privapp whitelist: a requested privileged permission missing from it is a boot loop.
# Strict on purpose: every requested permission must be listed (listing a normal one is harmless).
missing=$(aapt2 dump permissions out/unsigned.apk | sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p" |
  while read -r p; do grep -q "\"$p\"" privapp-permissions-ksw-theme.xml || echo "$p"; done)
[ -z "$missing" ] || { echo "Not in privapp-permissions-ksw-theme.xml (the unit would boot-loop): $missing" >&2; exit 1; }
javac --release 11 -classpath "$JAR" -d out/classes $(find src out/gen -name '*.java')
javac --release 11 -classpath out/classes -d out/test test/com/yyg/ksw/theme/OverlayListTest.java   # plain Java, runs here
java -cp out/classes:out/test com.yyg.ksw.theme.OverlayListTest
d8 --min-api 29 --lib "$JAR" --output out/dex $(find out/classes -name '*.class')
jar uf0 out/unsigned.apk -C out/dex classes.dex   # jar ships with the JDK; 0 = stored, like zip would add it
zipalign -f -p 4 out/unsigned.apk out/aligned.apk
apksigner sign --ks "$KS" --ks-pass pass:android --ks-key-alias overlay --out out/KswTheme.apk out/aligned.apk 2>/dev/null
apksigner verify out/KswTheme.apk 2>/dev/null
echo "built: $(pwd)/out/KswTheme.apk ($(du -h out/KswTheme.apk | cut -f1))"
