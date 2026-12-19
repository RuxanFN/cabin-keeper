# Mechanic's garage and bigger car damage (PR 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Kevin said "Build it" (2026-12-19): built in one session.

**Goal:** crashes build up and knock parts off; the gas station's bay is a drive-in mechanic; no repair minigames.

**Architecture:** `car_dents.gd` keeps owning damage, now zone -> level over deeper Blender shape keys. A new `garage.gd`, a child of `gas_station.gd`, owns the door, the mechanic and repair. `car_trip.gd` gets hold-E fixes.

**Tech Stack:** Godot 4.7.2, GDScript, Blender 5.3 (Steam install).

**Spec:** `docs/superpowers/specs/2026-12-19-mechanic-garage-design.md`

## Global Constraints
- 8 zones, levels 1 to 3; over 6 m/s adds one, over 11 m/s adds two. Handling never changes.
- Repair 4 coins a level, everything at once. Stall and flat: hold E 3 s, free, letting go starts over.
- Old saves (`g.dents` a list) load as level 1 each.
- Never `cabin-keeper.html`. Two checks: `-- --check` and `--road --check`.

## Review Focus
- An old save with a dent list: loads as levels, and repairs.
- A glancing hit on the side from driving forward: the side or corner touched is marked, not the nose.
- The keeper standing under the garage door as they leave: it stays open.
- Repair pressed with the car outside, or with no damage: says why, takes no coins.
- E released, or the keeper walking off, mid-fix: no fix, and nothing stays locked.

### Task 1: The car model
**Files:** `cabin-keeper/blender/build_car.py` -> `godot/assets/models/keeper_car.glb`
- [x] Shape keys `front rear left right side_left side_right rear_left rear_right`, at 1.0 = level 3; doors and handles included for the sides; `Broken_left/right` carry the keys too.
- [x] Empties `PlateDent_F_<zone>` / `PlateDent_R_<zone>`: where each number plate goes at 1.0.

### Task 2: The garage model
**Files:** `cabin-keeper/blender/gas_station.py` -> `godot/assets/models/town_gas.glb`; rebake `data/colliders.res`, the town navmesh
- [x] Hollow bay, dressed; door panels `NoColGarPanel0..4`; empties `GarageSpot` (the middle of the parking spot), `GarageLight_*`.

### Task 3: Damage levels
**Files:** `godot/scripts/car_dents.gd`, `car_parts.gd` (`hood_rest`), `shaders/car_glass.gdshader` (`crack`), `check_car.gd`
- [x] Interfaces: `levels() -> Dictionary`, `hit(zone: String, n := 1)`, `cost() -> int`, `mend_all()`, `static zone_at(p: Vector3) -> String`, `const COST := 4`.
- [x] Check: 9 m/s = front 1, a hard one adds 2, hop and nudge nothing, bumper hangs at 2 and drops at 3, list save migrates, `mend_all` restores everything.

### Task 4: Hold-E fixes
**Files:** `car_trip.gd`, delete `car_repair.gd` and `tools/qa_car_fix.gd`, `mountain_inn.gd`, `check_car.gd`
- [x] Interfaces: `start_fix(kind: String)`, `fixing: String`, `FIX_T := 3.0`. Check: let go early fixes nothing; 3 s fixes both.

### Task 5: The garage
**Files:** create `godot/scripts/garage.gd`; `gas_station.gd`, `data/town_folk.gd`, `data/town_places.gd`, the `"gas"` special cases
- [x] Interfaces: `Garage.check(car, player) -> String`, called from `gas_station.check`. Check: the wagon drives in under power and touches nothing, the door opens and shuts, the cost is right, too few coins changes nothing.

### Task 6: Looks and notes
- [x] Screenshots of each zone and level, the bay, the driver's view; fix clipping. Update `godot/README.md` and the old dents spec.

## Status (2026-12-19): PR 1 built
All six tasks are done; how it works is in `godot/README.md`, "Crash damage and the mechanic's garage".

**Left for PR 2 (not started):** customizing at the garage. Move paint, trim and dash trinkets (`decor.gd` PAINT_CATS `car`, `cartrim`, `cardash`) from the inn's Decorate to Dell (same prices, owned stays owned), then add three wheel styles, fog lights and a roof light bar, modelled in Blender. `garage.gd` `_offer` is where the choices go.
