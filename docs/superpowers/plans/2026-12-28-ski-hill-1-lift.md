# Ski hill, part 1: the hill and the lift

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Status:** approved by Kevin, 2026-12-28; being built. **Spec:** [[2026-12-28-ski-hill-design]]. Parts 2 (skiing) and 3 (life and money) get their own plans.

**Goal:** an abandoned ski hill west of Pine Hollow whose chairlift the keeper repairs with three parts, starts, and rides to the High Pass and back.

**Architecture:** `build_road.py` cuts the lot and brings the Pine Hollow road to it. `SkiLine` is pure geometry (towers, cable, a chair's place on the loop); `SkiHill` owns the place, the parts and the motor; `SkiChair` is one chair's swing; `SkiLift` moves the chairs and carries the keeper, following `fair_ride.gd`. `mountain_road.gd` only calls `build` and `open`, as it does for the syrup mill.

**Tech stack:** Godot 4.7.2, GDScript; Blender 5.3 scripts on `fair_kit.py`'s `Kit`.

## Global constraints
- Lot `ski`: middle (-110, 150), radius 40, on the road `hollow`. Lift line from about (-118, 162) to about (-203, 291), 154 m; ground rises from about 15 to 52 m.
- The line and everything on it stay east of the peaks (`PEAK_R`, `PEAK_A` in `build_road.py`), clear of `PropAt_passhut_0` (-181, 294) and of `SledRun.on_run`.
- Lift hours 7 AM to 8 PM. No chairs in a blizzard. A stop never strands a rider: they reach a station first. The ride is free.
- Belt: 15 coins at the garage. Gear: Glimmer Hollow, broken out with the lent pick. Key: the bait shop, for any fish. Any order, never lost.
- Clay look, wooden two-seat chairs, rounded steel towers, painted lettering flat, no Christmas look, no modern signs. Every model from Blender.
- New sounds only from Codex's Sound generator. Tests are muted and never touch the real save. One of our Godots at a time.
- UI text is Silkscreen: no check marks or arrows. Prompts are plain and short.
- Commit to the branch; never to `main`.

## Review focus
1. The wagon is not in the garage (or is wrecked): the belt can still be bought. (Task 3)
2. The fish pail is empty at the bait shop: the key says what it wants and takes nothing. (Task 3)
3. Closing time or a blizzard comes mid-ride: the chair still reaches the top. (Task 6)
4. The game is saved and loaded with some parts found and some fitted: nothing is lost or asked for twice. (Task 3)
5. Something else stands the keeper up mid-ride (sleep, taxi, Unstuck): the camera, hands and HUD come back. (Task 6)
6. The frame rate stutters or time runs at 4x: a chair must not fling itself round the cable. (Task 5)

## Before starting
- `git fetch`, merge `origin/main`. Checked 2026-12-28: neither open pull request of Christian's lists the land files. [RuxanFN/cabin-keeper#471](https://github.com/RuxanFN/cabin-keeper/pull/471) changes `garage.gd` and `world.gd`, which Tasks 1 and 3 also touch: small text conflicts at most. Look again before Task 1's build: two versions of `mountain_road.glb` cannot be merged.
- Kevin tells Christian that the road and land files are about to change.
- `node godot/tools/refresh_main.mjs --here` in the background, no timeout.

## Files
| File | Job |
|---|---|
| `godot/data/map_sites.json`, `cabin-keeper/blender/build_road.py` | the lot, the longer road, its signs and props |
| `cabin-keeper/blender/build_skihill.py` (new) | `clay_ski.glb`: every model of the hill |
| `godot/scripts/ski_line.gd` (new) | `SkiLine`: towers, cable, chair positions |
| `godot/scripts/ski_hill.gd` (new) | `SkiHill`: the place, the parts, the motor, hours |
| `godot/scripts/ski_chair.gd` (new) | `SkiChair`: one chair's physics, no nodes |
| `godot/scripts/ski_lift.gd` (new) | `SkiLift`: moving chairs, boarding, the ride |
| `godot/scripts/check_ski.gd` (new) | `CheckSki`: the `ski` part of the checks |
| `garage.gd`, `fishing_village.gd`, `crystal_mine.gd` | one part each |
| `mountain_road.gd`, `world.gd`, `check_run.gd`, `road_scatter.gd`, `road_look.gd` | hooks |

---

### Task 1: The land and the road

**Files:** modify `map_sites.json`, `build_road.py`, `road_look.gd` (`RECTS`), `check_run.gd`, `world.gd`; create `check_ski.gd`.

**Interfaces:** produces `MapSites.at("ski") -> Vector2`, `MapSites.radius("ski") -> float`; `CheckSki.run(road: Node3D, player: CharacterBody3D) -> String` ("" is a pass), wrapped as `CheckSyrup.run` is (save, place and script errors handled).

- [ ] **1. Failing check.** Add `"ski"` to `CheckRun.TOWN` and a `CheckRun.part("ski", ...)` line after `syrup` in `world.gd`. In `check_ski.gd`, `_land(road, player) -> String`: rays at the lot's middle and at 12 points 30 m out all hit, and lie within 0.25 m of each other; rays every 2 m along the new road from the old trailhead (-46, 104) to the lot find ground with no step over 0.3 m.
- [ ] **2.** Run `godot_console --headless --path godot -- --road --check --only ski`. Expected: a failure naming the lot's uneven ground.
- [ ] **3. The lot.** Move `pine_hollow_west` out of `reserved` into `sites` as `"ski": {"x": -110.0, "z": 150.0, "r": 40.0, "road": "hollow"}`.
- [ ] **4. The road.** In `SPUR_DEF`, `hollow` starts at a new turnaround at the lot's east edge, about (-64, 128), and runs through the old trailhead's bend to (-41, 116) and on as now. A lot can today only open off a road's last turnaround (`st['pad']`): make it take the first one too, when the road has `pad0` and the nearest sample is among its first 12.
- [ ] **5. Props and signs.** In `PLACES[('hollow', 0)]` drop every prop that would stand between the turnaround and the lot; keep the fire pit and one bench. `SPUR_SIGN['stemA']` becomes `('PINE HOLLOW', 'SKI HILL', 'CABINS')`. Point `spur_trailhead` in `qa_town.gd` at the new turnaround and add `site_ski` and `site_ski_aerial` views.
- [ ] **6. Build:** `build_road.py`, then `python tools/bake_road_maps.py` (copy its rectangle to `RECTS`), then `refresh_main.mjs --here`. The build prints `site ski:` with its height, and no other site's height may change.
- [ ] **7.** Run the check from step 2, then `--only roads,syrup,fair` and `-- --road --pass --check`. Expected: all pass. Look at `QA_TOWN_ONLY=site_ski,site_ski_aerial,spur_trailhead,spur_cabins` pictures: no banks across the way in, no trees on the lot.
- [ ] **8.** Commit: `Ski hill: the lot and the road to it`.

### Task 2: The models

**Files:** create `cabin-keeper/blender/build_skihill.py`; produces `godot/assets/models/clay_ski.glb`.

**Interfaces:** produces these node names, fronts at Godot +Z, origins at the foot unless said:

| Node | What |
|---|---|
| `Lodge`, `LodgeBoards` | timber lodge about 10 x 7 m with a porch; the planks nailed over its windows, separate so part 3 can take them off |
| `Sign` | the faded hill sign by the road, half buried |
| `TrailMap` | painted map in a frame for the porch wall, flat; `Mark_belt`, `Mark_gear`, `Mark_key` are pencil rings on it |
| `Station`, `BullLow`, `BullTop` | an open-sided motor shed with its platform; the two big wheels, origin on the axle |
| `Motor`, `Lever` | the motor, with visibly empty places; the lever's origin on its pivot |
| `Fit_belt`, `Fit_gear`, `Fit_key` | the parts in place on the motor, same origin as `Motor` |
| `Part_belt`, `Part_gear`, `Part_key` | the parts lying loose |
| `Tower` | 7 m, crossarm 4.4 m wide, lamp `LampTower`; origin at the ground |
| `ChairRed`, `ChairTeal`, `ChairGold` | origin at the cable's grip; seat 2.2 m below it; `Bar` pivots at the backrest |
| `TopHut` | the small shelter at the top platform |
| `Lookout` | the top's viewing deck: planks, rail on three sides, steps at the back; faces -Y in Blender |
| `SkiFence` | one 3 m length of snowy fence, its left post on the origin, running along +X |
| `StartGate` | the two flagged posts where the run begins, 4 m apart |

- [ ] **1.** Model every piece live through the Blender MCP (Kevin, 2026-12-28), in the Steam Blender, looking at it from several sides as it grows. Keep what made it as this script, on `Kit` (`build_balloons.py` is the pattern), so it can be rebuilt. The two sides of the cable are 4.4 m apart, the bullwheels the same across.
- [ ] **2.** Look at every finished piece with the MCP's `look`. It must be recognizable at the size it is seen in play, with nothing floating or cut through. Fix before going on.
- [ ] **3.** Build, then `bash godot/tools/tripo/vram.sh`. Expected: no `ERROR`, every node in the table present.
- [ ] **4.** Send Kevin the previews of the lodge, chair and tower. Commit: `Ski hill: models`.

### Task 3: Finding the three parts

**Files:** create `ski_hill.gd` (parts only for now); modify `garage.gd` (`talk`, `_offer`), `fishing_village.gd` (`open_shop`), `crystal_mine.gd` (`open`), `check_ski.gd`.

**Interfaces:** produces, all static on `SkiHill`:
- `const PARTS := ["belt", "gear", "key"]`
- `book() -> Dictionary`: `GameState.g.ski`, made on first use as `{"found": [], "fitted": [], "runs": false}`. Older saves need no migration.
- `has(part: String) -> bool`: found, fitted or not. `give(part: String) -> void`: adds it once, plays `pickup`, saves, and shows a note.

- [ ] **1. Failing check** `_parts(road, player)`:
```gdscript
for order in [["belt", "gear", "key"], ["key", "gear", "belt"], ["gear", "belt", "key"]]:
	GameState.g.erase("ski")
	for p in order:
		SkiHill.give(p)
		SkiHill.give(p)   # twice is once
	if SkiHill.book().found != order:
		return "ski parts found in the order %s came out as %s" % [order, SkiHill.book().found]
```
  Then, each with its own message: `book()` is the same after `JSON.parse_string(JSON.stringify(...))`; the garage offers the belt for 15 with the wagon parked **and** with it away, and not once owned; the bait shop with an empty pail takes nothing and gives nothing; with two fish it takes exactly one and gives the key; the gear needs the pick in hand and comes free on the third blow.
- [ ] **2.** Run `--only ski`. Expected: a script error, `SkiHill` not found.
- [ ] **3. Garage.** An item `{"id": "skibelt", "name": "An old ski lift belt", "price": 15, "does": SkiHill.give.bind("belt")}` while not `has("belt")`. When the wagon is away, `talk()` still opens the counter if the belt is for sale, and `_offer` must not touch the car then.
- [ ] **4. Bait shop.** An item for price 0, "The key on the hook, for a fish". With fish in the pail it gives up the cheapest (`pond.take_fish()`) and gives the key. With none, the note says: `Bring any fish and the key is yours.`
- [ ] **5. Mine.** `Part_gear` stands half sunk in the cavern's wall, within 10 m of the cage and at least 1.5 m from any vein's `Usable`, drawn only down there. Prompt without the pick in hand: `An old gear, frozen in. You need a pick`. With it: `E: chip it free`. Three blows with the mining sounds; the third gives it and hides the model.
- [ ] **6.** Run `--only ski`, then `-- --road --mine --check` and `-- --road --village --check`. Expected: all pass. Commit: `Ski hill: the three lift parts`.

### Task 4: The place and starting it up

**Files:** create `ski_line.gd`; modify `ski_hill.gd`, `mountain_road.gd` (beside `syrup`), `road_scatter.gd`, `check_ski.gd`.

**Interfaces:**
- `SkiLine.new(foot: Vector3, top: Vector3, ground: Callable)`, where `ground(x: float, z: float) -> float`. `length() -> float` is the whole loop. `at(s: float) -> Transform3D` is a chair's grip `s` metres along it, facing its way; it wraps, 0 is the boarding mark, and the uphill side comes first. `towers() -> Array[Transform3D]`. `top_s() -> float` is the getting-off mark. `near(x: float, z: float) -> float` is metres from the line, static and safe on the worker thread.
- `SkiHill.build() -> void` off the tree, `SkiHill.open() -> void` in it; `road.ski`.
- `SkiHill.open_at(hour: float, event: String) -> bool`, static: true from 7 up to 20 unless `event == "blizzard"`. The hour wraps at 24, since `NightClock.sky_hour()` runs on to 29.
- `SkiHill.fit() -> void` fits every found part. `SkiHill.start() -> void`. `signal started`. `var speed: float` is the cable's m/s.

- [ ] **1. Failing check** `_line(road)`: a grip is at least 4.6 m over the ground (2.2 m of chair, 2.4 m clear) everywhere more than 12 m from a station; consecutive `at()` samples 0.5 m apart never jump more than 0.6 m; no tower on the pass road or the sled run; the top is over 8 m from the pass hut. `_hours()`: `open_at` is false at 6.9, true at 7.0 and 19.9, false at 20.0 and 29.0, false at noon in a blizzard. `_start(road, player)`: the lever does nothing but say what is missing with two parts; `fit()` shows exactly the matching `Fit_*`; after `start()`, `book().runs` is true, `speed` reaches 2.5 and every tower lamp is lit within 12 s.
- [ ] **2.** Run `--only ski`. Expected: `SkiLine` not found.
- [ ] **3. `SkiLine`:** towers about every 25 m, taller where the ground needs it; the cable sags a little between them and rounds each bullwheel in a half circle.
- [ ] **4. The place:** lodge facing the turnaround, station uphill of it, sign by the road, trail map on the **porch wall**, so part 1 needs no room inside. Colliders by `static_collision.gd`. Chairs hang still with snow on their seats. The cable is one mesh. `road_scatter.gd` keeps trees 5 m off the line (`SkiLine.near`).
- [ ] **4a. A full lot (Kevin, 2026-12-28: "really empty"):** failing check first, `_full(road)`: over the lot's 34 m circle on a 2 m grid, no point is more than 8 m from something standing (skip the run's last 25 m and the wagon's way in); nothing stands on the way in, in a doorway or on another prop. Then set out the design's run-down list from `clay_ski_yard.glb` and the game's own props, with colliders; `started` lights the bulbs, lamps and fire, starts the chimney's smoke and lays the trodden paths.
- [ ] **4b. The top (Kevin, 2026-12-28):** failing check first, `_top(road, player)`: from the getting-off mark the keeper, walked with the real body in 24 directions for 60 m, never gets past the fence line except through `StartGate`; walked off both sides of the run every 15 m, they never get more than 14 m from its line; the deck is reachable on foot, over 6 m from the run's line, and its bench and viewer answer E. Then place `Lookout` with a `LookoutBench` and the coin viewer's `scope.gd` view (free here), `StartGate`, and `SkiFence` lengths that follow the ground, with colliders tall enough that a jump does not clear them. The fence leaves the pass road's turnaround and the lookout tower's path open.
- [ ] **5. The trail map:** E at it reads `An old trail map. Someone has ringed three places in pencil.` once, then names the parts still missing: the garage, Glimmer Hollow, the bait shop. A ring goes when its part is found.
- [ ] **6. The start:** E at the motor fits what you have. With all three, E at the lever starts it. The motor coughs twice, the chairs jerk and shed their snow, the wheels turn, and the tower lamps come on one by one up the hill. It is allowed at any hour and in any weather, and the lift then keeps running until the keeper is 60 m from it. After that `open_at` decides, and the cable eases to a stop over 4 s.
- [ ] **6b. Broken first (Kevin, 2026-12-29):** failing check first, `_broken(road, player)`: in a new game the lever does nothing and names what is wrong, no chair can be boarded, one chair lies by the station and its place on the cable is empty; all three parts without the chair, and the chair without the parts, still do not start it; with both it starts, and after a save and a load it still runs with every chair on the cable. Then: `book()` gains `"chair": false`, read with `.get("chair", false)`. The fallen chair is a normal chair model lying in the drift, E at it: `E: hang the chair back up`, a short lift onto the cable with the clunk sound. Crooked chairs straighten when the lift first runs.
- [ ] **7. Lamps:** glowing glass on every tower from dusk to closing; real `OmniLight3D`s only on the four nearest the keeper.
- [ ] **8. Sounds** from Codex's Sound generator through `tools/pad_sounds`: motor cough, motor loop, chair clunk over a tower, lever.
- [ ] **9.** Run `--only ski,syrup`. Expected: pass. Commit: `Ski hill: the place, the line and starting the lift`.

### Task 5: The chairs' physics

**Files:** create `ski_chair.gd`; modify `check_ski.gd`.

**Interfaces:** `SkiChair` (RefCounted, numbers only, so it can be checked without the world):
- `step(dt: float, pull: float, wind: Vector2, load: float, lean: Vector2) -> void`: `pull` is the grip's acceleration along the cable (m/s2), `wind` is (along, across) in the chair's own space, `load` 0 empty to 1 with the keeper, `lean` the walk keys, -1 to 1 each (x across, y along).
- `knock(k: float) -> void`: a jolt, for a tower, a boarding or the start.
- `var pitch: float`, `var roll: float` (rad), `var drop: float` (m the cable gives under it). `pose(grip: Transform3D) -> Transform3D`.

**The model:** a damped pendulum on each axis, 2.2 m long, plus a damped spring for the cable:
```
pitch'' = -(9.8 / 2.2) sin(pitch) - (pull / 2.2) cos(pitch) - c pitch' + wind and lean
roll''  = -(9.8 / 2.2) sin(roll) - c roll' + wind and lean
drop''  = -k (drop - 0.25 load) - d drop'
```
Fixed steps of 1/120 s inside `step`, velocity before angle, at most 0.1 s made up per call. Soft stops at 0.5 rad pitch and 0.35 rad roll, so a chair can never touch a tower. Loaded chairs swing slower to die down.

- [ ] **1. Failing check** `_swing()`, each with its own message:
  - let go at 0.3 rad with nothing else acting, it swings with a period of 2.8 to 3.2 s and is under 0.03 rad after 40 s;
  - pulling away at 1 m/s2 swings it back, stopping at 1 m/s2 swings it forward, both by 0.05 to 0.3 rad;
  - a steady cross wind leaves it leaning downwind, not swinging for ever;
  - rocking with the keys at its own rhythm for 60 s in a gale never passes 0.5 pitch or 0.35 roll;
  - with `load` 1, `drop` overshoots, then settles at 0.25 m within 0.02;
  - the same 10 s in steps of 1/144, 1/60, 1/15 and one 2 s hitch stays finite and inside the stops, and the first two end within 0.02 rad of each other.
- [ ] **2.** Run `--only ski`. Expected: `SkiChair` not found.
- [ ] **3.** Write `SkiChair` as above and tune the damping until the check passes.
- [ ] **4.** Run `--only ski`. Expected: pass. Commit: `Ski hill: the chairs swing for real`.

### Task 6: The ride

**Files:** create `ski_lift.gd`; modify `ski_hill.gd` (owns it), `check_ski.gd`.

**Interfaces:** consumes `SkiLine.at`, `SkiHill.speed`, `FairHud`, `KeeperBody`, `LookoutBench.pose_seated`. Produces `SkiLift.board(p: CharacterBody3D, from_top: bool) -> bool`, `get_off() -> void`, `var rider`, `riding() -> bool`. Part 2 starts its ski run from the top platform.

- [ ] **1. Failing check** `_ride(road, player)`: board at the foot, arrive on the top platform between 50 and 90 s later, on ground, unseated, hands shown, camera roll 0; then the same downhill. Boarding a stopped lift returns false. Set the hour to 20.5 halfway up, and in a second ride the event to `blizzard`: both still arrive, and then `speed` falls to 0. Hold a walk key in rhythm all the way up: the seat never comes within 1.2 m of the snow away from the platforms, nor within 0.3 m of a tower. Call `player.stand(...)` from outside halfway: `rider` is null, hands and HUD are back within a frame.
- [ ] **2.** Run `--only ski`. Expected: `SkiLift` not found.
- [ ] **3. Chairs:** about 22, evenly spaced on the loop, moved by one distance added up from `speed`; the three colours in turn. Each has a `SkiChair`, fed the cable's acceleration, `Snowfall.wind` turned into its own space, and a `knock` as its grip passes a tower. `drop` fades to nothing at the towers, where the cable is held. Past 80 m from the camera a chair only follows its grip, easing in and out of its swing. At the start the pull runs down the line, so the chairs jerk one after another.
- [ ] **3b. In the seat:** the walk keys go in as `lean`. The eye is a child of the seat, so it moves with it; its tilt is multiplied by the head-bob setting (`settings.bob`). Boarding and getting off call `knock`, and the empty chair springs up behind you. Chair creaks follow the swing's speed, not a timer
- [ ] **4. Boarding:** E on the platform waits for the next chair to reach the mark, then seats you. The bar comes down by itself. Free look all the way, no E to get off in mid-air. The bar lifts before the far platform and you are stood up there.
- [ ] **5. Stopping:** while there is a rider, the lift ignores closing and blizzards.
- [ ] **6.** Run `--only ski`. Expected: pass. Commit: `Ski hill: riding the lift`.

### Task 7: See it, tune it, hand it over

- [ ] **1. Pictures** (`--ski-shots <dir>`, scratch save, muted), day, night and fog, at eye level: from Pine Hollow with the chairs over the trees; the lodge; the motor with 0, 2 and 3 parts; the start-up; a chair halfway, looking up, down and back over the valley; twelve frames in a row of a chair starting, passing a tower and stopping; the top; each part where it is found. Look at every one for floating, clipping and bare ground, fix it, and take it again.
- [ ] **2. Frame rate** at the foot and halfway up, against the same view on `main`; write both in the pull request. If it is more than 1 ms slower, fix that first.
- [ ] **3. Full checks:** `-- --road --check`, `-- --inn --check`, `-- --check`. Read each to its last line, to be sure it finished.
- [ ] **4. Notes:** a "ski hill" entry in `godot/README.md`, and the lot in its "New places" note. In the [[Wish list]], change the ski lift's line to what is left (parts 2 and 3).
- [ ] **5.** Push the branch by name and open the pull request, saying first that `build_road.py`, `map_sites.json` and `mountain_road.glb` changed. Then open the game for Kevin with sound: `godot --path godot --fullscreen --screen 0`.
