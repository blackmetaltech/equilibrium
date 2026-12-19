#!/usr/bin/env bash
# The touch tests (godot/tests/touch): fingers on the plot camera, the hall and flask-lab cameras and wheels, the knob, the camera buttons and the list scroller, as real InputEventScreenTouch /
# InputEventScreenDrag events through the engine's own input path (emulated mouse included), at phone window sizes.
# They run WITHOUT core: the game files under test are copied into a scratch project next to small stubs of the core classes they name.
# Usage: scripts/touch-test.sh [out-dir]      (GODOT=godot; SHOTS=1 under a display, e.g. xvfb-run -a, also writes pictures)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
OUT="${1:-build/touch-test}"
rm -rf "$OUT"; mkdir -p "$OUT/proj"
cp godot/tests/touch/project.godot godot/tests/touch/touch_test.gd "$OUT/proj/"
cp godot/tests/touch/stubs/*.gd "$OUT/proj/"
# the game files under test and what they load: the ui, world, look2 and audio folders as they are (no tests, no addons, no main.gd)
for d in ui world look2 audio; do cp -r "godot/$d" "$OUT/proj/"; done
find "$OUT/proj" -name "*.uid" -delete
ARGS=(--headless)
if [ "${SHOTS:-}" = "1" ]; then ARGS=(); fi
"$GODOT" "${ARGS[@]}" --path "$OUT/proj" --import >"$OUT/import.log" 2>&1 || true
"$GODOT" "${ARGS[@]}" --path "$OUT/proj" -s touch_test.gd -- "$(cd "$OUT" && pwd)" 2>&1 | tee "$OUT/run.log"
grep -q "^TOUCH-TEST OK" "$OUT/run.log"
! grep -qE "SCRIPT ERROR|Parse Error" "$OUT/run.log"
