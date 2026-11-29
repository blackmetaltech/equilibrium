#!/usr/bin/env bash
# Build the Android native libraries (core/android/build-native.sh), then link libcbnode.so again with 16 KB ELF segment alignment (Android 15+ on 16 KB page devices; Play
# requires it for new targets). libcbnode is ours, so this is cheap. libnode.so is nodejs-mobile's prebuilt and is NOT 16 KB aligned: see docs/look2/audit-1129/PHONE.md
# ("16 KB page size") for what it takes to rebuild it (the upstream fix is a link flag, LDFLAGS=-Wl,-z,max-page-size=16384, in the build workflow; no release carries it yet).
set -euo pipefail
cd "$(dirname "$0")/.."
core/android/build-native.sh "$PWD"
SDK=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/opt/android-sdk}}
NDK=${ANDROID_NDK_ROOT:-$(ls -d "$SDK"/ndk/* | sort -V | tail -1)}
TC=$NDK/toolchains/llvm/prebuilt/linux-x86_64
CACHE=${CB_CACHE:-$HOME/.cache/cobanana}/nodejs-mobile
for v in debug release; do
  out=godot/android/build/libs/$v/arm64-v8a
  "$TC/bin/aarch64-linux-android30-clang++" -std=c++17 -shared -fPIC -O2 -I"$CACHE/include/node" core/android/native/cbnode.cpp \
    -L"$CACHE/bin/arm64-v8a" -lnode -llog -static-libstdc++ -Wl,-z,max-page-size=16384 -o "$out/libcbnode.so"
  # report the segment alignment of every library the package carries
  for so in "$out"/*.so; do printf '%s  LOAD align %s\n' "$(basename "$so")" "$(readelf -lW "$so" | awk '/LOAD/ {print $NF}' | sort -u | tr '\n' ' ')"; done
done
