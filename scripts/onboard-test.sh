#!/usr/bin/env bash
# The onboarding tests (godot/tests/onboard): the introduction, the stage cards, the tours, Help and what is remembered, with real touch events at phone window sizes
# (2400x1080 and 1080x2400 at 2 px per logical px, with a notch and a gesture bar) and on a desktop window.
# The first phone that ran the cards is one of the windows (2424x1080, 2 px per logical px, root at (76,6) 1122x526): Next, Back and Skip are tapped there with the
# focus taken from them every frame, by a second finger while a thumb rests, without the finger's mouse copy, and by a mouse; a HUD key the same way (ui/eq_tap.gd).
# They run WITHOUT core: the game's ui and look2 folders and the kit's BmSave are copied into a scratch project next to the stubs of tests/touch, and the HUD the tours
# point at is a stand-in with the real node names. They prove the cards, not the real HUD under them: that needs the game (core) or a device.
# Usage: scripts/onboard-test.sh [out-dir]      (GODOT=godot; SHOTS=1 under a display, e.g. xvfb-run -a, also writes pictures)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
OUT="${1:-build/onboard-test}"
rm -rf "$OUT"; mkdir -p "$OUT/proj/addons/blackmetal"
cp godot/tests/onboard/project.godot godot/tests/onboard/onboard_test.gd "$OUT/proj/"
cp godot/tests/touch/stubs/*.gd "$OUT/proj/"
cp godot/addons/blackmetal/bm_save.gd "$OUT/proj/addons/blackmetal/"
for d in ui look2; do cp -r "godot/$d" "$OUT/proj/"; done
find "$OUT/proj" -name "*.uid" -delete
ARGS=(--headless)
if [ "${SHOTS:-}" = "1" ]; then ARGS=(); fi
"$GODOT" "${ARGS[@]}" --path "$OUT/proj" --import >"$OUT/import.log" 2>&1 || true
"$GODOT" "${ARGS[@]}" --path "$OUT/proj" -s onboard_test.gd -- "$(cd "$OUT" && pwd)" 2>&1 | tee "$OUT/run.log"
grep -q "^ONBOARD-TEST OK" "$OUT/run.log"
! grep -qE "SCRIPT ERROR|Parse Error" "$OUT/run.log"
