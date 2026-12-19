#!/usr/bin/env bash
# Builds mfi-probe for the unit (arm64, Android 10+) with the Android NDK.
set -eu
cd "$(dirname "$0")"
NDK=${NDK:-$(ls -d "$HOME"/Android/Sdk/ndk/* 2>/dev/null | sort -V | tail -1)}
[ -d "$NDK" ] || { echo "No NDK found: set NDK=<path to the Android NDK>" >&2; exit 1; }
"$NDK"/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android29-clang -O2 -Wall -o mfi-probe mfi-probe.c
echo "built: $(pwd)/mfi-probe"
