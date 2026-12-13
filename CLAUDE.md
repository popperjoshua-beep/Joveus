# CLAUDE.md

This is a Godot 4 project for a real-time, one-handed mobile dueling game.
Read `DESIGN.md` before making any gameplay change. It holds the decisions the
project is built on, and it marks the open questions.

## Project layout

```
.
├── DESIGN.md          Design decisions. The source of truth for rules.
├── CLAUDE.md          This file.
├── data/
│   └── spells.json    All spell definitions and global config. Tune numbers here.
└── game/              Godot 4 project (project.godot lives here)
    ├── scenes/        .tscn scene files
    ├── scripts/       .gd GDScript files
    │   ├── core/      Tick loop, mana, hand/deck, lanes
    │   ├── spells/    Spell behaviour (thrall, ward, orb, hex)
    │   ├── input/     Gesture recogniser, pad, spellbook, tap placement
    │   └── ai/        NPC opponent
    ├── assets/        Sprites, audio, fonts
    └── tests/         Headless tests for rules (lanes, mana, counters)
```

## Working rules

- **Data over code.** Spell numbers, costs, gestures and counters belong in
  `data/spells.json`. Do not hard-code a spell value in a script.
- **Rules come from DESIGN.md.** If a requested change contradicts it, ask
  before changing either the rule or the code.
- **Tick-driven logic only.** Gameplay state changes happen on the fixed tick,
  not in `_process` or with unrelated timers. This keeps the prototype
  deterministic and makes networking easier later.
- **Keep the NPC honest.** The NPC uses the same mana and placement rules as the
  player. Do not give it extra resources.
- **Real-time offline first.** Do not add networking, matchmaking or turn-based
  modes. Those are future work.
- **No combos yet.** Do not implement combo or elemental interactions until the
  base loop is tested.
- **Small commits.** Commit each working step separately so changes are easy to
  review and revert.

## Running

- Open the project in Godot 4 from `game/project.godot`.
- Headless test run, once tests exist:
  `godot --headless --path game --script tests/run_all.gd`
  (adjust the Godot binary name or path to match the local install).

## Data format

`data/spells.json` has two top-level keys: `config` (global rules) and `spells`
(the spell list). Each spell has:

- `id`, `name`, `type` (`thrall`, `ward`, `orb`, `hex`)
- `gesture`: a list of direction tokens, or one shape token (`CIRCLE`, `ZIGZAG`, `LOOP`)
- `mana_cost`
- `placement`: `lane_tap` or `aimed`
- `windup_ticks`, `cooldown_ticks`
- `effect`: type-specific values

## Current status

- Git repository created.
- Design decisions recorded in `DESIGN.md`.
- Spell data in `data/spells.json`.
- Milestone 1: Godot skeleton with the tick loop, lanes, mana, HP and the
  match timer. Rules live in `game/scripts/core/` and are tested headlessly.
- Milestone 2: gesture recogniser, deck and hand, placement flow (placing
  mode, windup, cancel and refund), gesture pad and spellbook on screen.
- Next: spell behaviour, thralls walking, wards, orbs, hexes (milestone 3).
