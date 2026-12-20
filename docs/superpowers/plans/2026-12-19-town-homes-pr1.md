# Town homes, PR 1: house 12 — plan

Spec: `docs/superpowers/specs/2026-12-19-town-homes-design.md`, step 1. Built inline.

**Goal:** Hazel and June live in house 12: they use the door, are seen in a warm front room, and go to bed.

**Decisions**
- `bld(..., home=True)` (town_map.py): hollow front room 3.6 m deep, clear panes (`ClearGlass`), upstairs panes `BedDark`,
  front door leaf under `HomeDoor`, inner door under `HomeInner` with a 1 m alcove behind. Only house 12 has it.
- The house's collider stays one box, so the keeper can't get in and the navmesh doesn't change.
- Routine data: `godot/data/town_homes.gd`, per person `[hour, spot, activity]`, spot `"bed"` ends the night.
- Behaviour: `godot/scripts/town_home.gd` (`TownHome`, child of `TownLife`). It takes a body over when it reaches the
  doorstep and hands it back with `TownLife.adopt`. `TownLife` gets one `homes.runs(key, f, w)` hook.
- Furniture: the inn's stove, armchairs, rug, lamp, curtains, frame, clock, books, shelf, plant, instanced in Godot.

**Tasks**
1. `godot/scripts/check_town_home.gd`, called from `world.gd` after `CheckTownHold`. Run, see it fail.
2. Generator option, rebuild the town, check the other buildings are unchanged.
3. `town_homes.gd`, `town_home.gd`, hooks. Run until both checks pass.
4. Screenshots (`QA_TOWN_ONLY=home`), frame time before and after, README note, status table, PR.

**Review focus:** the keeper watching the room at the moment someone should appear; a clock jump past bedtime while
someone walks home; a person leaving while the keeper stands in the doorway; the town unloading mid-walk indoors.
