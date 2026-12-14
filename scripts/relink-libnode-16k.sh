#!/usr/bin/env bash
# Rebuild nodejs-mobile's libnode.so with 16 KB ELF segment alignment (Android 15+ on 16 KB page devices; Google Play requires it for new targets).
# Run it on a build machine with the Android NDK, not in CI or a cloud session: about 90-150 minutes on 12 cores and 15 GB of disk. It was written from the notes in
# docs/look2/audit-1129/PHONE.md ("16 KB page alignment", bug 119) and has not been run: the first real run is the test. Read docs/MOBILE.md first.
#
# Why this and not patchelf: the prebuilt libnode.so (v18.20.4, 62 MB) has LOAD align 0x1000 and segment offsets that are not congruent to their addresses modulo 16 KB, so
# `patchelf --page-size` changes nothing: the library has to be linked again. Upstream fixed it in November 2025 (nodejs-mobile PR 154: LDFLAGS=-Wl,-z,max-page-size=16384 for
# tools/android_build.sh) but has published no release since v18.20.4 (issues 155 and 161), and its CI artifacts have expired.
#
# usage: scripts/relink-libnode-16k.sh [--x86_64] [--ref v18.20.4|main]     (env: ANDROID_NDK_ROOT or ANDROID_HOME, CB_CACHE, NODE_MOBILE_SRC, JOBS)
#   --x86_64   also build the emulator library (out_android/x86_64, installed to the x86_64 cache folder)
#   --ref      the nodejs-mobile tag or branch (default v18.20.4: the version the game's bridge.mjs was tested on; 'main' carries the flag already but is a newer Node)
# result: $CB_CACHE/nodejs-mobile/bin/arm64-v8a/libnode.so (the old one kept beside it as libnode.so.1000-aligned) and .../include/node. The script does not relink libcbnode or
#   export: it prints those commands at the end (scripts/build-android-native.sh reports every library's LOAD align).
set -euo pipefail
ARCHS=(arm64); REF=v18.20.4
while [ $# -gt 0 ]; do case "$1" in --x86_64) ARCHS+=(x86_64);; --ref) REF=$2; shift;; -h|--help) sed -n 2,15p "$0"; exit 0;; *) echo "unknown argument $1" >&2; exit 2;; esac; shift; done

SDK=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/opt/android-sdk}}
NDK=${ANDROID_NDK_ROOT:-$(ls -d "$SDK"/ndk/* 2>/dev/null | sort -V | tail -1)}
[ -d "${NDK:-/nonexistent}" ] || { echo "no Android NDK: set ANDROID_NDK_ROOT (r25 to r27; r27 is the newest the notes name)" >&2; exit 1; }
CACHE=${CB_CACHE:-$HOME/.cache/cobanana}/nodejs-mobile
SRC=${NODE_MOBILE_SRC:-$HOME/.cache/cobanana/nodejs-mobile-src}
JOBS=${JOBS:-$(nproc)}
for t in git python3 make readelf; do command -v "$t" >/dev/null || { echo "missing tool: $t" >&2; exit 1; }; done
avail_gb=$(df -Pk "$(dirname "$SRC")" | awk 'NR==2 {print int($4/1048576)}')
[ "$avail_gb" -ge 15 ] || { echo "only $avail_gb GB free in $(dirname "$SRC"); the build needs about 15" >&2; exit 1; }

# 1. the source, with submodules (deps/ is large: this is most of the 15 GB)
if [ ! -d "$SRC/.git" ]; then git clone --recurse-submodules https://github.com/nodejs-mobile/nodejs-mobile "$SRC"; fi
git -C "$SRC" fetch --tags --force
git -C "$SRC" checkout "$REF"
git -C "$SRC" submodule update --init --recursive

# 2. build with 16 KB pages: the flag is the whole fix (tools/android_build.sh <ndk> <min api> <arch>)
export LDFLAGS='-Wl,-z,max-page-size=16384'
cd "$SRC"
for a in "${ARCHS[@]}"; do
  ./tools/android_build.sh "$NDK" 30 "$a"
done

# 3. install next to the cache the game's build reads (core/android/build-native.sh and scripts/build-android-native.sh)
install_arch() {  # <out_android folder> <abi folder>
  local lib="$SRC/out_android/$1/libnode.so" dest="$CACHE/bin/$2"
  [ -f "$lib" ] || { echo "no $lib: the build did not produce it" >&2; return 1; }
  local al; al=$(readelf -lW "$lib" | awk '/LOAD/ {print $NF}' | sort -u | tr '\n' ' ')
  echo "$1 libnode.so LOAD align: $al"
  case "$al" in *0x4000*) ;; *) echo "FAIL: not 16 KB aligned ($al): was LDFLAGS lost? (tools/android_build.sh may reset it: add the flag to its link step)" >&2; return 1;; esac
  case "$al" in *0x1000*) echo "FAIL: some segment is still 4 KB aligned" >&2; return 1;; esac
  mkdir -p "$dest"; [ -f "$dest/libnode.so" ] && [ ! -f "$dest/libnode.so.1000-aligned" ] && cp "$dest/libnode.so" "$dest/libnode.so.1000-aligned"
  cp "$lib" "$dest/libnode.so"
}
install_arch arm64 arm64-v8a
for a in "${ARCHS[@]}"; do [ "$a" = x86_64 ] && install_arch x86_64 x86_64; done
mkdir -p "$CACHE/include"; rm -rf "$CACHE/include/node"; cp -r "$SRC/out_android/include/node" "$CACHE/include/node" 2>/dev/null || cp -r "$SRC/src" "$CACHE/include/node-src-fallback"
[ -d "$CACHE/include/node" ] || echo "WARNING: include/node not found in out_android: copy the headers the build produced (node.h, v8.h, uv.h ...) to $CACHE/include/node by hand"

cat <<MSG

libnode.so is in $CACHE/bin. Now, on the build machine:
  scripts/build-android-native.sh            # relinks libcbnode.so against it and prints every library's LOAD align (all must read 0x4000)
  godot --headless --path godot --export-release Android ../build/android/EQUILIBRIUM.aab     # or --export-debug ... .apk
  zipalign -c -P 16 -v 4 <the package>       # every .so stored and 16 KB aligned
  (adb install, run once on a device: the Play 16 KB compatibility box must be gone; check the engine query and a Methanol Loop job still run: a new libnode is a new binary)
MSG
