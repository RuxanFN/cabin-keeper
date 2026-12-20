# Town people, aware and busy: PR 2 (activities and props) Implementation Plan

> **For agentic workers:** built inline, task by task (superpowers:executing-plans). Steps use checkbox syntax.

**Goal:** Town people really do what their timetable says, with the thing in their hands.

**Architecture:** `TownHold` hangs a prop on a `Guest` and poses the arms that hold it, standing, sitting or walking; it knows
nothing about timetables, so the homes can use it indoors. `TownLife` (by activity) and `TownCrowd` (shopping) say what each
person holds. `TownIdle.tick` calls it last, so it wins over the gait, the seat's pose and the routines.

**Tech Stack:** Godot 4.7.2, GDScript, Blender 5.3 (Kevin's Steam install).

**Spec:** `docs/superpowers/specs/2026-12-19-town-aware-busy-design.md`

## Global Constraints

- Rod: `fish`. Knitting: `knit`. `Item_mug`: `coffee`, `cocoa`, `supper`. Paper bag: a crowd walker who was inside a shop.
- A prop is put away before its owner stands up and walks, except cups and bags.
- New props modelled in Blender, no placeholder shapes. Timetables stay as they are. No homes, no reading pose.
- Godot only; two checks (`-- --inn --check`, `-- --check`).

## Decisions

- **Elias never sat.** `bench_dock_1` was on the ice beside the dock, facing the bench's end, so no seat was found. The bench
  fills the dock, and the planks in front of it can't be walked to. The spot moves to the dock's west edge, by the open
  water, where he stands and fishes off the dock. The name stays; `water` gives the surface's height for the line.
- **`Carry_basket` has no yarn; `Carry_knit` (Opal's basket) does,** as plain balls and 20-triangle needles that don't hold up
  in a lap close-up. The knitting gets its own yarn ball and needles.
- **Left hand for cups and bags:** the right one waves, points and holds the dog's leash. Someone with a shopper walks on their right.

## Review Focus

- Talked to while knitting, fishing or drinking: the prop stays in the hands.
- Spawned mid-walk after a coffee: the cup is there, as if they had been seen leaving.
- A bench sitter gets up (`knit`): the knitting is gone before the first step.
- A horn wave or glance with a cup in hand: the other arm waves, the cup stays upright.
- The shop shuts with a walker inside: they still come out with their bag.

### Task 1: The check

**Files:** create `godot/scripts/check_town_hold.gd`; modify `godot/scripts/world.gd` (runs it after `CheckTownReact`).

- [x] `CheckTownHold.run(life, player) -> String`: for Elias, Hazel, Mara, Pip and Bram at an hour of each activity, the body
  holds the right prop, within 12 cm of the hand's mitten, and nothing at a plain `sit`; a sip brings the cup to within 12 cm
  of the mouth; the knitting is gone once she walks, and the cup still there on Mara's walk from the cafe; a crowd walker
  leaving a shop has a bag, one leaving a bench has none.
- [x] Run `-- --inn --check`; it fails.

### Task 2: The props

**Files:** create `cabin-keeper/blender/build_town_props.py`, `godot/assets/models/town_props.glb`.

- [x] `Item_icerod` (origin in the grip, blank along +Z, `Tip`, `Float`), `Item_knitting` (origin between the hands, `NeedleR`
  moves), `Item_paperbag` (origin at the handles' top). Preview renders.

### Task 3: Poses

**Files:** create `godot/scripts/town_hold.gd`; modify `town_idle.gd`, `town_life.gd`, `town_crowd.gd`, `data/town_places.gd`,
`data/town_folk.gd`.

**Interfaces:** `TownHold.give(b: Guest, s: Dictionary, kind: String)` ("" puts it away), `TownHold.pose(b, s, dt, mode: String)`,
`TownHold.sipping(s) -> float` (0-1); `TownFolk.PROPS: Dictionary` (activity -> kind).

- [x] Build it until the check passes.

### Task 4: Looks and papers

- [x] QA view `hold` in `tools/qa_town.gd`: every pose from two sides; fix clipping and floating.
- [x] Both checks exit 0. Notes in `godot/README.md` and `TOWN_LIFE_STATUS.md`; commit; PR.
