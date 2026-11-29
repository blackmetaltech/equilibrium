# Bug ledger, hand-over pass 2026-11-29 (branch v0.14)

Severity: high = wrong result, crash, blocked progress, unreadable or covered subject, text over text; medium = a visible glitch or misleading state with a way round; low = polish.
No allow-lists: an overlap or glitch is fixed or stays open here.

| # | Sev | Where | What | Evidence | Status |
|---|---|---|---|---|---|
| 1 | medium | Title menu | "Chapter 3 · The Wall (new look)" still offered from the title (every chapter is the new look now); it opens L10 | ui/title_screen.gd:37, eq_strings TITLE_NEWLOOK | open (replaced by the Chemical library entry) |
| 2 | low | Hall store | Barrel_01 carried an explosive pictogram | model texture | fixed acab3a4 (barrel_03) |
| 3 | medium | layout_flow | Career incident card (743-812) and L14 opening view (86/98) check counts vary between runs of one commit: the flow samples them before they settle | LAYOUT-FLOOR.md | open |
| 4 | medium | Board levels (L35 seen) | Hero camera looks into the dark end-wall corner from high; the worksheet covers the top right half | build shot l35a | open |
