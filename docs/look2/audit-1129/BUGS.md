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
| 6 | medium | Career board | ALL-CAPS keys and chips (ADVANCE 1 MONTH, CHOOSE A, CONTINUE, GO TO THE PLANT), owner concern A | Career shot | open |
| 7 | high | Library stages | LIB_ETHYL_ACETATE and LIB_STYRENE opened in the classic isometric look | audit shot LIB_STYRENE-mid (before) | fixed (look2.gd) |
| 8 | low | Library | Two-digit subscripts (C8H10) show a gap in the equation line (font fallback for the subscript digits) | shot lib3 | open |
| 9 | medium | Library stage card and notebook | The briefing card read "IB_ETHYL_ACETATE · Ethyl Acetate" (the job-number helper strips an L) and the notebook tab "NOTEBOOK 101" | desk hand play 1280x800, shot e/t5 | fixed (no number on library stages) |
| 10 | low | Library stage briefing sketch | The plant sketch on the ethyl acetate card draws two reactors and two feeds side by side; the stage has one reactor | desk shot e/t5 | open |
| 11 | low | fix29_flow | Failed once in the full suite (JOBS=2) on 'a stopped engine answers with nothing and no error'; passes alone twice: load-sensitive | build/flows/fix29_flow.log | open (watch) |
