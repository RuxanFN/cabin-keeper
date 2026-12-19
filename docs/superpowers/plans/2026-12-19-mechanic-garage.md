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
- [ ] Shape keys `front rear left right side_left side_right rear_left rear_right`, at 1.0 = level 3; doors and handles included for the sides; `Broken_left/right` carry the keys too.
- [ ] Empties `PlateDent_F_<zone>` / `PlateDent_R_<zone>`: where each number plate goes at 1.0.

### Task 2: The garage model
**Files:** `cabin-keeper/blender/gas_station.py` -> `godot/assets/models/town_gas.glb`; rebake `data/colliders.res`, the town navmesh
- [ ] Hollow bay, dressed; door panels `NoColGarPanel0..4`; empties `GarageSpot` (the middle of the parking spot), `GarageLight_*`.

### Task 3: Damage levels
**Files:** `godot/scripts/car_dents.gd`, `car_parts.gd` (`hood_rest`), `shaders/car_glass.gdshader` (`crack`), `check_car.gd`
- [ ] Interfaces: `levels() -> Dictionary`, `hit(zone: String, n := 1)`, `cost() -> int`, `mend_all()`, `static zone_at(p: Vector3) -> String`, `const COST := 4`.
- [ ] Check: 9 m/s = front 1, a hard one adds 2, hop and nudge nothing, bumper hangs at 2 and drops at 3, list save migrates, `mend_all` restores everything.

### Task 4: Hold-E fixes
**Files:** `car_trip.gd`, delete `car_repair.gd` and `tools/qa_car_fix.gd`, `mountain_inn.gd`, `check_car.gd`
- [ ] Interfaces: `start_fix(kind: String)`, `fixing: String`, `FIX_T := 3.0`. Check: let go early fixes nothing; 3 s fixes both.

### Task 5: The garage
**Files:** create `godot/scripts/garage.gd`; `gas_station.gd`, `data/town_folk.gd`, `data/town_places.gd`, the `"gas"` special cases
- [ ] Interfaces: `Garage.check(car, player) -> String`, called from `gas_station.check`. Check: the wagon drives in under power and touches nothing, the door opens and shuts, the cost is right, too few coins changes nothing.

### Task 6: Looks and notes
- [ ] Screenshots of each zone and level, the bay, the driver's view; fix clipping. Update `godot/README.md` and the old dents spec.

## Status (2026-12-19, stopped at the usage limit)
**Done:** Task 1's build. `build_car.py` has all 8 zones and the `PlateDent_*` empties, and `keeper_car.glb` is rebuilt from it. Not looked at yet: check for clipping (front fenders into the tyres, door skins into the cabin cards, smashed lamps). The rear plate and its bracket are now part of `BumperR`.
**In between:** the game code is unchanged, so `car_dents.gd` still sets a dented zone to 1.0, which now means wrecked. Don't merge before Task 3.
**Left:** Tasks 2 to 6. No checks have been run.

Decisions for the next session:
- **Levels:** about .55, .8 and 1.0 of the shape key. Pick the zone from the averaged side contact point (`PhysicsServer3D.body_get_direct_state`), not the direction of the knock: a glancing hit while driving forward would read as a side hit. After a knock crosses 6 m/s, wait a few ticks and take its peak before choosing one level or two.
- **Plates:** slide `PlateTextF/R` toward `PlateDent_F/R_<zone>` by the same amount; hide the rear text with its bumper.
- **Side scratches:** parent the decals to `DoorL`/`DoorR` so they swing with the door.
- **Bay:** `GasBayCore` is solid, x -9.8..-4.2, y 0..7, roof 4.45; door opening x -9.35..-6.05, top 3.15. Make the floor `GasConcrete` (its texture keeps the fine snow out). Five door panels run up and then back under the ceiling. Swap the spec's two-post lift for flush in-floor runners, or it crowds the car.
- **Ceiling:** it needs a collider; `NpcPrints.under_ceiling` then stops snowfall and prints inside.
- **Mechanic:** add `"garage"` to `TownFolk.CLERKS` and `CLERK_HOMES`, with `garage_clerk` and `garage_door_out` in `town_places.gd`. Then widen each `"gas"` special case: `town_folk.gd`, `town_places.gd is_open`, `town_crowd.gd` (2), `check_town_life.gd` (2), `tools/qa_town.gd` (2).
- **After the station is rebuilt** (`build_town.py -- ../../godot/assets/models --only Town_gas`): `-- --inn --bake-colliders`, then `-- --inn --bake-town-nav`.
