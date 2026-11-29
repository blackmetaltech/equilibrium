# Bug ledger, hand-over pass 2026-11-29 (branch v0.14)

Severity: high = wrong result, crash, blocked progress, unreadable or covered subject, text over text; medium = a visible glitch or misleading state with a way round; low = polish.
No allow-lists: an overlap or glitch is fixed or stays open here.

| # | Sev | Where | What | Evidence | Status |
|---|---|---|---|---|---|
| 1 | medium | Title menu | "Chapter 3 · The Wall (new look)" still offered from the title (every chapter is the new look now); it opens L10 | ui/title_screen.gd:37, eq_strings TITLE_NEWLOOK | open (replaced by the Chemical library entry) |
| 2 | low | Hall store | Barrel_01 carried an explosive pictogram | model texture | fixed acab3a4 (barrel_03) |
| 3 | medium | layout_flow | Career incident card (743-812) and L14 opening view (86/98) check counts vary between runs of one commit: the flow samples them before they settle | LAYOUT-FLOOR.md | open |
| 4 | medium | Board levels (L35 seen) | Hero camera looks into the dark end-wall corner from high; the worksheet covers the top right half | build shot l35a | open |
| 5 | medium | Board levels ch8-10, Career at 1280x800 | The worksheet covers about 63 % of the window (L35); at 1920x1080 about 42 %; the Career board is a wall of text | shots L35 1280/1920, Career 1920 | open (drawer diet) |
| 6 | medium | Career board | ALL-CAPS keys and chips (ADVANCE 1 MONTH, CHOOSE A, CONTINUE, GO TO THE PLANT), owner concern A | Career shot | fixed 30b8e2f (Career keys and chips, rack tape, key switch, notebook heads, recorder legends, locale key names in sentence case; printout paper headings and in-world engraved plates kept as is) |
| 7 | high | Library stages | LIB_ETHYL_ACETATE and LIB_STYRENE opened in the classic isometric look | audit shot LIB_STYRENE-mid (before) | fixed (look2.gd) |
| 8 | low | Library | Two-digit subscripts (C8H10) show a gap in the equation line (font fallback for the subscript digits) | shot lib3 | open |
| 9 | medium | Library stage card and notebook | The briefing card read "IB_ETHYL_ACETATE · Ethyl Acetate" (the job-number helper strips an L) and the notebook tab "NOTEBOOK 101" | desk hand play 1280x800, shot e/t5 | fixed (no number on library stages) |
| 10 | low | Library stage briefing sketch | The plant sketch on the ethyl acetate card draws two reactors and two feeds side by side; the stage has one reactor | desk shot e/t5 | open |
| 11 | low | fix29_flow | Failed once in the full suite (JOBS=2) on 'a stopped engine answers with nothing and no error'; passes alone twice: load-sensitive | build/flows/fix29_flow.log | open (watch) |
| 12 | medium | Hall hero camera | One L22 plant shot of several identical runs came out with the camera at about 8-10 degrees instead of 25-30 (Kofi, round 2); cause not found (timing at SHOT_AT=14 or a framing race) | kofi2 shots | open |
| 13 | medium | L08 | The stack stands in the left foreground and fills the frame height; the engine layout puts it in front of the heater and no camera angle clears it | kofi2/b_l08.png | open |
| 14 | low | Low tier | L22 on the iGPU (compatibility) frames with a much shallower camera than Forward+; renders without script errors | Kofi round 2 | open |
| 15 | high | Board levels at 3840x2160 (L35 seen) | At 4K the hall draws a different look: striped vessels, fat pipes, a grid floor and large 3D name tags (R-101, D-103, RECYCLE LOOP) over the plant; 1920x1080 and 2560x1440 of the same moment are the normal hall. Repeatable (two runs, shot at 14 s and 26 s) | scratchpad audit/L35-mid-3840x2160.png vs L35-mid-2560x1440.png | fixed c91583d (root cause: window resize re-ran show_screen, which un-blocked the classic world; PlantWorld.hold keeps it hidden; hall_resize_flow) |
| 16 | high | Result card, all jobs | The end-of-run printout filled the middle 40 % and dimmed the hall to near black, hiding the plant | art audit | fixed 0878e50 (docked right, 35 % at 1920, dim 0.16, camera frames the hero left of it; L00/L14 HUD card too) |
| 17 | medium | L15-L17 | Five floating degree-C readouts beside the reactor (text on 3D) | art audit | fixed (hover or selection only; hall_resize_flow) |
