# ⚗️ EQUILIBRIUM — Chemical Plant Simulation Game

**[Releases](https://github.com/blackmetaltech/equilibrium/releases)** · **[Changelog](CHANGELOG.md)** · **[Critique](docs/CRITIQUE-0.14.md)** · **[Site](https://equilibrium.blackmetal.tech)** · **[Issues](https://github.com/blackmetaltech/equilibrium/issues)**

**Design a chemical plant, fire it up, and see if it holds together.** Thermodynamics, kinetics, and heat balances decide whether your flowsheet makes spec or trips to flare.

Built in **Godot 4.7** with a deterministic TypeScript chemistry and flowsheet engine.

> **v0.15.0.** All ten campaign chapters, the Chemical Library, and Career mode run in the 3D process hall. (Screenshots below are from v0.14.)

![The title: your private lab, the flask rig on its dais, the tank bay behind the glass](docs/readme/title-lab.jpg)

## What is new in 0.14: every job in the hall

**Every job stands in the hall.** Chapters 5 to 10, the board levels (L29-L39) and the Career show their plant in 3D behind the worksheet. The hall is dark, the units are warm and lit, and the camera stands at eye level.

| The drafting table on L01: the plant to build as a blueprint on a holo-table, the hall behind the glass | A concept card: the demo's numbers come from the engine, and you guess first |
|---|---|
| ![the drafting table on L01](docs/readme/table-l01.jpg) | ![concept card: heat and pressure move the ceiling](docs/readme/card-shift.jpg) |

**A concept card before a new idea.** 48 cards for chapters 0 to 10, the Chemical library and the Career. Each demo is computed by the engine. The picture leaves its numbers off until you have guessed and pressed.

| L22: the methanol loop in the hall | L23: the result card over the plant |
|---|---|
| ![L22 in the hall](docs/readme/hall-l22.jpg) | ![L23 result card](docs/readme/result-l23.jpg) |

**The Chemical library has 8 stages.** Pick a chemical and build its plant. The library has its own wall in the lab, and each stage stands in the hall.

| The Chemical library: styrene, with its recipe | A library stage in the hall: the propylene beds |
|---|---|
| ![the Chemical library](docs/readme/library.jpg) | ![propylene stage in the hall](docs/readme/library-propylene.jpg) |

| L28: the works in the hall | L30 Tune It: the loop panel beside the plant |
|---|---|
| ![L28 in the hall](docs/readme/hall-l28.jpg) | ![L30 Tune It](docs/readme/tune-it.jpg) |

**Phone and bugs.** A phone layout pass, a new Makefile (`make run`, `make test`, `make flows`) and many fixes to cameras, cards, boards and the Career; see the [changelog](CHANGELOG.md).

## What was new in 0.13: inside the bed

**The packed bed has a quartz window.** Ceramic balls sit over and under the catalyst, iron pellets grey, V2O5 pellets brown. More catalyst is a deeper bed. The pellets glow by the temperature down the bed, and five thermowells read it in °C.

| L16: the packed bed through its quartz window, the pellets glowing by temperature | L18: a glass kettle of peroxide with a head of foam (catalase: the most) |
|---|---|
| ![bed window](docs/readme/bed-window.jpg) | ![kettle foam](docs/readme/kettle-foam.jpg) |

**L09 is a lab bench in the hall.** A flow calorimeter in a water jacket, a bomb calorimeter and a clamshell tube furnace whose ends glow with its temperature. Chapter 2 is whole in the new look.

| L09: the bench with the furnace reading 2127 °C (2400 K) | The Works map: a scale model on the planning table |
|---|---|
| ![lab bench](docs/readme/lab-bench.jpg) | ![works map](docs/readme/works-map.jpg) |

**The Works map is a scale model.** One building per stop, lit when open, grey when locked, a flag when done. The brief has a pencil sketch of the plant you will build.

![Night Shift: the cooling water pump trips, the cooler is left alone, the interlock takes the loop down to the flare](docs/readme/night-trip.gif)

**The hall console is smoked glass** and the banner says how to orbit and zoom. The recorder follows the plant during a first run.

## What was new in 0.12: the lab at home

**The lab is the home screen.** The title, the Works map and the briefings live in your private lab. The map and the brief lie on a drafting table.

| Your sulfur burner in the hall: a drum on saddles with its fan, the stack behind | L08: the fired heater and the feed-effluent exchanger |
|---|---|
| ![burner in the hall](docs/readme/hall-burner.jpg) | ![fired heater](docs/readme/hall-heater.jpg) |

**Chapter 2 builds in the hall.** L05-L08 get a splitter, a gasifier, a CO burner, a fired heater, an exchanger and a cooler. L09 is still classic.

**Equipment you can read.** Dished heads, nozzles, cages, saddles, an I-beam rack behind the plant, beds that glow red to orange with temperature. Each level has its own camera.

**Plain text.** Short briefs, prompts that name your device, no all-caps chips.

## What was new in 0.11: chapter 1 in the new look

**L14 has a goal you can miss.** Find the temperature where your flask reads the book's 9.15 bar, and show why with one argon test. Six runs.

**Chapter 1 joins the hall.** Your bench plant, the sulfur burner and the boiler stand in 3D once they run.

| Your L13 plant in the hall: a vessel and a horizontal boiler, the X-T staircase at top right | The flue analyser cabinet by the stack, wet basis |
|---|---|
| ![chapter 3 hall](docs/readme/ch3-hall-vessels.jpg) | ![flue analyser](docs/readme/flue-analyser.jpg) |

**Pad everywhere.** The drafting table now plays by gamepad alone.

## What was new in 0.10: chapter 3 in the new look

![Two Flasks: the volume wheel is turned down to half a litre, RUN is pressed, the brown N2O4 darkens and the gauge climbs to 15 bar](docs/readme/colour-shift.gif)

**L14 Two Flasks** is your own experiment: N₂O₄ on NIST-JANAF data beside a flask built to the textbook. Turn the wheels, run, and find where they agree.

| The lab | The rig after a run at half the volume: wheel, lever, argon valve, gauge |
|---|---|
| ![L14 lab](docs/readme/two-flasks-lab.jpg) | ![L14 rig](docs/readme/two-flasks-rig.jpg) |

| L13: the player's own commissioned plant in the hall (beds glow by outlet temperature; boilers steam by duty) | Night Shift: leave the cooler alone (or turn it too late) and the interlock trips the loop |
|---|---|
| ![chapter 3 hall](docs/readme/chapter3-hall.jpg) | ![night trip](docs/readme/night-trip.gif) |

**New and classic.** The Works map labels each chapter New look or classic.

## What was new in 0.9

| L39: the pump curve against the system curve, with the line and pump selectors | The same job after a run that missed its no-cavitation goal: the result card beside the pump |
|---|---|
| ![pump house](docs/readme/pump-house.jpg) | ![pump cavitation](docs/readme/pump-cavitation.jpg) |

![The Career's inerts incident: the board with your fix, the contractor and ignoring it side by side](docs/readme/incident-slip.jpg)

0.9 made every text 16 px or more and the Career trustworthy.

## What you actually do

| | |
|---|---|
| **Design** | Pick units from the P&ID parts rack (feed banks, mixers, heaters, coolers, exchangers, compressors, reactors, flash drums, columns, absorbers, boilers, stacks, relief valves, interlocks), place them on the plot and pipe them. Each unit has a faceplate with Bakelite knobs. |
| **Commission** | Turn the key. The flowsheet solver settles the whole plant (recycle loops included) and the stream tags show composition, flow, T and P. |
| **Run** | Shift levels run the plant in time on the chart recorder, with an ISA-18.2 style annunciator and the intercom voices of Mara, Tomas, Victor and Noor: dry and exact, practical, money, and sober. Stop, edit and run again; your build is kept. |
| **Call it** | Predict a number before you commission (the H₂ you must buy, K at 450 °C, the adiabatic rise). The printout compares your call with the engine's. |
| **Instruments** | The **Equilibrium Window** and balance beam, the **X-T staircase**, the **Semenov plot**, the **heat ledger** and the **loop panel** with a green-bar strip chart, tuning knobs and a Nixie readout. |
| **Turnaround boards** | A HAZOP worksheet, start-up SOP cards, permit to work, a data-reconciliation logsheet and a planning board with crew and crane levelling. |
| **Hydraulics** | Size a pipe and pick a pump: the system curve against the pump curve, NPSH and cavitation, and the cheapest line over a year. |
| **Career** | Five seeded years running the Works: contracts, price walks, catalyst decay, fouling, wear, inspections, turnarounds, incidents, emissions caps, investments, and an annual review. When inerts creep into the ammonia feed you can go to the plant and fix the purge yourself, call a contractor or ignore it. |

**The campaign.** Twelve stops on the Works Map, 40 levels and a five-year Career.

**Modes.** Learner has a coach and gentler events; Engineer is rigorous.

**Honest by design.** NIST and JANAF data, tested against independent oracles; the codex names every simplification.

**Cute mode.** Molecule critters fill the pipes. It is on by default.

## More screenshots

| Night Shift (L00): the cooler is tripped, the Equilibrium Window beside it | The brief for L16: goals, budget and flasks |
|---|---|
| ![night shift](docs/readme/night-shift.jpg) | ![notebook](docs/readme/notebook.jpg) |
| **A run that went wrong: the printout says why (L01)** | **Runaway (L24): Semenov plot, running** |
| ![printout](docs/readme/printout.jpg) | ![runaway](docs/readme/runaway.jpg) |

## The control room and the boards

| Tune It (L30): the loop panel, bump test, IMC, IAE | The Interlock (L33): sensors, votes, trip point |
|---|---|
| ![tune it](docs/readme/tune-it.jpg) | ![interlock](docs/readme/interlock.jpg) |
| **HAZOP Node (L34): the worksheet board** | **The Analyser Lies (L37): data reconciliation** |
| ![hazop](docs/readme/hazop.jpg) | ![reconcile](docs/readme/reconcile.jpg) |

## Guidance you can follow

| The build order checklist (L24 start-up): every row ticks from the plant itself and stays up while the plant runs | Career: one decision a year, every option with the terms that make up its MUSD |
|---|---|
| ![checklist](docs/readme/l24-checklist.jpg) | ![career decision](docs/readme/career-decision.jpg) |

## The Works

| The Works map | The Career board |
|---|---|
| ![works map](docs/readme/works-map.jpg) | ![career](docs/readme/career.jpg) |

## On a Steam Deck

The handheld layout (1280×800) keeps the loop panel and the console on screen together.

![Tune It at 1280x800](docs/readme/handheld.jpg)

## Download

**[Latest release](https://github.com/blackmetaltech/equilibrium/releases/latest)**: Linux (tar.gz), Windows (zip), macOS (zip) and Android (APK). Extract and run `EQUILIBRIUM/equilibrium.sh` or `EQUILIBRIUM\EQUILIBRIUM.exe`. Node.js is bundled.

macOS: unzip, then right-click `EQUILIBRIUM.app` and choose Open (not signed by Apple; on macOS 15 and later: System Settings → Privacy & Security → Open Anyway). Universal (Apple silicon and Intel).

Android: [EQUILIBRIUM-0.15.0-android-debug.apk](https://github.com/blackmetaltech/equilibrium/releases/download/v0.15.0/EQUILIBRIUM-0.15.0-android-debug.apk) ([sha256](https://github.com/blackmetaltech/equilibrium/releases/download/v0.15.0/EQUILIBRIUM-0.15.0-android-debug.apk.sha256)). Allow installing from unknown sources, then open the file. The APK is signed with a debug key. To build it yourself, run `core/qa/buildapk.sh`.

## Run from source

Needs **Node.js 18+**, pnpm and **Godot 4.7**.

```sh
git clone --recursive <this repo>        # or: git submodule update --init
pnpm install
pnpm bridge                              # builds the engine sidecar -> godot/sidecar/bridge.mjs
godot --headless --path godot --import   # once, and after adding class_name scripts
godot --path godot                       # play
```
`make run` does all of the above and starts the game in a window (`make help` lists the other targets).

| task | command |
|---|---|
| typecheck | `pnpm typecheck` |
| unit, golden, persona and level tests | `pnpm test` |
| regenerate goldens (deliberate rule change only) | `GOLDEN_UPDATE=1 pnpm test` |
| UI smoke (every screen) | `pnpm smoke` (prints `SMOKE OK`) |
| screenshots and play-testers | `core/qa/README.md` |
| Android debug APK | `core/qa/buildapk.sh` (see `core/android/README.md`) |

Environment hooks for testing (`CB_AUTOSTART=learner`, `CB_LEVEL=L24`, `CB_CUTE=0|1`, `CB_SHOT=out.png`) are listed in `core/godot/addons/cobanana/README.md`. Where things go: `core/CORE.md`. Game design: [docs/DESIGN.md](docs/DESIGN.md).

## Architecture

```
core/        cobanana-core (git submodule): deterministic kit, Node bridge, Godot shell addon, Android runner, QA scripts
src/
  data/      species, reactions, kinetics, catalysts, equipment, VLE (generated from NIST / JANAF, provenance-tested)
  sim/       chem (equilibrium, kinetics), thermo, units, flowsheet (sequential-modular, Wegstein),
             dynamics, control (PID / FOPDT), ops, career, econ, explain
  engine/    actions, queries and the instrument queries the game calls
  levels/    one file per level (L00-L39, Career) with its tests; locales/en holds the text
  oracle/    JANAF and analytic fixtures
godot/       the game: main.gd, world/ (plant, pipes, critters, models), ui/ (console, faceplates, boards, instruments), tests/
docs/        DESIGN, DECISIONS, CRITIQUE-0.3 … CRITIQUE-0.14, readme screenshots, research
```

## Status and known gaps

0.15.0 is the latest release. The [0.14 critique](docs/CRITIQUE-0.14.md) says where it stands. Still open:

- **Look**: an independent art review of 50 jobs (sweep 6) gave a mean of 6.28 of 10, with 9 jobs at 7 or better; the target of 7 for every job is missed. The control-room jobs (L29-L37) put their worksheet on an angled board, and the Career and the library wall read as dashboards.
- **Gamepad**: the drafting table plays by pad; a full pad-only pass of every board is not done.
- **Career**: no careful human has finished all 60 months on this build.
- **Phone**: played on a device in three earlier passes; the notes are in [docs/look2/audit-1129/PHONE.md](docs/look2/audit-1129/PHONE.md). The last layout pass is not played on a device.
- **Bugs**: the ledger is [docs/look2/audit-1129/BUGS.md](docs/look2/audit-1129/BUGS.md). No high-severity bug is open.
