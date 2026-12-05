# Handover, round 3 of the finish pass (2026-12-05, Ingrid)

Branch v0.14. Brief: hall look (benchmark L01 to 7, then roll out), camera-in-geometry flow, bugs, hand play, sweep 6. No release.

## Benchmark L01 (independent art director, shown only L14-open and the L01 frames)
| Attempt | Commit | Open | Mid | Result | Job | What changed |
|---|---|---|---|---|---|---|
| 1 | 3783733 | 5.5 | 6.5 | 6.0 | 6.0 | dark hall, warm lamp per unit, haze, contact shadows, nameplate/manway/gauge/status lamp, eye-level hero camera, result pull-back |
| 2 | 833e5da | 5.5 | 6.5 | 6.5 | 6.0 | pipes into nozzles, cool counter-light, back clutter; glass result card (printout.gd); lamp-lit table |
| 3 | 72290a3 + 37bfcda/a4aaa44 | 5.5 | 7.0 | 6.5 | 6.0 | process-order pipes, eye 1.5 m, roof clamp y<=14.7; table paper/brass/sepia ghosts; bar text 18 px, plain headline |
| 4 | af6f55f + 78d5832 | 6.0 | 7.0 | 6.5 | 6.5 | inked line-art ghosts, teal next slot under a lamp pool; Mara's note folded, hint hidden over card |
| 5 | 24b26ab (UI) + 72945d8 (table) | not scored | | | | CALL IT hero figure, PASS/FAIL chips, tray numbers 18 px; table: one fading lamp pool, 1 m grid, dashed pencil pipe runs, pinned pages, warm parts, warm hall behind |
Frames: /tmp/claude-1000/s/477787094828/scratchpad/bench/a1..a4h, a5 (scratchpad, not in repo). Decisions in docs/DECISIONS.md (eye-level rule; blockers after two attempts).

Not at 7. Mid reached 7.0 (attempts 3 and 4). What blocks the job: the open frame (drafting table): half the frame empty board, model-kit look, lighting not of the hall; zoom capped at 0.94 of the free frame by pad_build_flow (D-pad walk must reach the L01 reactor inlet) and 0.9 on checklist jobs by build_guide_flow (L25 port under the checklist); 35 deg pitch kept because a lower lens made units hide each other and picks hit the wrong unit (L25). Result: hierarchy (now addressed in 24b26ab, not re-scored).
My call, not yet written in DECISIONS: if attempt 5 is not 7, roll out anyway (the hall frame itself scores 7) and keep the table as the named blocker.

## Last commits
- 72945d8 (table, attempt 5, Opus helper; committed after this file was drafted): flows pass after the last edit: look_place 57, build_guide 254, pad_build 270, fix9b 37, cam_clear 632 (scratchpad/a5flows). GPU on L01 open: GL 3.40 ms, low 8.00 ms (within budget). Shots scratchpad/bench/a5. Not scored. Frame fill still not done: a near-square view (yaw -10) fills the frame and passes L01, but pad_build_flow fails on L10 (D-pad walk from the compressor plate lands on the tank). Fix: pad focus in godot/ui must stay inside an open plate, then change the yaw constant in holo_table.gd.
- 24b26ab (UI, Sonnet helper): complete; pushed with this handover. Its flows pass except phone_flow (see below). Both 24b26ab and 72945d8 pushed with this file.

## Roll-out state
The look is shared code (gen_world.gd, lab_world.gd, plant_world.gd, holo_table.gd, printout.gd), so every hall job already renders with it. Verified by shot only on L01 (open/mid/result), L10 mid, L10/L25/LIB_STYRENE open. No per-job sweep yet. L14 (FlaskLab) unchanged.
Performance (Radeon iGPU 1280x800, GPU ms): L01 mid GL compat 12.0 (before 12.7-13.3), low tier 25.3 (before 27-28); L01 open GL 3.4-4.05 (budget 4.85), low 9.5 (budget 14.33). Low tier drops unit spots except the hero, cold fills and back clutter. Phone tier not checked.

## Flows known red on head
- look_cam_flow (0f4d9bd, new eye-level rule, fails first as intended): L10 eye 0.96 m (band 1.4-1.9); "plant" preset with no plant puts the eye at 11.5 m (L22, L10; gen_world.gd set_camera fallback); LIB_STYRENE result barely moves from mid (15.9 -> 16.0). Fix in gen_world.gd.
- table_stable_flow: L28 two tags over pipes; fails with attempt 4's files reverted too, so from attempt 3 or earlier (pipe routing or tag lens). Not bisected.
- phone_flow: "settings (button): a drag that starts on a button scrolls the list". Suspect the core settings-pad patch (follow_focus); not bisected.
- Full suite not run this round. Last full green: 70578d1 (2652 / 102 of 102).

## cam_clear_flow (1ee1564, 17f9a60)
632 checks: eye not inside any solid, <=15 % of a 32x18 ray grid hits a solid within 1 m, eye inside the hall box. Failed first at 61e2317 on L38, LIB_DME, LIB_PROPYLENE results. Caught 4 on head (L38 and Career open/mid above the truss); fixed by the roof clamp in 72290a3; passes now. Gap: no box-check for L14's own room; boxes not triangles.

## Bugs
- 55 fixed (668332a, bug55_flow failed first). 143 fixed: core branch settings-pad-1205 (dc1a221, pushed, not merged to core main); EQUILIBRIUM points at it (a5fc980); pad_settings_flow failed first. Other games not moved; core-requests.md line pushed.
- 144: dropdown themed (pad_settings_flow); hint bar overlap and fade-in clip still open (needs shots).
- 150, 162, 175 closed "not reproduced" with checks that pass on head (did not fail first; helper did not look at the screenshots). 155 closed as by design (career_stable_flow 111). Re-check all four by hand play on the spots in their rows before trusting.
- 180: L00 coach text fixed (f21_truth test failed first). Open: L00 Retry camera on flare/sky (lab_world.gd), propylene guide holograms and pipes through equipment (lib_dressing.gd/gen_world.gd), L14 label/clamp items.
- Lows: 87 closed; 176 L12 wording and L38 goal line fixed (bug176_flow, bug176_l38 test). 56, 152, 158, 163, 173: GUI parts open (need a GUI session); see each row in BUGS.md.

## Not done
Roll-out sweep; hand play L07, L10, L25, L38 by mouse on the GPU; Career years 3-5; Cute mode off spot check; sweep 6 and contact sheets in docs/look2/audit-1129/sweep6/; make test + all flows + make run SAVE=fresh; PLAY-THIS, CRITIQUE-0.14, CHANGELOG draft; phone (no device seen).

## Traps
- The GPU desk and sweep-shot.sh share /tmp/cb-gpu-display.lock: no GPU hand play while a graphics helper shoots.
- Helpers in one worktree: give disjoint files; a mid-edit gen_world.gd/lab_world.gd breaks other helpers' flows (parse errors), rerun before believing a red.
- Ask helpers to look at the screenshot in a bug row before closing as "not reproduced"; they otherwise skip it.
- Trailer: the brief asks for "Claude Fable 5.2"; the graphics helper kept the harness line "Claude Opus 5.5" (the model that did the work). Commits from 833e5da on carry the Opus line; 3783733 was amended to Fable. Manager to rule.
- Art director scoring: fresh agent, only the reference + the 3 frames, re-shoot at head first (UI and scene land in different commits).
- cam_clear_flow ~330 s (Career 203 s); layout_flow ~95k checks, slow.
