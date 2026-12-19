---
name: Add your unit
about: Results from your unit for a page's "checked so far" table, even when they differ
title: "[unit] <firmware> on <car>"
labels: unit-report
---

**Car** (model, year, factory screen):

**Firmware** (`adb shell getprop ro.build.display.id`):

**SoC / Android** (`adb shell getprop ro.board.platform; adb shell getprop ro.build.version.release`):

**UI style** (ID5, ID6, ID7, NTG..., from KSW settings):

**Page(s)** you checked:

**What you found** (what worked, what differed from the page):

**Check output**: attach the file `tools/guide-check.sh <ip>` saves in `backups/`, or paste the commands' output.
Before posting, remove anything personal: Wi-Fi names, phone names and MAC addresses, your number plate in photos.
