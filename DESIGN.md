# Wizard Duel: Design

A vertical, one-handed, real-time dueling game. Two wizards fight across a
three-lane arena. Spells are drawn as gestures on a pad, and placed or aimed
on the arena. This document records the decisions made so far. Anything
marked OPEN is not settled yet.

## Scope

- **Now:** offline prototype. The player duels an NPC opponent in real time.
- **Later:** real-time networked PvP. Do not build networking yet.
- **Later:** combos and elemental interactions. Do not build yet.
- **Later:** art style and camera refinement. The camera is fixed for now.

## Camera and layout

- Portrait orientation. Fixed over-the-shoulder camera, with the player's wizard
  near the bottom of the screen and the opponent far up the arena.
- Bottom area: the **gesture pad** (left/center) and the **spellbook** (beside it).
- Middle and top: the **arena**, with three vertical lanes.
- The HUD (mana bar, HP) sits in the top third, out of thumb reach.

## Lanes

- Three discrete lanes: left, center, right.
- The wizard snaps to the nearest lane on release of a drag. A short slide
  (about 0.2 s) plays on the snap. After a snap there is a short cooldown
  before the next lane change.
- Every placed unit, projectile and effect lives in a lane.

## Time and ticks

- Real-time, driven by a fixed tick.
- **1 tick = 0.5 seconds.**
- Each tick: mana regenerates, thralls move, orbs tick their damage, wards check
  for targets, windups count down, projectiles advance, cooldowns decrease.

## Mana

- Cap: **20**.
- Regeneration: **1 point every 2 ticks** (one point per second).
- Spell costs are listed in `data/spells.json` and are already doubled relative
  to the original design.
- Mana is spent when the spell goes live, not when the gesture is drawn. See
  "Placement" for the cancel rule.

## The spellbook and hand

- The deck has **8 spells**. The **hand** is **4** of them, shown as open pages.
- Casting from an open page refills that page automatically from the reserve,
  in the order the reserve was shuffled at the start of the match.
- Flipping the book costs **no mana**.
- **Prototype assumption:** the cast spell goes to the back of the reserve,
  so the 8 spells keep cycling.
- **OPEN:** does flipping only preview the next reserve page, or can it swap
  which open page is replaced next? Current prototype assumption: **preview
  only**, showing the next reserve spell. Swapping is deferred because it
  would give the player too much choice.

## Gestures

- The pad recognises strokes and snaps them to **8 directions**:
  `UP`, `UP_RIGHT`, `RIGHT`, `DOWN_RIGHT`, `DOWN`, `DOWN_LEFT`, `LEFT`, `UP_LEFT`.
- Three shape tokens are recognised as a whole: `CIRCLE`, `ZIGZAG`, `LOOP`.
- Matching is exact on the direction sequence. A diagonal stroke does not match a
  cardinal gesture.
- A gesture identifies the spell. It cannot be cast without a matching spell in
  the hand.
- One stroke (finger down to finger up) is one gesture. **Prototype shape
  definitions:** `CIRCLE` turns about a full turn and ends near its start.
  `LOOP` turns about a full turn, crosses itself and ends away from its start
  (a curl). `ZIGZAG` is three or more straight strokes with sharp turns.

## Placement

Three kinds of spell are placed on the arena:

- Thralls (spawn point)
- Wards (structure)
- Orbs (hazard)

Placement flow:

1. Draw the gesture on the pad. The spell enters **placing mode** and the
   spellbook page highlights.
2. Tap the arena to place it.
3. A short **placement windup** runs (2 ticks, 1 second). The spell goes live
   after the windup.

Rules:

- Placement is limited to **the caster's own half**. The middle of the arena is
  the boundary.
- A tap snaps to the lane under the finger and to a set depth on that lane.
- Thralls cannot stack on one tile. If the tapped tile is full, the new thralls
  spawn one tile behind it.
- **Prototype assumption:** the mana is taken when the gesture is recognised
  and held until the spell goes live, so it can be refunded on cancel.
- **Cancel:** tapping the pad again, or leaving placing mode unused for about
  3 seconds, cancels the placement and refunds the mana. Once the spell is live,
  the mana is spent and cannot be refunded.

## Aim

- **Hexes** (direct effects) are aimed by the gesture.
- A straight stroke fires down the wizard's current lane.
- A diagonal stroke fires toward the adjacent lane on that side.
- A projectile hits the **first unit or structure in its path**.
- Wards, Orbs and Thralls are placed, not aimed.

## Spell types and counters

| Type | Role | Weak to |
|---|---|---|
| Thrall | Walks down a lane toward the enemy wizard | Orb, area damage |
| Ward | Stays in place. Blocks projectiles or hits nearby units | Hex that disables it |
| Orb | Sits in a lane and deals damage over time | Ward that blocks or dispels it |
| Hex | Instant or fast direct effect | Thrall that body-blocks it, Ward that absorbs it |

Every spell should have one clear answer and one clear weakness. Counters are
tuned in `spells.json`, not in code.

## Anti-spam

Keep these levers in place. Tune them before adding spells:

- Low mana cap (20) with slow regeneration.
- Per-spell cooldowns in ticks.
- Placement windup (about 1 second).
- Scaling cost: stronger spells cost more.
- Hand of 4 from a deck of 8.

## The opponent

- **Prototype:** a single NPC that uses a simple script. It draws from its own
  deck and casts on a timer, with some randomness. It places units and wards
  in its half only.
- The NPC uses the same rules as the player. It must not get extra mana or
  cheats, so the prototype tests the real rules.

## Starting spells

Eight spells, two per type. Values live in `data/spells.json`.

| Spell | Type | Gesture |
|---|---|---|
| Skeleton | Thrall | DOWN |
| Raise the Dead | Thrall | DOWN, UP (drifts toward the caster) |
| Shield Totem | Ward | CIRCLE |
| Stone Bulwark | Ward | LEFT, RIGHT |
| Lightning Orb | Orb | ZIGZAG |
| Plague Cloud | Orb | LOOP |
| Firebolt | Hex | UP (aimed by the stroke) |
| Frost Slow | Hex | DOWN_RIGHT |

## Win condition

- Each wizard starts with `wizard_hp` HP (see `config` in `data/spells.json`).
- A wizard whose HP reaches zero loses.
- The match has a time limit (`match_time_limit_seconds`). When it runs out,
  the wizard with more HP wins. Equal HP is a draw.

## Arena size

- Each lane has `arena_rows` tiles (12 for now). Row 0 is the player's back
  row, the last row is the opponent's. Each side owns half the rows.

## Open questions

1. Flipping: preview only (current assumption) or allow swaps?
2. Lateral movement speed and whether the wizard can be pushed off a lane.
3. ~~Win condition~~ Decided, see "Win condition".
4. Combos and elemental interactions: deferred until the base loop is tested.
