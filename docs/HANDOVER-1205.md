# Hand-over, 2026-12-05 13:05 (Ingrid to the next lead), branch v0.14

The owner said "before i test, finish equilibrium completely". No tag, no release, no site bump. Start 50b2312; head at hand-over e174985 plus this file.
Baseline at start: make test 2613 passed / 2 skipped.

## 1. Concept cards (in progress, not closed)
- Done: 48 cards, one before every stage that brings in a new idea (ch0-3 had 20; ch4-7 15 cards c7777e5..640b86d; ch8-10 and Career 13 cards b97611e..8cf7b71).
  Relief opens at L24 and L27. New "saw" rule (0b0334c): the verdict line shows only after the first press. Nits done (abd11dd).
- Tests: make test 2623 passed / 2 skipped (after b97611e); primer_flow PASS 12920 checks, floor 12920.
- Reviews: domain ch4-7 (7 wording/stop fixes, no wrong physics); domain ch8-10 (vote card a real defect, 6 nits); educator 6/10 on ch0-7
  (main flaw: the step text states the answer beside the question). Lists: scratchpad/lead/{educator-r1,domain-r1,domain-r2}.md
  (scratchpad = /tmp/claude-1000/s/477787094828/scratchpad; copy them into docs/ if the scratchpad may be cleared).
- UNCOMMITTED in the tree, retrofit builder's work (Sonnet): docs/PRIMERS.md, godot/ui/primers/primer_pic.gd,
  src/engine/primers/{demos_ch47.ts,demos_ch810.ts,primers.test.ts}, src/locales/en/primers.ts. It moves chapters 0-7 to the saw rule and
  applies the three lists. State at 13:05: vitest primers + primer-terms 35/35 pass; primer_flow FAILS on the phone fit
  ("2424x1080 phone recycle step 3 after the first press: the card ... fits the safe area"): text too long. Whether domain-r2 (ch8-10) was
  applied is not verified. Next: shorten until primer_flow is green, run make test, commit with explicit paths, then the educator re-scores
  all 48 (target 7; fix until 7+).

## 2. Bugs (mostly done)
- Fixed with a check that failed first: 129 autosave under a hidden console (autosave_hidden_flow 4), 130 solver keeps the thrown text;
  Career 3, 53, 71-74, 76, 78, 79, 81-83, 85, 86, 125 (career_stable_flow 107, f31_career / career_stable tests);
  table 23, 29, 30, 31, 36, 55, 61, 64, 65 (table_stable_flow 72); 132 flows set size after start (d85ba55), 77, 59, 127, 38, 11, 43,
  fix17 flake, 126, 128, 80, 32, 56, 87 (half), 88, 10. Closed with reasons: 34, 33, 84, 99, 119, 103, 104, 69, 89, 66, 39.
- Not reached: 8, 35, 67, 68 (6256f15); 133 (console height slides the table). Camera/scene bugs 4, 5, 12, 13, 14, 75 belong to step 3.
- The bug builder's final report was not received by me; read BUGS.md rows for each status.

## 3. Look: not started. Sweep 3 was mean 5.2, 0 of 50 at 7. The lifts are in docs/look2/audit-1129/AUDIT.md (end): holo-table in a place,
   mid camera and materials, worksheets into the world (L29-L38, Career). Graphics work may use the larger model.
## 4. Hand play: not started.  ## 5. Phone: adb devices shows no device today (checked 10:40); not run.
## 6. Close-out: not started. GLM-REVIEW.md items for the docs pass: README still says 0.13, docs/STATUS.md from 11-10 (bug 131).

## Gate state
- Last full suite (bug builder, build/flows/flows.txt): INCOMPLETE, 40 of about 70 lines, no DONE; FAIL fix14_flow ("and says why it
  stopped: none"). Likely from the Career stop-line changes (bug 74 adds a 'poison' stop kind) or the size fix 132: check first.
- make test not run on the final tree.

## Decisions (docs/DECISIONS.md, 12-05)
Helpers; GLM review taken/not taken; bug 74 catalyst events (Career-only 0.85/0.95, decay kept 0.014); owner cost rule (Sonnet for
non-graphics, Haiku for errands, 15-line reports); fix1_flow plate check after bug 64 (accepted, not a weakening).

## Traps
- Machine: at most 12 cores for all our processes, at most 2 flows at once. flows.sh defaulted to 3 jobs (now 2, e174985). A helper ran a
  22-loop load generator for flake reproduction (load 25): forbid load generators; make flows wait on a condition instead.
- primer_flow takes 4-5 min and fails mostly on phone text fit: every new card text must be short; expect 2-4 runs.
- make test fails at the typecheck if any half-written untracked .ts is in the tree (another builder's) : vitest the touched files instead.
- Helpers in one worktree: they must commit explicit paths and never another's files; index.lock collisions happen, retry.
- A helper may report a pass from a partial run; read the PASS line yourself (grep the flow's .txt, never whole logs).
- Notifications "waiting on its own background work" are interim; the final report comes later.

## Briefs that worked
Narrow file ownership per builder ("never touch X"), failing-first per bug, explicit flow commands with timeout and file output,
floors raised only in their own commit, review lists saved to a file and handed to the next builder. Read-only reviewers on Sonnet were
fast (2-3 min) and precise.

Ingrid Solheim, Game Lead
