# Cabin Keeper 2.0: Godot spike

A 1–2 week test of the Godot move (see the Roadmap in the root `CLAUDE.md`): a snowy street, a car that parks, a guest
who gets out and walks into the inn, and one shop you can buy from. Throwaway-quality code; the point is to learn.

## Setup
1. Install **Godot 4.7.2** exactly (both of us on the same build): `winget install GodotEngine.GodotEngine --version 4.7.2`
2. Copy the 1.0 models in (they are gitignored here): `node godot/tools/sync_assets.mjs`, then `godot_console --path godot --headless --import` once (it also registers the `class_name` scripts such as `Hands`; run it again after pulling new scripts)
3. Open `godot/project.godot` in Godot, or run it: `godot --path godot`

## Title, splash, intro, cheats (PORT.md item 21)
`godot --path godot` opens on the KC Studios splash (`scenes/splash.tscn`, the main scene; a left click skips to the fade), then the title
(`scenes/title.tscn`: the inn with the 1.0 drifting camera, the inn-sign logo `assets/cabin-logo.svg`, `lofi-winter.mp3`). New game asks
Granddaughter or Grandson, plays the pixel opening (`scenes/intro.tscn`, Space next, Esc skip), then writes a fresh save and goes to the
mountain inn; Continue loads the save; "New game" over a save asks first. F9 anywhere opens the cheats (`scripts/cheats.gd`, installed
under the root by the splash/title): every 1.0 cheat, plus "Free camera" (WASD, Space/Ctrl up and down, Shift faster, F9 or Esc
to land back in the keeper). `check_cheats.gd` covers them in `--check`.
- `-- --check`, `-- --inn`, `-- --road`, `-- --shots` skip the splash and go straight to their scene; add `--title` to see it.
- `-- --title --check` runs splash, title, New game (opening skipped after 1 s) into the mountain inn, exit 0.
- `-- --title --shot <png>` saves a title screenshot and quits (`screenshots/title.png`).
- The opening's art is baked from 1.0 into `assets/intro/*.png` (640x360 stills, 4 scenes) by `node godot/tools/bake_intro.mjs`
  (serves intro.js and saves what a browser page renders; open the URL it prints). Re-run it only if 1.0's opening changes.
- Music and the fire crackle are copied by `sync_assets.mjs` (gitignored); the menu track is `lofi-winter.mp3` and the opening plays
  `winter-morning.mp3` for now (1.0 synthesises both pieces in code, the audio pass can bake them).

## Controls
Click to look around, WASD walk, E use (the shop counter, the car), Esc frees the mouse.

**The mountain inn and road** (`godot --path godot -- --inn` starts at the inn, `-- --road` on the road): walk to the mustard 4x4 wagon, E to
get in. W throttle, S brake (from a stop, reverse), A/D steer, E to get out (when slower than 2 m/s). The chase camera
sits behind and a little above; headlights come on while you drive. The mouse orbits the camera.
The inn, the road and the town are one seamless world (`scripts/world.gd`, `WORLD_DESIGN.md`): drive down the driveway and on
along the mountain road into the town street, with no fade or loading screen. The inn scene is the root and stays loaded; the
road and the street stream in as zones on a worker thread (the street from about halfway along the road, and it is dropped
again back by the inn). `-- --road` starts in the world at the road's first bay.

## Checks
- `godot_console --headless --path godot -- --check` exits 0 when two guests (arriving by car into different bays, up to three cars at once) reach the inside of the inn, a guest car has driven away again, the keeper can sit at a chair and light the hearth, the keeper
  can walk up the porch and through the door, the player check below passes, the save round-trips (every key back, ints stay ints, unknown keys kept), the save's version is written and an older one runs `MIGRATIONS`, the settings file round-trips, and a purchase takes coins and saves. Under `--check` the game only uses `user://check-save.json` and `check-settings.cfg`, never your real save. Exit 1 otherwise.
- `godot_console --headless --path godot -- --inn --check` drives the whole way with the autopilot (only W/S/A/D, pure pursuit): out of the inn's bay, down the driveway, along the road, into the town street's bay (about 35 s). The car must stay on its line, never tip, reach the bay within 120 s, and the keeper must be able to get out. Exit 1 otherwise; add `--no-steer` to see it fail.
- `godot_console --headless --path godot -- --world --check`: the same drive, and it also fails if the scene changes, a fade comes up, or any frame while driving takes over 60 ms (`HITCH_BUDGET_MS`; headless frames are about 30 ms at the check's 4x speed).
- `godot_console --headless --path godot -- --road --check`: the same drive from the road's first bay to the town.
- `godot_console --headless --path godot -- --road --village --check`: from the road's first bay down the lane past the lookout (`Road_lane`, fenced; `LanePt_*` empties) to the far village, then gets out: fails if the keeper falls through the valley's ground (`Road_terrainvalley`; the village's props are solid too). Tyres press 7 cm treaded tracks into the lane's snow (`SnowTrails.press_tyre`, the same world snow as the yard; the check fails if none are pressed, or if the road's hillside, the lane and the town's ground are not in the ground map, or the asphalt, street or sidewalk are: `world.gd _snow_wrong`, also run at the end of `--inn`/`--road --check`). `-- --road --village --lane --shots <dir>` shoots the lane and, after the drive, the tracks.
- `godot_console --path godot -- --road --shots <dir>` frames each beat of the drive from its props, then drives the road with
  the autopilot, and saves about 25 screenshots (`sheet.png` has them all; `mountain_road.gd shot_list()`). Add `--hour 15` to hold
  the sky at 3 PM (any `NightClock.sky_hour` value, 20 is 8 PM). Last run: `screenshots/mountain_road_sheet.png` (day) and
  `screenshots/mountain_road_sheet_night.png`.
- `godot_console --path godot -- --shots <dir>` saves four preview screenshots and `sheet.png` (all four), then quits.

## Where things are
- `scenes/`: one small scene per thing (`main`, `street`, `lamp`, `inn`, `shop`, `car`, `person`, `player`, `hud`, and
  `mountain_inn`, `mountain_road` with the drivable `drive_car`). The inn scene is the street's `inn.tscn` (1.0 cabin shell, porch, door)
  on the Blender-built yard (`inn_yard.glb` from `build_inn_yard.py`: drifts; outside the yard fence the plowed driveway with banks and tracks and the wagon's bay. Inside the fence the yard is 1.0's, and `-- --inn --check` fails if any of it creeps in).
- `scripts/`: `game_state.gd` (autoload, see below), `npc.gd`
  (dresses `people.gltf` like `makePersonGLB` and walks it on the navmesh), `car.gd`, `inn.gd`, `shop.gd`,
  `door_swing.gd`, `player.gd`, `hud.gd` (1.0 look: Silkscreen, cream text, dark glow, no boxes), `static_collision.gd`.
- `assets/models/mountain_road.glb`: built by `cabin-keeper/blender/build_road.py` (same command; about 580 m in the inn's own space:
  road, berms, terrain (`Road_terrain` within 26 m of the road has a collider, `Road_terrainfar` is looks only), guardrail, the
  lookout's log fence, the timber bridge over the frozen creek, signposts, bays, plus empties: `RoadPt_*` centreline every 2 m,
  `ParkStart/ParkEnd`, `TownAt`, `TreeAt_<kind>_<n>`, `PropAt_<kind>_<n>`). It also writes `road_vista.glb` (the valley's frozen
  lake; `Vista_ridge0..3`, four mountain rings at 520-1450 m round the whole drive, each built from placed landforms (broad domes, sharp summits with arêtes, sloping ridges) joined at saddles, ribbed with one broad octave of soft world-space ridged noise on the mid slopes (finer ribs alias into triangle shards on this grid; none on summits or feet), with concavity and height in the vertex colour; the shader snows them with a crisp, pixel-antialiased edge (fwidth), rock exposed along fall-line streaks rather than round blotches, and the snow in two tones (cooler wind-scoured snow on the steep edge, deep fields higher), builds cornices on the high crests, darkens lower slopes and gullies, lights each face 70% from its facet and 30% from the landform (flat-shaded, but a mountain face reads as one face), keeps shaded faces dark blue and gives moonlit snow a soft sheen; `Vista_ridgeP`, beat 4's postcard
  ridge; three fog bands), which `mountain_road.gd` puts on `shaders/vista.gdshader`: drawn after
  the fog quad with its own lighter haze toward `ck_fog`, so the night fog does not swallow the view. The pines are the
  1.0 `Tree_pine1..4` from `trees.gltf` (copied by `sync_assets.mjs`), planted as one MultiMesh per kind.
- `assets/models/roadside.glb`: built by `cabin-keeper/blender/build_roadside.py` (same command): `Road_snowman`, `Road_shrine`
  (`ShrineLamp`), `Road_bench`, `Road_cabinA/B` (`Smoke`, `Lamp`, lit windows), `Road_outcropA/B/C` (granite outcrops, snow on the
  faces that look up). `mountain_road.gd prepare_zone()` plants them at
  the `PropAt_*` empties (on world.gd's worker thread, colliders too), with 1.0's `Prop_hare` (hops across in front of the car) and
  boulders, and the town's lamps; `v` kinds (`vcabinA`) are the far village, on the vista shader. `cover*` kinds are 1.0
  `Prop_*` verge grass and shrubs, `pond*` the 1.0 `Pond_*` reeds and stones (creek banks, lake shore); they, and outcrops more
  than 14 m from the road, get no collider. The beats along the drive
  (`godot/WORLD_DESIGN.md`): pine woods, the valley lookout, snowman / hare / bridge / shrine, the ridge, the first cabins.
- `assets/models/town_*.glb`: built by `cabin-keeper/blender/build_town.py`
  (`blender.exe -b --factory-startup --python cabin-keeper/blender/build_town.py -- godot/assets/models`).
- The town is Maplewood Falls (`scenes/town.tscn`, `scripts/town.gd`), built by `cabin-keeper/blender/town_map.py` (run by
  `build_town.py`; `--map <png>` also renders the plan from above): falls off a ridge, a river through town into a frozen lake
  with docks, Main Street over a stone bridge to the market square, curving lanes, a covered bridge, and the houses, cafe,
  bakery, post office, diner, library, town hall, chapel, mill and boathouse (outsides only, box colliders). The grocery,
  hardware store and record shop (`shop_*.tscn`, `shop.gd` `kind`) and the inn for sale keep their scenes; `town_map.py`
  writes `data/town_layout.json` (where they stand, colliders, lamps, trees, the walls round the town), which `town.gd`
  reads. Water meshes named `NoCol*` get no collider (`static_collision.gd`) and `shaders/town_water.gdshader`.
  `world.gd` streams it in (`TOWN`); `main.tscn` stays the check harness. `godot --path godot -- --inn --qa-town <dir>` saves views of it; add `--qa-snow` for close-ups of boot prints, paws and tyre grooves pressed into the town's and the road's snow, with and without the dented ring.
- `assets/models/cabin.gltf`, `people.gltf`: copies of `cabin-keeper/assets/*.json` (glTF JSON imports as is).
- `assets/fonts/`: Silkscreen (OFL, licence beside it).

## What the spike showed so far
- The 1.0 models import straight into Godot, node names intact, so outfits and hinge pivots carry over.
- A navmesh baked at load from the colliders is enough for a guest to find the inn's door and walk in.
- `CharacterBody3D` does not climb steps by itself; `player.gd` has a small step-up.
- Not tried yet: audio, the sky/snow/ice shaders, car doors, several guests at once, a shopkeeper, colliders made at
  import time instead of at load (`static_collision.gd` is the shortcut).

## GameState and the save (port PR 1)
`GameState` (`scripts/game_state.gd`) keeps 1.0's split: `GameState.g` is 1.0's `G` (the run, saved), `GameState.n` is `N`
(this night, from `fresh_night()`, never saved). Both are plain Dictionaries with 1.0's key names, so ported code reads
like the original (`GameState.g.coins`, `GameState.n.fire`). `fresh_game()` has `freshGame()`'s defaults plus every key 1.0
adds lazily (`G.x = G.x || ...`). `has_up(id)` is 1.0's `U(id)`, `day_start()` is `dayStart()`.
- Save: `user://save.json` = `{"version": 1, "g": {...}}`, written through `save.json.tmp` and a rename. Loading merges it onto
  `fresh_game()` like 1.0's `Object.assign(freshGame(), s)`, so a new key needs no migration; top-level whole numbers come back
  as ints. A format change appends to `MIGRATIONS` (entry i takes version i+1 to i+2; the version is `MIGRATIONS.size() + 1`).
  Saved on purchases for now; morning and quitting come with the PRs that add them. 1.0 saves are not imported, and the
  spike's old `{coins, bought}` save is ignored (warning, fresh start).
- Settings: `user://settings.cfg` (`ConfigFile`, section `settings`), 1.0's keys and defaults (`SETTINGS_DEF`: music, amb,
  sfx, sens, fov, bob, snow, hudOff). `load_settings()` / `save_settings()`; nothing reads them yet.
- The spike's coins and purchases are now `g.coins` and `g.up` (`up[id]` counts how many; 1.0 sets 1). The keeper starts
  with 1.0's 0 coins, so the town shop says "Not enough coins" until serving guests is ported.

## The inn's interior (port PR 2)
`inn.gd` frees the model's loose furniture and `inn_dress.gd` (`InnDress`) places everything 1.0's `dressCabin` and its neighbours place, at the 1.0 positions: bed, dining table with candle and two mugs (at the model's hidden markers), chairs, pantry, rug, cauldron, kettle, armchair and rocker (fabric recoloured), woodpile with real bark logs and its slatted shelter, supply chest, coat on its hook, coat tree, tree, wall clock, peg rail with scarf and hat, visitors' shelf, the three windows (frame, glass, frost shader `shaders/frost.gdshader`, `set_frost(level)`), curtains on each, string lights (room, porch edge, gable rakes), chopping block with the axe (`AxeOnBlock`), shovel (`ShovelByDoor`), porch skirt. Data is the `PLACES` table in `inn_dress.gd` (`lib:Model`, position, yaw, scale, gate, solid). Solid pieces get trimesh colliders (placed before `static_collision.gd` runs); decor does not block.
Upgrade pieces (cot, bench, stove, loft, plants, paintings, candles, garland, reading lamp, book nook, cat bed, spice rack, slow pot, firedogs, quilts, double windows, oven and bake set, gramophone) are placed and shown when `GameState.has_up(gate)` (`InnDress.refresh()`; a hidden solid piece stops blocking). `-- --all-up` shows them all (use it with `--shots`). Reputation pieces (sign, corkboard, herbs, plaque) wait for the reputation PR. The pile shows `n.pile * 4` logs. `sync_assets.mjs` now also copies furniture, decor, extras, items and props.
Left for later PRs: lights (pantry lamp, window glow, candle flame), pantry stock, painted picture canvases, drifts against the porch, curtains that draw, wiping frost, the quilt/pillow drape on the bed (the model's own quilt is kept). Usable now (`inn_use.gd`): E at a dining chair sits you down, E at the hearth feeds the fire (port PR 5, `fire.gd`). `--check` also walks every room (`inn_rooms.gd`: a navmesh path from the porch to twelve spots, and floor within reach of every `Usable`). Screenshots: `screenshots/inn_in_*.png`, `inn_out_*.png`, `inn_interior_sheet.png` (`-- --inn --all-up --shots <dir>`).

## Guests in town
A guest car arrives every 10-16 s into a free bay (never the one your wagon is in), the driver walks into the inn, the car leaves 20 s
later. Guest cars are solid (`AnimatableBody3D`), so your wagon bumps into them. Not yet: no queueing when all bays are full beyond skipping the visit.

## What the drive showed
- `VehicleBody3D` works for this: wheels must be direct children of the body; a positive `engine_force` pushes toward
  +Z, so the car (front = -Z) negates it. The model's wheel pivots copy each `VehicleWheel3D` transform, so they follow
  suspension, steering and spin for free.
- Trimesh colliders are one-sided by default: a wheel ray or a falling car went through the road until
  `backface_collision` was turned on (`static_collision.gd`).
- Headless runs in real time unless `Engine.time_scale` is raised; `--check` uses 4 (about 11 s for the road).
- Camera: runs in `_process` off `get_global_transform_interpolated()` with project physics interpolation on (the old per-tick camera stuttered). Tuning so far (`drive_car.gd`): top speed 40 km/h, engine 1900 N/wheel, full pull until ~60% of top speed then fading, steering 0.5 rad
  shrinking with speed, snow tyres `wheel_friction_slip` 4, low centre of mass, `wheel_roll_influence` 0.05. The autopilot
  reaches ~37 km/h on this road. The mouse orbits the camera while driving and it swings back after 1.5 s. Kevin's first lap: physics decent, too slow and no look-around (both fixed here), the rest
  keyboard still needs a human lap (what to tune: engine force, steering rate, camera lag `exp(-4 * dt)`).
- The keeper's car (2026-12-06): its own model, `keeper_car.glb` from `cabin-keeper/blender/build_car.py` (mustard 4x4 wagon, cream roof,
  wood rails, snow tyres with tread blocks, spare on the back, roof rack with a crate of firewood and skis, snow on roof and hood,
  dark tinted glass with seats and a wheel behind it; `DoorL`/`DoorR` hinge pivots, `HeadL/R`, `TailL/R` markers). Guest cars keep
  `Town_car`. Physics (`drive_car.gd`): 1100 kg, convex hull from the body's profile, springs at about 1.2 Hz (stiffness 14, the
  body sits on the wheels at the model's height), anti-roll bars (`ANTI_ROLL`), so on full lock at ~47 km/h it leans about 11 degrees and
  dips about 1.5 under the brakes; rear tyres grip a little less (1.25 vs 1.6) so the tail slides about 12 degrees on full lock at
  speed, and `_catch_slide` stops it from spinning. Three gears with a torque curve and a short shift pause; `rpm` and `gear` are
  there for an engine sound (none yet). The driver's door swings open as the keeper gets in or out. The chase camera trails on a
  soft spring and stays level, so the lean shows. Close-ups: `godot --path godot -- --inn --car-shots <dir>`; with
  `--road --shots <dir> --car-shots <dir>` it adds three side shots of the car on the move. Top speed 50 km/h (`TOP_SPEED` 14 m/s).
  `check_car.gd` (end of `-- --check`) drives it on a flat pad below the world and checks pace, wheel spin against road speed,
  lean, tail slip (2 to 35 degrees), brake dive and that it never tips.
- The keeper's car's parts (PR 147). Model nodes: `Hood` (hinge at the cowl, +X opens, ~1.05 rad) over a detailed inline four
  built in `cabin-keeper/blender/car_engine.py` (every part checked inside the bay and under the shut hood); `WiperL/R/Rear` (local
  Y is the glass normal, blade along +X; front sweep negative, rear positive); `Windshield`/`RearGlass` with UVs for
  `shaders/car_glass.gdshader` (Godot's UV.y runs down the pane); `Cargo` and `CargoSlot`; `PlateTextF/R` (the rear plate hangs
  under the bumper, clear of the spare). `car_parts.gd`: headlights at dusk or in fog/blizzard, glass snow and wipers, the hood
  (no driving with it up), the crate rocking on a spring, supply crates on the roof (`g.carCargo`, max 2, counted in
  `crates_owed`), the name on the plates (`g.carName`, E at the rear plate), paint and trim as Decorate categories (`Decor.PAINT_CATS`,
  shown only while the car is within 40 m of the inn). `car_trip.gd`: H horn (`RoadWildlife.scare`), rattles, a door that freezes
  once a night, R radio (`Sfx.radio`), a stall (fix under the hood) and a flat (fix at the spare) with a timing bar; never in check
  or screenshot runs, `-- --car-trouble flat|stall|door` forces one. `check_car.gd` tests them all after the drive.
- Car polish: a tailpipe under the rear right (`Exhaust` marker) breathes `ChimneySmoke.make_puffs` puffs while the engine
  runs (a grey set by day, a dim blue set after dusk; white unshaded puffs glowed like lamps). The tyres press grooves into the
  snow anywhere in the world (`drive_car._tracks`: every 20 cm a wheel rolls on ground snow, `SnowTrails.is_snow`, it presses a treaded groove with a rim from where it pressed last, `SnowTrails.press_tyre`). The rear-view
  mirror is live (`CarCockpit._mirror`: a SubViewport camera at `MirrorView`, near plane past the rear glass, rendered only
  while the driver's-seat camera is current). The engine bay and hood underside are `CarBay` grey, not black.
  L in the car switches the cabin (dome) light, which stays on parked until switched off (`CarCockpit.dome_on`). The speedometer
  sits lower (z .885, r .056) so the dash pad no longer hides its top, and the dials have their numerals (the labels had no text).
  `-- --inn --cockpit-shots <dir>` now also saves `inn_dome.png`, `inn_tracks.png` and `inn_exhaust.png`; with `--mitts` it also shoots the seated
  keeper (lap, passenger side, feet, console, door, from outside), and the road run adds `fp_lap.png` (looking down from the seat).
- Doors: the cream window frame over each front door is cut out of the greenhouse shell and parented to the door
  (`DoorLFrame`/`DoorRFrame` in `build_car.py`, split like `door_slabs`: a cut with no gap, a frame piece with a 9 mm gap),
  so it swings with the door; the cut stops under the rain gutter. `--car-shots` saves `car_door_shut.png` and
  `car_door_frame.png` close-ups. Getting out used to fling the car (up to ~96 m/s): the keeper's capsule was switched back
  on while the physics server still had it at the car's centre, inside the hull. Now the car and keeper ignore each other
  from getting in until the keeper is clear of the car for 0.3 s (`drive_car._exempt_from`/`_check_exempt`), and
  `get_out` moves the body on the server before the capsule comes back. `check_car_door.gd` (run by `--inn --check`
  before the drive) gets in and out twice, once rolling, and fails if the car moves faster than it was rolling.

## The keeper, hands and menu (port PR 3)
- `player.gd`: WASD walk, Shift run (x1.125), C toggles crouch (eye 1.62 m down 0.55, the body shrinks, half speed), head bob, field of view and mouse
  sensitivity read live from `GameState.settings` (`bob`, `fov`, `sens`). Sitting and standing ease the view over 0.55 s (1.0 `camBlendStart`; `blending()`).
  `eye_now` is where the eye rests (the checks read it, not `cam.position.y`, which the ease moves). The player makes its own camera current, because the
  wagon's chase camera used to win on scene load. Esc no longer frees the mouse: it opens the pause menu.
- Look-ray pick: `Usable.pick_point()` is its node plus `pick_height`; the Usable whose point the crosshair passes within `pick_radius` wins, otherwise the nearest in range (as before).
- `hands.gd` (`Hands`, child of the player): a transparent SubViewport over the world with its own camera and lights, so a held axe never enters a wall (1.0 `vmScene`).
  Hotbar from `g.hasAxe/hasShovel/hasRod` and `n.lantern`; `n.sel` is the held one, `n.handsFree` the empty slot. Wheel or Q cycles, X puts away, 1-9 pick. Mitten arms
  from `items.gltf` (`Item_arm_{f,m}_grip`): `SEATS_FP` holds are worked out from the model (`_seat_spec`, `_seat_contact`), the axe uses `_grip_frame`/`_follow_grip`, the
  shovel's two hands come from its ferrule, yoke and grip bar. Not yet: the swing, scoop and cast animations (chopping, shovelling and fishing PRs), the other `HANDS` holds
  (bowl, mug, crate...), `Item_arm_*_flat/_book`. `sync_assets.mjs` now also copies `items` and `extras` (gitignored).
- `tool_spots.gd` (`ToolSpots`, a child of the inn): the axe in the chopping block and the shovel by the door, E takes them (`g.hasAxe/hasShovel`), E puts the held one back.
  It draws a plain block only if the inn has none yet.
- UI: `ui/theme.tres` (Silkscreen from the project font, cream text, dark outline and shadow, no boxes, amber hover). `hud.gd` has the clock (`NightClock.clock_text()`, port PR 4), coins, prompt,
  hotbar, `note(text)` and the pause menu. `pause_menu.gd`: Esc pauses and shows sliders for sens, fov, bob, music, amb and sfx, which write `GameState.settings` and save it to
  `settings.cfg` when you let go or resume. The volume sliders do nothing until the audio PR.
- Check (`check_player.gd`, called at the end of the street scene's `--check`): the sit/stand ease starts and ends, the look ray beats the nearest prompt, crouch, picking up and putting back
  the axe and the shovel (prompts, `hasAxe`, mittens on the tool), the hotbar keys, and a settings change through the pause menu reaching `settings.cfg` and the camera's fov.
- Dev: `godot --path godot -- --inn --hands-shots <existing dir>` saves each held tool, the tool spots and the pause menu. Last run: `screenshots/port3_*.png`.

## Night clock, sky, lights (port PR 4)
- `night_clock.gd` (`NightClock`): 1.0's `N.day`/`N.time`/`skyHour()`. The afternoon runs at `DAY_HOUR` (40 s an hour) while closed and `DUSK_HOUR` (2.5 s) once the sign says Open; then the night runs 8 PM to 6 AM over `GameState.NIGHT_LEN`. `GameState._process` ticks it, so it keeps going on the road and in town. It runs only once a scene sets `n.live` (NightSky does) and pauses while a panel is open. The wall clock strikes through `GameState.hour_struck(count)`; the end of the night is `GameState.dawn` (the night-flow PR listens). `NightClock.hold` freezes the hour (screenshots, later the sleep cinematic). Also `moon_phase()`, `small_hours_cold()`, `clock_text()` (the HUD uses it).
- `sky.gd` (`NightSky`), added by `mountain_inn.gd` (the world root): `shaders/sky.gdshader` (1.0 `SKY_KEYS` colours by the hour, stars, moon with its phase, sun glow, cloud), moon or sun as the key light, ambient and fog. With the inn: the wall clock's hands and pendulum, window glow and the light it throws on the snow (both follow `n.fire`), and a placeholder E "flip the sign to Open" by the door until the night-flow PR models the sign. `fire_flicker(t)` is for the fire PR's hearth light. Not yet: weather (`cloud` reads `n.storm`, default .35), the clock's strike sound (audio PR).
- Check (`check_sky.gd`, after the player check in the street scene's `--check`): night 2 starts in the afternoon, closed and open afternoon rates, sky colours and moon/sun position by the hour, then a night at `time_scale` 120 strikes 9 to 6 once each, dawn stops the clock at 30, dawn is brighter and warmer than 8 PM, moonlight at midnight, the wall clock reads 6, and the clock never runs before a scene starts it. The check's fail-safe timer counts real seconds.
- Dev: `godot_console --path godot -- --inn --sky-shots <existing dir>` saves dusk, midnight, dawn, the stars and the hearth room at midnight. Last run: `screenshots/port4_sky_*.png`.
## Fire, wood, warmth (port PR 5)
- `fire.gd` (`Fire`, child of the inn): 1.0's `simulate()` fire, cabin and body warmth (`n.fire`, `n.cabin`, `n.body`), `smallHoursCold`, `storm()`, the hearth `Usable` (E adds a piece of `n.wood`, +22, a birch piece +34; with no wood it says so), flames and light that follow `n.fire`, an ember burst per piece, and the front door (E opens or shuts it; `n.doorOpen` cools the cabin; a shut door blocks the keeper only, on physics layer 32, and is kept out of the guests' navmesh). `Fire.set_fire(v)` and `set_door(open)` are for cheats and checks. `Fire.sky_hour()` uses `GameState.sky_hour()` once the night clock port has one.
- `chopping.gd` (`Chopping`, child of the inn; `yard = false` in the town spike, where the street is): E at the woodpile takes or stacks a log (`n.pile`, `n.log`, the pile of logs follows through `InnDress.refresh()`), E at the block sets the log on it (rolls `n.logKind`: knot 18%/30% in the cold, birch 7%), then hold E (or left click) to raise the axe, move the mouse to put the blade on the gold ring, let go to swing (`axe_radii`, `axe_sway`, the pad is drawn by `Chopping.AxePad`). Perfect or good splits in one blow, a miss takes `chops_needed()`; wood, streak rewards and `wood_cap()` as 1.0. Yard pines (`CHOP_SPOTS`, `Tree_yard1/2`): E with the axe in hand, `tree_hp()` swings, creak, fall, three logs lie in the yard (`n.gLogs`) and E picks one up (`n.log`). The wagon bay at the mountain inn keeps a pine off it (`clear_of`). Hands: `Hands.axe_pose` (1.0 `AXE_POSE`, hands.gd poses the pivot and offsets the hand), the carried `log` (a held key with the right mitten), the shovel's scoop pose (`Hands.scoop`).
- `porch_snow.gd` (`PorchSnow`, child of the inn): 1.0's `SNOWCELLS`: thirteen lumpy heightfield cells over the porch and path, a level per vertex, falling at the 1.0 rate (blizzard x2.6), `carve()` for one shovelful, hold left click with the shovel and look down to dig (`SCOOP_PACE` 1.75), per-area progress callouts, ALL CLEAR pays once (5 coins, then 2), `G.snow` is saved with every save and a new night starts from it unless it blizzards. Not yet: the snow shader and powder grain, footprints, the yard's drift heaps, the door drift, the notebook progress bar, sounds, quest events.
- Checks: `check_fire.gd` (fire dies with no wood, the hearth prompt, pile to block to a perfect and a missed swing, chopped wood feeds the fire, an open door cools the cabin, a felled pine drops three logs) and `check_snow.gd` (levels, fall, a bite, the keeper's own scoop, ALL CLEAR once, `G.snow` round trip, a blizzard). Both are called from `main.gd`'s chain after the player check. Screenshots: `screenshots/port5_*.png` (`-- --inn --shots <dir>`).
## Guests: arrive, sit, needs, leave (port PR 6)
`guests.gd` (`Guests`, a sibling of the Inn node that takes its transform, added by `mountain_inn.gd` in one line) runs the night's guests; each is a `Guest` (`guest.gd`, group `guests`) whose
local space is the 1.0 cabin's, so every 1.0 number (`SEATS`, `LOFT`, the door, the path) is used as is. Data tables are `data/guests_data.gd` (made by `tools/port_tables.mjs`).
- **Build:** `people.gltf` dressed like `makePersonGLB` (`Guest._dress`: coat, hat, hair, beard, glasses, parka or sweater, pants, boots, mittens; costumes and armour wait for the specials PR). Every joint uses XYZ euler order like three.js, so the 1.0 angles carry over. `Faces` (`faces.gd`) is `EXPR`, `emote`, `moodOf`, `liveFace` (blink, brows, eyes, smile, blush, open mouth) and `bodyLanguage` (hands to the knees, chest, chin, clapping, rubbing for the cold, by IK).
- **Moves:** `gait` (planted-foot stride), `path_walk`, `pose_sit_blend`, `reach_arm` (the 1.0 elbow search), `leg_ik` (rungs), `hip_lean`. Bags (`CARRY_*`): in the left hand on the way in, set down beside the seat.
- **The night:** `reset_guests()` picks the story traveler (`STORY_NIGHTS`) or made-up travelers (`generic_guest`), regulars from night 4, seats them by preference (`PREF`), and staggers their knock times. They walk up the path (`approach_door`), knock (E on them lets everyone at the door in, the door swings by itself), walk the `SEATS` route and sit. `make_needs` gives a meal plus one or two wishes (`NEEDS`), sometimes a food they cannot eat (`AVOID`); patience runs at 1.0's rates (cold depends on `n.cabin`); company counts when you stand or sit near.
- **Bubble:** `guest_bubble.gd`: a SubViewport on a billboard Sprite3D, one pixel icon per wish ringed green/amber/red by patience, a crossed-out ingredient for an allergy, and a speech bubble that types the words in. (Icons are preloaded: a texture first loaded inside `_draw` renders white.)
- **Serving (the API the cooking PR uses):** `guest.receive(kind, dish = null) -> bool`. `kind` is a dish key or `"food"` for a bowl (`dish` = `{dish, tier, ings, cold, full}`), or `cocoa`, `cookie`, `blanket`, `cat`, `music`. A bowl puts a bowl in their lap and a meal animation runs (scoop, lift, look round, tip the bowl for the last), then `go_to_sleep()`.
- **Sleep:** the cot (`lie_down`, quilt `SleeperQuilt`), the loft (hat off, walk to the ladder, climb rung by rung with `reach_arm` and `leg_ik`, over the beam, sit on the bed, lie back; too tall for the low roof and they doze in the chair), or the chair. Zs rise; the morning's `settle()` rates everyone (`rate_guest`: stars from warmth, wait, meal, wishes, room, path) and pays the tips into `g.coins` (also `starSum`, `ratings`, `guestsServed`, the journal and regulars); `rep_tier()` is `repTier`.
- **Hooks:** guests read `n.time` (PR 4; until it runs they count real seconds), `n.open` (door sign, default open), `n.cabin` (default 62), `n.storm`, `n.snowedIn`, `n.cat_pos` (Biscuit), `n.convoOn` / `n.tutRunning` (freeze patience), `n.frontFrosted`. Speech is a plain bubble; conversations (PR 12) replace it.
- **Not ported yet:** warming hands at the hearth, the porta-potty and sauna walks, the aurora, coats on the pegs, pairs and arguments, uniques, specials and arcs (PRs 12-14 and 17); the hanging-bag lap carry for Chef Auguste. The tutorial gate on night 1's first knock waits for PR 20 (the first guest knocks on a timer).
- **Check** (`check_guests.gd`, last in the street scene's chain): a guest on the road refuses a bowl; two guests (cot and loft seats) reach the porch and knock, the prompt reads "let ... in", they take the seats (position, thigh and knee angles, facing), the suitcase is set down, patience runs down, a bowl is taken once (not twice), an onion in the bowl of a guest who cannot eat onions is an allergy, cocoa is taken, they finish and sleep (cot: lying at the 1.0 spot, quilt over; loft: up at the bed), and `settle()` pays tips and ratings. `main.gd` now waits for it before printing CHECK OK.
- **Dev:** `godot --path godot -- --inn --guest-shots <existing dir>` plays four guests through knocking, sitting, eating, the ladder and sleep, saving close-ups (`screenshots/guests_*.png`).
## Cooking (port PR 7)
`scripts/cooking.gd` (`Cooking`, child of the inn, 1.0 coordinates) stocks the pantry shelves with the Blender ingredients and a Usable per
ingredient; E fills the basket (`n.basket`, `n.veg`, a held "veg" in `Hands.carried`), E at the cauldron tips it in (`n.pot`,
`n.cook`, the 35 s timer, boil, `readyT` 110 s to lukewarm), ladles bowls (`n.bowl`, `spareBowls` for packs, "bowl" in
`Hands.carried`), F drinks one (+35 body). `pot2` is the slow pot (upgrade `pot2`). The soup is a rippling disc shader with bubbles
and bits; the ladle is `Kitchen_ladle` from `kitchen.glb` (`blender/build_kitchen.py`). `scripts/stir_game.gd`: hold E at the pot,
circle the mouse, keep the needle in the gold; let go after a good stir to season (salt, then herbs: E or click in the gold). Bowls
are served through a Usable on every node in group `guests` that calls `guest.receive("food", {dish, ings, q, sp, cold, tier})`.
`Hands.item_name(k)` gives hotbar names (a String or Callable per carried thing).
Check: `scripts/check_cooking.gd` (in the `--check` chain after the player check) cooks plain, good and perfect pots, serves a
stub guest, drinks, tips out a cold pot and runs the slow pot. Screenshots: `godot --path godot -- --inn --cook-shots <dir>`.
Run it: `godot --path godot --debug -- --inn`.

## The shop and upgrades (port PR 10)
`data/upgrades_data.gd` (`UpgradesData`) is 1.0's `UPGRADES` (41 upgrades, five categories) with the 1.0 ids, names, prices, wording
and `need`; `cost()` applies the peddler's 40% off (`g.sale`). `ui/upgrade_board.gd` (`UpgradeBoard`, added by `mountain_inn.gd`
in one line): **B** opens "Fix up the inn" in the cream pixel font with the soft glow and no boxes; Esc or B closes. `buy(id)` takes the
coins, sets `g.up[id] = 1`, makes a recipe upgrade the current recipe, saves and calls `InnDress.refresh()`. The props appear
through `InnDress.PLACES` gates (the yard ones are the Blender `Prop_feeder`, `Prop_icehut`, `Prop_telescope`, `Prop_innsign` with its
lit lantern, `Prop_sauna` and `Decor_woodsled` with its three logs); `_lived()` makes the stockpot 20% bigger and the copper kettle
copper. Effects live where each system reads `GameState.has_up(id)`; the ids not read yet are listed in the PR's Status.
Check: `check_upgrades.gd` (in the `--check` chain after the cooking check) buys all 41 by cheat. Screenshots:
`godot --path godot --debug -- --inn --all-up --shots <existing dir>` (the `up_*.png` ones). Play: `godot --path godot --debug -- --inn`, F9 for coins.
### Cocoa, cookies, mugs and quilts (port PR 8)
`scripts/cocoa.gd` (`Cocoa`, child of the inn, after `Cooking`) is the sweet side of the kitchen, with 1.0's numbers and lines:
the kettle on the hearth (`n.kettle` empty, heating, ready; `n.kheat`; boils on a fire of 20+, twice as fast with `kettle2`), E held
at a whistling kettle pours (`cocoa_pads.gd` pour pad: mouse up tips it, let go on the gold line; a guest who wants cocoa may
want it to the brim), a perfect pour starts the marshmallow drop (three, one maybe golden: deluxe cocoa), cookie dough on the
kitchen table (`n.dough`, six scoops on a swinging scoop, kinds from the cookie upgrades), the Dutch oven (`n.oven`, needs a fire
of 25 to bake, 15 to brown; golden window with a ding; crisp if left), and the quilt from the chest by the door (`n.blanket`).
Held: `Hands.carried` "cup", "dough", "cookies", "blanket" (mittens as in 1.0 `HANDS`). F sips cocoa (+22/40/50/60 body) or eats a
cookie (+15). Guests get a gift Usable that calls `receive("cocoa" | "cookie" | "blanket")` and says 1.0's lines; a cookie's
tip is +2 for their favourite (`cookie_fav`), +1 perfect, -1 crisp. `scripts/guest_quilt.gd` drapes the quilt on a guest (rays
against what they wear, plaid, black binding) and a lap corner over the knees. Left for other PRs: steam, whistle, hearts, coin flies,
sounds, quest events, the cat and a spill.
Check: `scripts/check_cocoa.gd` (after the cooking check): kettle, perfect pour, deluxe cocoa to a stub guest, F sip, six perfect
scoops, bake, golden cookies to a guest, the chest quilt on a real guest. Screenshots: `godot --path godot -- --inn --cocoa-shots <dir>`.
## Night flow and the morning (port PR 9)
`scripts/night_flow.gd` (`NightFlow`, a child of the scene that has the `Inn`, `Player` and `Guests`; `mountain_inn.gd` adds it in one line) is 1.0's "Night flow".
- **The plan:** `night_events.gd` (`NightEvents`) holds `EVENTS`, `CHALLENGES`, `make_plan(night, prev)` and `challenge_done(guests)` with 1.0's numbers and lines. `GameState.g.plan` is `{night, event, challenge}` (null when none); `apply_plan()` copies it into `n.event`, `n.challenge`, `n.storm` (= `Fire.storm()`, which reads the event), `n.open` (only the tutorial night starts open) once per night (`n.planned`), so a trip to the road and back does not roll it again. `NightSky.cloud()` is 1.0's `skyCloud()` (storm number, fog is all cloud).
- **Events:** power cut (`outage`: the string lights go dark and seated guests get `needs.cold` partway through, back before dawn; `NightEvents.power_on()`), drifting snow (a heap at the door, E digs one scoop of four, `n.drift`), the late traveler (`late`, and the lantern sign upgrade `innsign`: a cold guest for a free seat). Blizzard, wind, calm, clear and fog act through `Fire.storm()`, the porch snow rate and the fog arrival delays that already read `n.event`.
- **The door sign:** `Item_opensign` (Blender, `build_items.py`) hangs on the door's hinge; E flips it (`open_for_the_night()`: sets `n.open`, which starts the clock). Every night starts closed, as in 1.0. The bed is a Usable too: It works any time; before every guest is fed and 9:30 PM (`SLEEP_AFTER`, `can_sleep()`) it says "sleep early" and why.
- **Turning in:** `end_night(bed)` runs from the bed or from `GameState.dawn` (if you were on the road when the night ran out, the inn does it on arrival). It sets `n.over` (stops the clock), `n.convoOn` (freezes the guests) and plays 1.0's cinematic with its own camera: lie back and look at the ceiling, fade, the night from the yard (the camera tilts over the roof, `NightClock.hold` carries the hour, `NightSky.cloud_hold` the cloud, the fire burns down), dawn from the porch rocker. A night that runs out skips the bed and has a short time-lapse.
- **The morning:** `morning_tally.gd` (`MorningTally.run(guests)`) is `showMorning` without the screen: `Guests.settle()` pays the tips, then the bonus challenge, trust, the cat's news, guest-book milestones, the next plan (the forecast), a letter from an old guest (`g.mail`), each guest's memory and review (`g.reviews`). Other systems add `[tag, text]` lines to `n.news` before the morning. `ui/morning_screen.gd` (`MorningScreen`) shows the ledger and its buttons; "Light the fire for night N" is `next_night()` (night + 1, save, `fresh_night`, new guests, snow reset, door shut). The shop PR sets `morning.has_shop = true` and connects `morning.shop`. After the solstice (night 21) it shows 1.0's ending with "Keep the inn open" and "Start a new winter".
- **Saving:** `start_night` and the tally call `GameState.save_game()`. A save written in the morning has the next night's plan and the new night number comes with the button.
- **Not ported yet:** favours and the peddler's sale (shop PR), the fish pail's news, arcs and keepsakes (story PRs), the aurora, the solstice tree, the mug in your mittens at dawn, porch and pantry lamps going dark in the power cut, sounds (audio PR), hold-to-dig with the shovel.
- **Check** (`check_nightflow.gd`, in the street scene's chain before the sky check): the plan tables, storm and cloud per event, then nights 3, 4 and 5 back to back: a power cut ending in bed, a drift ending when the clock runs out (`dawn`), a late traveler ending in the real cinematic, each with the ledger and the next button; then a save round trip.
Run it: `godot --path godot --debug -- --inn`, flip the sign by the front door, light the fire; the bed on the right turns in once everyone is fed.
Screenshots: `godot --path godot -- --inn --night-shots <absolute dir>` saves `night_sign_closed/open`, `night_blizzard`, `night_drift`, `night_dawn_porch` and `night_morning`.

## Conversations and quests (port PR 12)
- `scripts/conversations.gd` (`Conversations`, under Guests as `convo`): 1.0's subtitle conversations. Steps: `"(mood) text"`,
  `{you}`, `{ask: [[reply, [steps]]]}`, `{do: Callable}`. E, Space, Enter or a click advances; 1-3 or W/S then E picks a reply.
  While on, `GameState.ui_open` stops the keeper, `n.convoOn` freezes patience, the view eases to the speaker's head.
- `scripts/quests.gd` (`Quests`, static): `event(type, info)`, `talk(g)`, `pull(key)`, `mark(g)`, `key_of(d)` (Saga uses Sven's
  line). State in `g.quests[key] = {s, st, prog, night}`; a finished line sets `g.friends[key]` (+.5 stars).
- Data: `data/quests_data.gd`, generated by `tools/port_tables.mjs` (UNIQUES, PARTNERS, REGULAR_CHARS, QUESTS, SMALL_TALK).
- `Guests.reset_guests` brings a resident (more often with a step pending) and now and then a regular character; `_record`
  counts `g.met` / `g.metNight`. A "!" or "?" Label3D floats over a resident's head (above the wish bubble when it shows).
- Hooked: bowl, cocoa, cookie, blanket, need (`Guest.receive` / `need_done`), chop (`chopping.gd`), clear (`porch_snow.gd`).
  Waiting for their PRs: wipe, fish, pet, crate, porch; the notebook's Quests tab (PR 18); costumes for regular characters.
- Check: `check_quests.gd` runs Bram's line end to end by events. Shots: `godot --path godot -- --inn --quest-shots <dir>`.

## The pond and fishing (port PR 16)
`scripts/pond.gd` (`Pond`, a child of the inn like `Chopping`, 1.0 cabin coordinates): the ice sheet with its hole
(`shaders/pond_ice.gdshader`: powder streaks, clear black ice, cracks, shore frost, slush round the hole, the hole cut by `discard`),
the open water (`shaders/pond_water.gdshader`: layered noise, Fresnel mirror of the sky, spruce line and moon, lantern and brazier
glints, rings at the dock posts and stones, `Pond.ring(x, z, amp)` for rises, bites and the bobber), the shore stones, reeds and stump
from `pond.gltf` (synced by `sync_assets.mjs`), the dock with its lantern (`OmniLight3D` on `DockLamp`), Ada's rod rack (E takes the
rod: `g.hasRod`), the brazier (E lights it with a log: `n.brazier`, warms the keeper near it) and the fish pail by the pantry
(`g.fishBag`, `take_fish`, `sell_fish`, `sell_all`). `scripts/fishing.gd` (`Fishing`): E at the water casts, a nibble is only a
nibble (E then scares it off), E on the bite sets the hook, then the reel: move the mouse to keep the ring over the fish, hold E (or
the left button) to wind in, too far or too hard and the line snaps, the green zone fills the bar (`need` seconds); the rod and bait
upgrades widen the green and speed up bites. A catch goes in the pail and `g.fish`; 6% of the time it is a find (boot, bottle,
Emil's watch). `data/fish_data.gd` is `FISH_TYPES` and the bite weights (storm, hour, event, bait). The pail feeds the cooking
basket (`ing_prompt("fish")` in `cooking.gd`).
Left for other PRs: `Quests.event("fish")` and Old Halvard's `halvardSell` conversation (PR 12, TODO lines in `fishing.gd` and
`pond.gd`), fish portraits and the Fish notebook tab (PR 18), steam, splashes and sounds (particles and audio PRs), shore snow
drifts and the pond-garden pines (PR 15).
Check: `scripts/check_pond.gd` (after the fire check): rack, cast, autopilot reel lands a fish, a far cursor snaps the line, a find,
selling, the pail to the basket, the brazier. Screenshots: `godot --path godot -- --inn --pond-shots <dir>`.

## Biscuit the cat (port PR 11)
- `scripts/cat.gd` (`Cat`, a child of the inn, 1.0 cabin coordinates): the brain from 1.0's `catBrain`/`catDecide`/`catHelper`.
  She naps, wakes and stretches, picks a spot by need and the night (rug, bed, window sill, rocker, cat bed, pot, door mat),
  hops up and down, follows you, rubs your legs, climbs in your lap, does the zoomies, notices a knock, a freezing guest, a
  dying fire and a ready pot, and brings finds (`FIND_LINES`). The floor she can walk is a 0.1 m grid built once from the
  physics world (`is_free`, rebuilt when the upgrades change), so any furniture the inn places is avoided; routes use the 1.0 waypoints.
- `scripts/cat_rig.gd` (`CatRig`): `cat.gltf` driven from the pose blend (`POSES`, gait, hops, head look, blinks, ears, tail wag).
- `scripts/kittens.gd`: `g.kittens` of them (the model at .48) trail, nap beside her or potter; E names the nearest. The night
  flow sets `g.kittens` and calls `Cat.sync_kittens()`.
- E taps pet her (`pet()`: counters, hearts, guests near her get `pet_near` and the "cat" wish; six pets in 15 s and she huffs
  off, trust drops). Hold E for 0.75 s (the bar after 0.22 s) to pick her up; she rides in front of your camera with your
  hands empty. E on a seated guest sets her down beside them (the "cat" wish), E elsewhere puts her down. A guest who wants to meet
  her makes E an immediate pick-up.
- Writes `GameState.n.cat_pos` (world) every frame for `Guests`. `Quests.event("pet")` is a TODO in `Cat.petted()` until PR 12;
  sounds wait for the audio PR.
- **Check:** `check_cat.gd` (prints `cat ok`): `n.cat_pos`, the floor grid, three pets, window sill and back to the rug,
  pick-up and introduce to a stub guest, the hold bar, a kitten petted and named.
- **Dev:** `godot --path godot -- --inn --cat-shots <existing dir>` poses her for close-ups (`screenshots/cat_*.png`).

## Visitors outside (port PR 14)
`scripts/visitors.gd` (`Visitors`, added by `mountain_inn.gd` in one line, in the inn's frame like `Guests`) hosts four things.
**Crates** (1.0 "Supply crates"): `G.crates` lie by the porch steps (`CRATE_SPOTS`), E picks one up (`n.crate`, held through
`Hands.carried["crate"]`, palms flat on its sides), E at the pantry unpacks it (+4 `G.stock`, `quest_event("crate")`);
`buy_crate()` is the shop's 12-coin order (a Supplies row on the B board via `Visitors.supply_row`, three crates at most).
**Hob Larkin** (`mail_carrier.gd`): on order he walks up the road pulling the `Prop_mailSled` on its rope, unloads every crate by
carrying it (bend, lift, carry, set down; his mittens stay on the crate through `Guest.reach_arm`), says his line, takes a bowl
(a 5-coin tip) and goes home. **Porch visitors** (`porch_visitors.gd`): the polar bear (fish), reindeer or rare Rudolph (carrot)
and the Yeti (a bowl) wait at the foot of the steps (`KINDS`); hold the food, look at them, E; the animals stoop to eat in the
snow (`quad_stoop`, `stoop_for` from the model), the Yeti drinks the bowl with both hands, they pay and leave
(`quest_event("porch")`). Animals walk with `quad_gait`; Hob and the Yeti are `Guest` bodies (`make_person`, costumes via
`apply_costume`). **Footprints** (`npc_prints.gd`, `NpcPrints`): boot, paw, hoof, bare-foot and the snowman's round dent
(`Visitors.hop_gait`, called from `Guest.gait` for the `snowman` costume), one MultiMesh per kind; each foot landing prints in
porch/path snow (`PorchSnow` cells, none on bare boards) or on the yard ground, fades as snow falls, and emits
`NpcPrints.stepped(pos, volume)` for the audio PR. Cooking's pantry prompts step aside while you carry a crate.
Check: `scripts/check_visitors.gd` (after the guests check): two orders, Hob unloads, a crate is carried and unpacked, soup tip,
all four porch visitors fed, the snowman hops, prints counted. Screenshots: `godot --path godot -- --inn --visitor-shots <dir>`.

## Story beats and specials (port PR 13)
`scripts/story.gd` (`Story`, a child of `Guests`: `guests.story`) holds what 1.0 adds around the guests; its tables are
`data/story_data.gd`, generated by `tools/port_story.mjs` (ODDBALLS, SPECIALS, ARCS, KEEPSAKES, ADA_NOTES, COMPANIONS,
GROUP_LINES, REMARKS and the chat tables; `STORY_NIGHTS`/`TRAVELERS` are PR 6's). `reset_guests` calls `start_list` (the
traveler's partner; on the solstice or a reunion, friends whose gifts you have come back), `extras` (Dot or Inge, an oddball,
a special visitor), `make_group` (couples, parent and kid, rivals) and `seat_groups`. A story traveler's bowl gets their thanks
and gift (`Story.fed`, from `Guest.receive`); oddballs run `odd_fx` after it; specials hand over their gift on the first hello
(`greeted`) or in the morning, onto the visitors' shelf (Hob's post box and the Yeti's cast call `visitor_gift`). `advance_arcs`
and `record_*` run from `Guests._record` (arc stages, Ada's globe, Marit's photograph, a keepsake from the best guest).
Between guests: remarks (`remark_for`), chats, quarrels you can settle by talking to one of them (`mediate`), all slower as the
winter goes on (`chatty`). `scripts/story_props.gd` builds the shelf cubbies, mantel keepsakes, Ada's note (E reads the night's
letter as notes, not a letter box), Dot's parcel, Inge's painting (a block-colour version of 1.0's canvas) and Rowan's sword.
`check_story.gd` covers a story traveler's gift, a special's shelf gift, an arc, an oddball, a keepsake, a chat and quarrel,
groups and the solstice friends. Voice clips are not used yet (audio PR). Shots: `godot --path godot -- --inn --story-shots <absolute dir>` (`screenshots/port13_*.png`).

## Decorating and movable decor (port PR 19)
B (upgrade board) -> Decorate opens `ui/decor_screen.gd`: eight tabs (walls, floor, furniture, fabrics, cabinets, shelf and table wood, rugs, curtains),
one finish per row with a paint chip, the cabin framed on the left (the camera glides to each category's `view`, shifted left of the panel).
Pointing at a row or focusing its button puts the finish on the cabin, leaving the list takes it off, the button buys or uses it; the first finish
of each category is the original look and free. `data/decor_data.gd` is 1.0's `DECOR` table (`node godot/tools/port_decor.mjs` regenerates it).
`scripts/decor.gd` (a child of the inn) keeps a copy of every material a category repaints (`targets`, `apply`): a plain finish tints the copy, a
patterned one swaps in `shaders/decor.gdshader` (1.0's `decorShader`: grain, wash, paint, check, tile, stone, marble, plaid, tweed, cord, brick,
carpet, slab, drawn in the inn's space so models need no UVs). Saved in `g.decor = {own, sel}`. The same script holds `DECO_MOVE`: E on a potted plant
picks it up (it rides on the camera), G sets it on a level spot inside the cabin (`spot()`), saved in `g.decoAt`, and dawn puts a carried one back;
the two paintings (`paint_landscape`, the lake and the dusk ridge, drawn into an `Image`); and the curtains (E draws or opens one, `g.curtains[i]`,
colour is the `curt` category). Curtains and plants are only offered while the crosshair is on them.
Check: `scripts/check_decor.gd` (after the upgrades check): table sizes, a too-dear finish refused, preview then clear, buy (coins and save), a patterned
and a plain finish on the right materials with the porch untouched, the panel opens, previews and closes, a plant is picked up, set down and
saved, a curtain draws shut, both paintings have pictures. Screenshots: `godot --path godot -- --inn --shots <dir> --decorated --all-up`.

## Outbuildings (port PR 17)
Each is its own script, a child of the inn (so 1.0's cabin coordinates apply), added in `mountain_inn.gd`; their models are placed by `inn_dress.gd`.
- `scripts/potties.gd` (`Potties`): two booths on the porch's left (the second is upgrade `potty2`). `Potties.tick_guest(g, dt)` is the one hook in
  `Guest.tick`: a seated guest who has sat 12 s and wanted it (`loo_want`, 50 %) sets off at 2.5 % a second, picks the clean nearest booth, and walks
  out of the front door (`Fire.set_door` opens it as they reach it and shuts it behind them, only a door they opened), round the porch and the
  corner; the booth door swings, the sign goes red, they come back and sit. Visits are counted in `g.potty`; after 3 a booth gets flies and wants a
  scrub (look at it, E); a guest who finds it grubby says so, `loo_yuck` takes half a star in `rate_guest`. A warm lamp over the booths.
- `scripts/sauna.gd` (`Sauna`): E at the door lights the stove with a log (`n.sauna`, smoke from the pipe, warm window, lantern and light), then E
  takes a sauna: fade, `n.body` 100, `n.saunaHot` 75 (`fire.gd` keeps you warm outside while it runs down). While steaming, E at the pond's hole is the
  cold plunge (`g.plunges`, `n.cozy` 150, rings on the water). A guest may go for a steam while it is lit, the same walk with the sauna as the booth
  (`g.sauna`, +half a star).
- `scripts/scope.gd` (`Scope`): E at the telescope sits you at the eyepiece (`Scope.fov` narrows the camera to 16 degrees, `Scope.sens` slows the
  mouse, `shaders/scope_ring.gdshader` is 1.0's dark ring; E or walking stands you up). Ada's six constellations (`CONSTS`) turn with the sky dome's
  stars (same pole, `-uRot`); swing one close and it shows, hold it in the middle 1.1 s and it is found (`g.consts`, saved). Cloud and daylight hide them.
- `scripts/icehut.gd` and `scripts/puffs.gd`: the hut's stovepipe smoke; `Puffs.make` is the small particle emitter the sauna also uses until the
  snow and yard PR (15) brings the 1.0 smoke sheet.
Check: `scripts/check_outbuildings.gd` (after the upgrades check): a guest takes the clean booth while the first is dirty (door opens and shuts, sign goes
red, visit counted, back in the seat), another goes for a steam, a scrub, the keeper's sauna and plunge, the hut smokes, the telescope narrows the
view and finds a constellation, daylight hides them.
Not here: the notebook's star pages (PR 18), the sounds (PR 22), the tutorial lesson cards (PR 20), the sauna's yard-scrap hiding (PR 15).
## Snow and the yard (port PR 15)
- `snowfall.gd` (`Snowfall`, under the inn) + `shaders/snowfall.gdshader`: 1.0's three snow layers (`SNOW_L` 140 near, 6500 mid, 3200 far) in ONE quad mesh animated on the GPU; the CPU only eases the weather (`Fire.storm()`, tonight's event, the Snowfall setting) and integrates the wind (`SNOWWIND` is `Snowfall.wind`/`amt`/`speed`). Four flake shapes in a procedural 2x2 sheet (`Snowfall.flake_sheet()`), tumbling, spin, porch-lamp warmth, near flakes fade at the lens and only show outdoors or with the door open.
- `shaders/snow.gdshader` + `snow_look.gd` (`SnowLook`): 1.0's `snowShader`: world-space colour drifts, grain, window light pooling on the snow (`snowSpill`, fed from `n.fire` and the open door), cool sky bounce. Applied to the yard's `YardSnow`/`DriveSnow`, the porch and path cells, the drift heaps, and, as world.gd streams them in, the road's and the town's snow (SnowLook watches every mesh entering the tree; ground snow per `SnowTrails.is_ground` gets mode 1). The crust texture is a procedural grain, not 1.0's canvas texture.
- `drifts.gd` (`Drifts`): 1.0's 26 drift heaps (`pileGeo`), same rules (never on the porch, path, driveway or bay). Not yet: digging them with the shovel and the overnight refill.
- `keeper_prints.gd` (`KeeperPrints`): the keeper's boot prints, one per stride, through NpcPrints' "boot" kind (so they fade, ride the porch snow and clear where you shovel).
- `forest.gd` (`Forest`): `FOREST_DECOR` with 1.0's seed (`rng(2412)` mulberry32) and placement rules, one MultiMesh per kind and shadow setting, trunk colliders for the nearest ring; the driveway and the wagon's bay are kept clear (2.0 only). Replaces the spike's random pines in `mountain_inn.gd`.
- `outside_props.gd` (`OutsideProps`): rocker, boot mat, icicles, chimes (sway with the wind), shrubs, boulders, signpost, grass tufts and branches at the 1.0 spots (the boulder in the wagon's bay is skipped). Rocker is not yet a seat (porch seats come with the notebook/sitting PRs).
- `chimney_smoke.gd` (`ChimneySmoke`): the storybook cloud puffs (`SMOKE_TEX` redrawn in code, 2x2 sheet of lumpy clouds with a lit crown), warm leaving the chimney, cooling to grey-blue, leaning with the wind; `make_puffs()` is for the ice hut and sauna stovepipes.
- `birds.gd` (`Birds`): four chickadees (perch, forage on the snow, Catmull-Rom flights with bounding wingbeats, flush when you walk up, crouch or sit to get closer, roost in a blizzard or 1-4 AM) and the snowshoe hare. No sounds (audio PR).
- `bonfire.gd` (`Bonfire`): the fire pit at `PIT_AT`; E with firewood lights it (`n.pit`), light, flames and embers, `near(pos)` for the 3.2 m warmth. The body temperature hook is the fire PR's to read.
- Check: `check_yard.gd` (footprints appear, the woods have 1.0's trees and none in the yard, drift heaps are placed, snowfall density and wind follow a blizzard versus a clear night, the chimney smokes, the bonfire lights with a log, a bird flushes when the keeper comes near). Screenshots: `screenshots/port15_*.png`.
## The keeper's notebook (port PR 18)
J raises the journal in both mittens (`scripts/notebook.gd`; Esc or J lowers it). It lives in the hands' own world (`Hands.view_root()`), so it never enters a wall, and the held tool drops out of view (`Hands.drop`). Tabs: Jobs (tonight's chores, challenge and the next job on the left, guests and their wishes on the right), Recipes (one page per dish, then cookies, cocoa, pantry), Notes (what just happened, newest first, then the controls), Logbook (every character, a "?" until met, portraits rendered from their own models by `nb_portraits.gd`), Quests and Fish (sell one or the whole pail to Old Halvard: two clicks, the first arms the button). The Stars tab joins with PR 17 (`CONSTS`).
- Turning: A/D, the wheel, E, dragging the page sideways, 1-6 or Tab for tabs, or click a tab. The turning sheet is a 24-segment strip bent in `shaders/nb_sheet.gdshader` (1.0 `nbBend`).
- Pages are SubViewports (`NbPaper` under `NbPage`, drawn in 1.0's 768 x 1076 page pixels at 2x); `NbInk` has the pen helpers (`rule`, `wraps`, `box`, `tick`...), `NbContent` the lists (1.0 `nbJobs`, `nbGuests`, `needInfo`, `nextJob`).
- `HUD.note(text)` writes into the Notes while a notebook exists (the top-of-screen pop-ups are gone). Jobs the game marked done tick themselves off while you look (`n.nbTicks`); the notebook never decides one is done.
- `chore_icons.gd`: the top-right survival warnings (fire out, door, knocking, drift, cold pot, path), 20px pixel icons, no text.
- `-- --check` runs `check_notebook.gd`: open, every tab draws, a page turns, a toast lands in Notes, a job ticks, a ray finds each tab, selling takes two clicks, Esc closes.
- `-- --inn --nb-shots <dir>` saves a screenshot of every tab and the page turn (`screenshots/notebook/`).
- Known gaps: new lines fade in instead of being clipped as they are written; no "new note" ping (the key-hint strip is not ported); the logbook lacks the specials, arcs and the Yeti until PR 13; the handwriting font is the system's "Segoe Print"/"Ink Free" where it exists.

## Tutorial, lessons and the guide (port PR 20)
- `scripts/tutorial.gd` is 1.0's `updateTeaching`: the first night's ten steps (`TutorialSteps.tut`), a walk-through the first time a guest has each kind of wish (`wish`, `g.wishTaught`), and later lessons (`lessons`) that wait until they matter. A lesson that times out comes back four minutes later and is dropped after three tries (`g.learnTries`). T taps skip a step, holding T (0.7 s) skips everything. Steps read real game state (`n.fedFire`, `n.petted`, `n.splits`, guest states...), so a step ticks off when the real action happens.
- The card and the edge arrow are `scripts/tutorial_card.gd` (1.0 `.tutcard`, `.tutarrow` numbers in its header comment); the amber marker is `Item_marker` with an amber light riding it. `scripts/tutorial_steps.gd` holds the tables with the same wording as 1.0. Lessons for systems not ported yet (notebook, frost, mail, porch visitor, potty, sauna, lantern set-down) stay in the table and are skipped (`TutorialSteps.NEED`, `Tutorial.have`); add the system's script name to `Tutorial.FEATURES` and its flag hook when it lands.
- Ada's note on the mantel (`n.readNote`) is a `Usable` here until the story PR gives her a voice.
- The Guide page is `ui/guide_screen.gd` (a child of the pause menu: Guide button), with `data/tutorial_data.gd` (`tools/port_tutorial.mjs` copies GUIDE and ADA_NOTES from 1.0). "Show me again" calls `Tutorial.remind`, "Replay the tutorial" calls `Tutorial.replay`.
- Hooks in other scripts: `guests.gd` (first guest of night 1 waits for the lesson, patience frozen while the tutorial runs).
- Check: `check_tutorial.gd` (runs in `-- --check`). Screenshots: `godot --path godot -- --inn --tutorial-shots <absolute dir>` (card, edge arrow, guide).
## Audio (port PR 22)
- `scripts/audio.gd` is the `Sfx` autoload. Buses Master (x.9 like 1.0), Music, Ambience, SFX, Voice; the pause menu and title sliders write `GameState.settings` and `Sfx.apply_volumes()` (every frame) maps them: music bus = slider x .55 (tracks play at 1.1x, 1.0's numbers), ambience and effects = slider, and a slider at 0 mutes its bus.
- Entry point: `Sfx.play("chop")`, `Sfx.play("step_out", pos, vol)` (a Vector3 plays it positionally), `Sfx.step(pos, soft, run, vol)`, `Sfx.voice(base)` (talking blip on the Voice bus), `Sfx.clock_strike(n)`. Other scripts make only these one-line calls.
- Beds and events once `n.live`: the night's music (the three mp3 tracks, random start, in turn), the fireplace loop (volume follows `n.fire`, distance and indoors/outdoors as in 1.0), the wind loop (1.0's windGain), gusts, beams, owls, wolves and the kettle whistle with 1.0's timers, and the wall clock striking on `GameState.hour_struck`.
- `tools/bake_sfx.mjs` (`node godot/tools/bake_sfx.mjs`, needs Edge or Chrome) cuts 1.0's `env/noiseHit/tone/grain/woodTap` and `SFX` out of `cabin-keeper.html` and renders each sound several times through an `OfflineAudioContext` to `assets/sfx/baked/<name>_<i>.wav` plus `index.json`. These files ARE committed (the rest of `assets/sfx/` is not). WAV, not ogg: there is no ogg encoder on the dev machines; swap the extension in the bake and in `audio.gd` if one turns up.
- Hooked so far: footsteps (keeper by surface, NPCs from `NpcPrints.stepped`), chop/split, the door, soup and cocoa sips, cookie munch, serving, stirring bubbles, coins at the morning tally, casting and the bite, the cat's meow and purr, the clock strike.
- Not ported: 1.0's generated songs (the tracks loop instead), the draft whistle, hiss and room-tone beds, wind muffle filtering, the master compressor, snow-depth steps and stereo pan. Voice clips: 1.0 retired its voice lines (`VOICES` is empty), so `assets/voice/` is not copied and nothing plays them; the Voice bus is ready for them. The title, splash and intro still play their own mp3s with their own `volume_db`.
- Not hooked yet (sound exists in the bake, call `Sfx.play(name)` where the system lives): shovel, sauna, the notebook and shop sounds (`page_up`, `page_down`, `flip`, `scribble`, `ding`, `gift`, `chime`), pond lapping (`lap`), wind chimes (`windchime0-4`), `knock`, `nail`, `pickup`, `wood`, `plop`, `jump`/`land_*`.
- `check_audio.gd`: buses exist, 0 mutes each of the three sliders' buses, every baked sound loads, `hour_struck(2)` plays two strikes, a step and a voice blip reach `Sfx.play`.

## System notes (moved from the root CLAUDE.md)

- Godot loading screen: `godot/scripts/loading_screen.gd` (`LoadingScreen`), put up by `GameState.travel`. It loads the next scene on a worker thread and lights a string of bulbs from the real progress; the picture is the scene being left (the title's inn, yard and woods) through its own high camera at the yard fence, so nothing is built; at the end a freeze-frame covers the new scene until its frames run smoothly. The splash builds the title on a thread and under a dark pre-roll, before its animation starts, so it never freezes. Tips are `TIPS`. `-- --title --check --loading-shot <png>` saves a screenshot. The inn's `prepare()` (dressing, colliders) runs on a worker thread, so it must not touch the tree; `warm_shaders()` compiles shaders at boot (add new code-string shaders there). Collider shapes come from `godot/data/colliders.res`: after changing models, rebake with `godot_console --headless --path godot -- --inn --bake-colliders` (a stale entry only builds slower, never wrong).
- Maplewood Falls, the 2.0 town (Christian): `godot/scenes/town.tscn` + `town.gd`. The layout and every building outside the shops are `blender/town_map.py` (run by `build_town.py`; roads are `Road` polylines, buildings `bld()` with `KINDS` extras, placed by `SPEC`/`HOUSES`, it prints overlaps and writes `godot/data/town_layout.json`). The grocery, hardware and record shops and the inn keep their models in `build_town.py` (`build_shop(..., style=)`, `shop_details`). The road clears terrain for the town via `TOWN_X`/`TOWN_Z` in `build_road.py` (match `TB` in `town_map.py`).
- The keeper's car in 2.0: `blender/build_car.py` → `godot/assets/models/keeper_car.glb` (guest cars stay `Town_car` in `build_town.py`); physics and tuning notes in `godot/README.md` (What the drive showed).
- Driving in first person (the default; V swaps to the chase camera, saved in `g.carView`): the cabin is `blender/car_cabin.py` (exec'd by `build_car.py`: the lower body is hollowed into a footwell tub, wood fascia dash with two dials, cream bakelite wheel on the `SteerWheel` pivot, needles `NeedleSpeed/Fuel`, numerals written by the game on `DialSpeed/Fuel`, `DriverEye`). The game side is `godot/scripts/car_cockpit.gd`: the keeper's own mitten arms (`Hands._make_arm`) gripped at ten to two, each forearm aimed at a two-bone IK elbow (`_elbow`, `UPPER`, `POLE`, `WRIST`) with the parka's upper arm stretched from the shoulder to the sleeve's end (`_upper_arm`); the keeper sits in the seat as a `KeeperBody` (`_seat_driver`: `HIP`, a smaller reclined torso `TORSO_K`, legs IK'd onto `HEEL` by the pedals, head hidden only in first person); a pine air freshener swings under the mirror (`Freshener`); `check_car.gd` `_driver_ok` checks the mittens stay on the rim, the elbows meet and the feet sit on the floor, head on a soft spring that keeps only part of the car's pitch and roll, amber dial glow after dusk, edge frost and inside mist on the windscreen (`car_glass.gdshader`, cleared by the heater). Getting in and out, the camera arcs through the side window (`drive_car.gd` `_climb`, `CarCockpit.VIA`). In first person the car's meshes cast shadows, so the roof shades the cabin. Screenshots on the drive: `godot --path godot -- --road --cockpit-shots <dir> [--hour 21.5]`. In first person the HUD is hidden (`hud.drive_fp`, set by `drive_car`; only the stall prompt shows). Windscreen snow starts clear and builds up in the wiper fans (`car_parts.gd`: `FAN_MELT`, the rest melts faster); the wipers come on by themselves at `WIPE_AT` and stop once clear, and Q runs them by hand (`wipers_on`).
- Hitchhiker on the mountain road (2.0, `godot/scripts/road_lift.gd`, `RoadLift`): about one day in four (`DriveSeed` "lift", once a day via `g.liftDay`, only on the way to town) a questline resident (`RIDES`, their lines in the 1.0 voices) waits at the right verge with a hand-lettered TO TOWN sign (`blender/build_hitch_sign.py` → `godot/assets/models/hitch_sign.glb`) and waves. Stopped beside them, E (`RoadLift.pick_up`, hooked before `drive_car.get_out`; the prompt is `RoadLift.prompt`) walks them to the passenger door and into the seat (the driver's seated pose mirrored, `HIP`/`HEEL`/`LAP`, scale 1 so nobody's head meets the roof), the sign on the back seat behind the driver (the blanket is on the other side). Their own `Conversations` runs the ride with lines that go on by themselves; stopped at the road's end they pay 3-6 coins, fire `Quests.event("lift")` (no step uses it yet) and get out. Driven past, they shrug. Feet use a physics ray (`_ground`): the terrain probe left them knee-deep in the plowed bank. Check: `-- --road --qa-lift [--shot <dir>]` (tools/qa_lift.gd).
- The lookout bench (2.0, `godot/scripts/lookout_bench.gd`, added by `mountain_road.gd` for each `PropAt_bench_*`): park at the lookout, get out, E on a bench sits you facing the frozen lake (`VIEW`), the HUD fades (`toggle_ui`), a gust and four wind-chime notes play, and the mittens hold the thermos cup (`Hands.carried["thermos"]`, the dawn-mug hold) with steam; the flask stands on the seat. The keeper's body sits on the bench (`_seat_body`, car_cockpit's leg IK). Sitting `SKETCH_AFTER` s writes a once-a-night pencil note with a valley sketch into Notes (`nbNotes` entry `sketch`, drawn by `LookoutBench.sketch` from `nb_page.gd`). E or walking gets you up. Model: `blender/build_thermos.py` → `godot/assets/models/thermos.glb` (`Item_thermos`, `Item_thermoscup` with `CupBody`/`CupHandle`/`CupTea`). Checked in `--road --check` (`check_lookout.gd`); shots: `godot --path godot -- --road --lookout-shots <dir>`.
- 2.0 falling snow (`godot/scripts/snowfall.gd`, `shaders/snowfall.gdshader`): five layers in one quad mesh (near, mid, far, ground wisps in wind, flakes melting on the lens). Every layer is a tile that repeats round the camera, so snow is as thick at the pond or on the road. Flakes take the sky's hour (`NightSky.snow_light`) and the nearest 8 outdoor lamps (omni by range, spots with their cone: headlights light the fall), streak along their path on screen (wind, gusts, driving), curl in eddies round the cabin, fade softly into the ground (depth texture), stay out of the porch roof and the car's cabin. No glints (Kevin, 2026-12-11: snow is matte, never glittery). Dev: `-- --inn --snow-shots <dir> --hour 23 --event blizzard --nohud`.
- 2.0 driving feel (Kevin, 2026-12-09: "smoother and miles better"): pedals ramp from the keys, the wheel eases in and self-centres, the lock shrinks with speed to what snow tyres carry (`steer_lock`, `A_LAT`), shifts dip the pull instead of cutting it, and the stability assist (`_catch_slide`) holds the turn to what the wheels ask, so no overshoot and no fishtail. The cabin's wheel shows the driver's turn (`wheel`), not the trimmed lock. Tune with `godot_console --headless --path godot -- --drive-lab` (tools/drive_lab.gd prints launch, step steer, let go, slalom, coast and brake numbers). Godot's tyres only grip or slide, so loosening the rear for a drift tips straight into a spin: don't.
- Oncoming cars on the mountain road (2.0, Kevin 2026-12-10): `godot/scripts/road_traffic.gd` (`RoadTraffic`, built in `mountain_road.gd` after the wildlife). One to three a day (`DriveSeed` "traffic", two in `--check`), the town wagon (`scenes/car.tscn` with car.gd stripped, paint from `PAINTS`) fading in `SPAWN_AHEAD` ahead in its own lane (`LANE`, `HUG` as you near), slowing for bends, stopping short of the keeper's car or the keeper on foot, a polite toot if kept waiting. Greets as it passes: a double headlight flash after dusk, a double toot by day; the horn (H) gets a toot back (`scare`). `--road --check` asserts every car went by without touching (`world._traffic_wrong`); shots `t0_oncoming`/`t1_wheels`.
- The car's extras (2.0): F headlights by hand and Z/C indicators with a relay tick, amber lenses, green dash arrows and a stalk that clicks and cancels itself (`car_lamps.gd`); the mountain road is clear bare asphalt (Kevin, 2026-12-10: no ice, slush, puddles or slushy wheel-track strips; `road_patches.gd` is still there but not added, and `Road_tracks*` are hidden in `mountain_road.gd`) (`drive_car._surfaces`, `car_cockpit.jolt`); on cold nights breath mists the windscreen until the heater warms (`car_cockpit.heat`, breath puffs), and holding right click wipes a streak with the left mitten (`car_parts.rub_inside`, `mist_map` in `car_glass.gdshader`); the tail door opens with E and the bay holds four things (`car_trunk.gd`, saved in `g.carTrunk`; a tool in it is `CarTrunk.away`, so its home spot stays empty); the snow brush clipped inside the door sweeps the body snow and the glass (`car_brush.gd`, `car_snow.gdshader`, a top-down map per night). Stalls and flats open the pixel repair minigame (`car_repair.gd`, mouse only, Esc steps away and keeps progress, one stall a night; F9 cheat "Break down the car" stalls her now; `--qa-car-fix` solves it with real mouse events, `--qa-solve` with the shortcut). The handbrake is an umbrella pull under the dash. Dev: `-- --inn --qa-trunk`, `-- --inn --car-trouble stall --qa-car-fix`, `-- --road --patch-shots <dir>`, `-- --road --cockpit-shots <dir> --wipe`, `-- --inn --car-inspect <dir> [--pick x,y]`.
- Road people (2.0): `godot/scripts/road_people.gd` (`RoadPeople`, one hook in `mountain_road.gd`): a skier, a dog walker and kids sledding a code-built hill by the beat-5 cabins, different each drive (`DriveSeed`); stopping beside one gets a wave and a line (`start_voice`). Skis, poles, the husky (`Animal_dog`, pivots like the road animals) and the sleds are `blender/build_road_people.py` -> `godot/assets/models/road_people.glb`. Checked in `--road --check` (`world.gd`), shots `p_*.png`.
- Godot exe: `godot/export_presets.cfg` ("Windows Desktop", one exe with the game embedded, `screenshots/` left out). Needs the 4.7.2 export templates in `%APPDATA%\Godot\export_templates\4.7.2.stable` (from the official `Godot_v4.7.2-stable_export_templates.tpz`, unzip its `templates/` there). Build: `godot_console --headless --path godot --export-release "Windows Desktop" "../dist/Cabin Keeper 2/Cabin Keeper 2.exe"`.
- The far peaks (2.0, `godot/scripts/peak_life.gd`, `PeakLife`, added by `mountain_road.gd`): placed on the near range meshes (`Vista_ridgeP/0/1`, scanned on a worker thread; `summits` are the crests that stand tallest from the road). Soft cloud caps of stretched billboard puffs on still days, spindrift plumes off the crests in wind (`Snowfall.wind`), mist sheets over the valley lake that thicken through the night, a fire lookout's lamp, far cabin windows and a car's lights on a far switchback after dark (`far_light.gdshader`, a few pixels whatever the distance), and on some days (`DriveSeed` "peaks") a distant avalanche whose rumble arrives at the speed of sound. Clouds are `far_cloud.gdshader` (kinds 0-3); the far scenery draws at `VISTA_PRIORITY` -2 and these at -1, so caps are never cut by the range behind them nor drawn over the windscreen. Alpenglow on the high snow after sunset is `ck_alpen` (sky.gd -> vista.gdshader); the northern lights are in `sky.gdshader` (`uAurora`, `NightSky.aurora_tonight()`: every clear night and one night in four). Shots: `godot --screen 1 --path godot -- --road --mtn --shots <dir> [--hour 18.3] [--aurora] [--avalanche] [--event wind]`.
- Far mountains on the drive (2.0, `vista.gdshader` massif branch): wind-packed snow streaks and brighter crests; alpenglow, where the high snow turns rose just after sunset and before sunrise and the earth's shadow climbs the peaks (`ck_alpen` global, set in `sky.gd update_sky`). Spindrift plumes off the summits were removed (2026-12-11, Kevin: looked like comets); `peak_plumes.gd` is unused. Up on the peaks the wind is `Snowfall.wind` turned by `ALOFT`, so plumes cross the lookout's view.
- Graphics pass (2.0, Kevin 2026-12-11): snow is matte everywhere, never glittery (no glints in `snow.gdshader`, `snowfall.gdshader` or the ice in `road_patch.gdshader`; `check_sky.gd` fails if they come back); fresh ground snow has a little real subsurface (`SSS_STRENGTH`) on top of its wrap. The film pass (`film.gd`, `film.gdshader`) grades by the hour (`uDusk` warms highlights and lilacs shadows, `uNight` cools and deepens shadows, a soft S-curve always); no frost on the screen (Kevin, 2026-12-11: removed). It also softens the world past ~3.5 m while a panel is up (`GameState.ui_open`, a `CameraAttributesPractical` on the WorldEnvironment). SMAA on Medium and High (`Quality.renderer`; not TAA, which smeared the falling snow). The pines lean and sway with `Snowfall.wind` (`ck_wind` global, `pine.gdshader`). A bright moon draws faint beams through the windows while the keeper is inside (`sky.gd` `_moon_beam`, the room's `RoomAir` fog volume), and dust motes (`RoomMotes`) drift in any beam. Breath puffs show outdoors from the keeper and every walker within 18 m (`breath.gd`, `Breath`, reusing `CarCockpit.breath_puff`). Inn wood gets soft wear patches over its grain (`InnDress._wood_grain`, a detail layer). The road asphalt has a damp sheen (roughness 0.8).
- Graphics pass 2, fabric fuzz (2.0, 2026-12-11): the room's wool (`Hands.WOOL`: quilts `Q1`-`Q7`, rugs, `Runner`, `Pillow`, `Cushion`, `Linen`, `CotBlanket`, `Stripe`, `Canvas`) gets the mittens' grazing-edge rim, softer (`Hands.wool`: rim .3, tint .7 against `Hands.cloth`'s .45 / .65). `InnDress._curtains` applies it to the shared materials; the bed's draped quilt and puffed pillows call it too.
- Snow look pass (2.0, Kevin 2026-12-11: "bland and flat"): `snow.gdshader` adds wind relief (`s_relief`: swell, ripples across the prevailing `WIND` (0.8, 0.6) in inn space, sastrugi streaks where the wind scoured it, faded by `fwidth` so nothing shimmers far off), the grain as a bump, scoured fields a touch greyer with whiter ripple crests, bluer shade in the wrap and a hair of warmth in full light; trails lose their packed look as they fill (fresh snow over the bottom). `snow_dress.gd` (`SnowDress`, under the Inn after Forest): wind dunes past the fence (long windward slope, steep lee), tree wells round the near pines, banks along the fence and the cabin's side and back walls (skipped where a prop or shed stands, `_blocked`), snow tails behind the boulders, and a fox's and a hare's tracks laid at dawn (seeded by the night; `SnowTrails.ahead` makes them last). Every piece and the yard's drift heaps are ground snow with a `DeepSnow_*` collider. Super deep snow (Kevin: only there; the open yard, road and town keep boot prints): on the colliders in `SnowTrails.DEEP` (the dunes, drift heaps, banks and boulder tails, the road's berms and lane berms, the town's Inn/Shop/Sign/Fs drifts) each footfall sinks a post-hole (`SnowTrails.posthole`: a 30 cm oval shaft with crumbly walls, the boot's sole pressed in its floor, clods heaped round the mouth, most ahead) and the shins drag a 17 cm channel between them (`plough`); the keeper sinks (`Player.sink`, the eye and `KeeperBody` drop) and walks 16% slower in fresh snow, full speed down an old trail. The ring is 5 cm a vertex now and the ground under it sinks 0.42 m so the holes fit; a hole's steep walls stay powder, only its floor looks packed. Trails fill at the rate it snows (`0.25 + 1.9 * Snowfall.amt`, x(1 + 3 storm)) over `FILL` 600 s of that clock (about 4 min on a steady night; 120 s made prints vanish before you looked back). No dunes on the road or in the town yet. Shots: `-- --inn --snow-look-shots <dir> [--hour 16.3] [--clear]` (`tools/snow_shots.gd`); `--dress-debug` prints what blocked a bank. Check: `SnowDress.check()` in `--inn --check` and `--title --check` (it also fails if the yard is missing from the ground map). SnowLook only dresses meshes of its own scene (`_scene()`): the title screen's SnowLook used to grab the yard while the loading screen built the inn, so a normal launch had no footprints round the cabin. Dev: `-- --autocontinue` presses Continue on the title (back up `save.json` first); `-- --inn --prints-walk <dir>` walks the keeper round the cabin and logs every print.
- Graphics pass 2, footprint contact shade (`shaders/snow.gdshader` `fragment()`): the side walls of a trail dent (a steep `tg`, inside `td` < 0) go a little darker and bluer, on top of `pressed`; matte, no specular term (`check_sky.gd` fails on `SPECULAR`).
- Graphics pass 2, snow off the pines (`pine_puffs.gd`, `PinePuffs`, added by `Forest`): when `Snowfall.wind` rises over 1.2x its slow average, up to three pines within 25 m of the camera drop a soft round puff from their outer boughs (a pool of six one-shot `GPUParticles3D` with the breath's puff texture, falling downwind, dimmer at night); one burst per 1.1 s. `shake(i)` is the check's hook.
- Graphics pass 2, curtains in a draught (`curtain_stir.gd`, `CurtainStir`, `shaders/curtain.gdshader`): `Curtain` and `CurtainD` become a shader that swings the cloth into the room, hem most, rod not at all, with a ripple. A damped spring is kicked by the front door's swing (`DoorSwing.hinge.rotation.y`, opening and closing) and eases back to still. Windows' curtain shapes still gather and spread as before.
- Graphics pass 2, icicle drips (`icicle_drips.gd`, `IcicleDrips`, added by `OutsideProps`): the lowest vertices of the shell's and porch's `Ice` surface give each icicle's tip; two per warm spot (each window's rod, the chimney) drip, eight at most. A bead (`Drip_bead`, `blender/build_window_snow.py`) swells at the tip for 6 s, falls with gravity to the surface found by a ray, and leaves a dark wet disc that fades over 25 s; 5-22 s between drops. Clear water with a rough 0.5 surface: no glints.
- Graphics pass 2, snow on window sills (`blender/build_window_snow.py` → `godot/assets/models/window_snow.glb`, preloaded by `InnDress`): a closed lump of snow on each window's outer sill board (heaped against the glass, banked up the jambs in both frame corners, lip rolling over the board) and a thin cap on the lintel, in two widths (`Sill_w130`/`w100`, `Head_w130`/`w100`); material `OutSnow`, so `SnowLook.PROP_SNOW` gives it the shared snow look. It replaces the old plain snow box. Shots: `-- --inn --pass2-shots <dir>` (`tools/pass2_shots.gd`), `screenshots/gfx2_*.png`. Checks: `check_sky.gd` (static pieces) and `mountain_inn.gd _check_pass2` (in the inn scene, under `-- --inn --check`).
- Sunset glow (2.0, `shaders/fog.gdshader`, `film.gdshader`, `sky.gd three_look`): the exp2 haze now lies low and thins up the slopes (peaks stay crisp), is a little more saturated, and at golden hour scatters warm light toward the sun (`ck_alpen.xyz` is the sun's direction), so the dusk glow is a soft gradient and not a flat brown wash. Film grain is finer (1 px, .05) and the bloom gets one more, wider mip level. Second pass: far ranges get aerial perspective (bluer and paler with distance, `vista.gdshader`) and a warm sun-side glow on their snow; the low sun is stronger and the ambient lower at golden hour (crisper shadows on the snow); pine crowns catch a warm rim toward the sun (`pine.gdshader`); high haze turns lilac so it melts into the sky; flakes are smaller and capped in size.
- Graphics pass 2, volumetric clouds (`shaders/sky.gdshader` `clouds()`, `uCover` from `sky.gd update_sky`): day and night. A cumulus slab 1.4-2.8 km up, raymarched in 16 steps, capped at 6 km of slab so low rays never smear into streaks, and faded into the haze from 7 to 19 km out. Where the clouds are: wide clusters times single ~2 km clouds, lightly domain-warped (no rows or grid), with a little extra cover overhead so looking up always finds clouds. Billows are carved out of the cover by warped 3-octave noise (lumpy lobes, flat bases, big clouds tower), the edges fray, and there are no thin veils (a cloud or clear sky). Light: a 4-step march toward the sun (the moon at night; the direction blends with no jump), with a firmer light/shade line, cool shade underneath and the sky's colour on top. Colour by sun height: white at noon, warmer in the afternoon, peach and pink at sunset with lavender shade, then dim blue-purple silhouettes at night (75% opacity, so the stars still show). Patchy wisps at 8 km drift faster than the cumulus (9 against 4 m/s). Even dither (screen-space gradient noise), no grain. Cover 0.45 fair up to 0.85 in a storm (`uCloud`). Shots: `-- --inn --pass2-shots <dir> --hour 12 --sky-only` (`sky_up`, `sky_hi`, `sky_low`, `view`, then quits).
- Mountains toned down (Kevin, 2026-12-11): the glowing band under the peaks was the massif's own feet fog (`vista.gdshader` FOG); toned down, not removed: the feet and gully haze at 30% and the ring haze (`far_tint`) at 50%, capped at 20-40%, in a slightly dimmer colour (`fogc * 0.85`). The `Vista_fog` bands are freed on load (`mountain_road.gd`). The massif's moonlit snow glow, alpenglow (0.16) and golden-hour sun glow (20%) are lower, and the low sun lights the ranges 35% less at golden hour (`light()`). `fog.gdshader`: no warm glow toward the sun, and at golden hour the haze takes a cool grey-lilac of the horizon's brightness instead of its orange (the orange lit the far trees orange in clear weather). `--clear` (any scene, `sky.gd`) holds clear weather for shots; `pine.gdshader`'s golden-hour rim is at 0.18 (was 0.4); and the far haze is capped at 30% in fair weather (storms and foggy nights still close in). Night clouds take the sky's colour at 30% opacity, so they show no outline.
- Water and wind (Kevin, 2026-12-11, `shaders/water.gdshaderinc`): the pond hole, the valley lake and the town's water all include it. Their ripples are gradient noise with exact slopes, driven by `ck_wind` (snowfall.gd): nearly still on a calm night, long crests running downwind as it blows, more catspaws on the lake. The old sin-hash value noise broke into squares at a glancing angle on the lake (large world coordinates); ripples finer than a pixel now fade out (`px`) instead of shimmering. Change the ripples for all water there; each shader keeps its own extras (rings, dock posts, the river's current, the falls).
- Sinking in the valley lake (Kevin, 2026-12-11, `scripts/lake_sink.gd`, `LakeSink`, added by `mountain_road._ready`): the water has no collider, so it watches the car. Past the shelf ice (`SHELF` inside `lake_r`, below the shore's height) the car freezes kinematic, sinks nose first with a splash while the screen fades, then is back on the village lane at the nearest point `BACK` m clear of the shore, stopped and facing away from the water. Checked at the end of `-- --road --village --check` (`world._lake_sink_wrong`).
- The driveway (2.0, Kevin 2026-12-11, `godot/scripts/driveway.gd`, `Driveway`, added by `mountain_inn.gd`): past z 20 the lane bends 6 m west and back to the road (`Driveway.cx(z)`, the same sin² curve as `ZA`/`ZB`/`BEND` in `blender/build_inn_yard.py`), and a stand of pines on the bend's inside (`SCREEN`, planted by `Forest`) hides the cabin until you round it. The forest, drifts, snow dress and the autopilot follow `cx` (`on_lane`, `in_layby`). The yard adds `Yard_layby` (guests' pull-off east of the lower lane), `Yard_grime` (grey churned snow along the tracks, `DriveGrime`), `Yard_path` (bay to gate, `YardPath`, bedded flagstones on it) and `Yard_spill` (plow chunks on the berm tops); the east bank opens to z 26 so the wagon can swing out of the bay. Props are `blender/build_driveway.py` → `godot/assets/models/driveway.glb` (built over MCP for Blender in Steam Blender; it clears the scene instead of resetting a live Blender): lantern posts lit at dusk (`LAMP_ON_BELOW`, as lamp.gd), orange plow markers, the MOUNTAIN INN sign whose OPEN/CLOSED plank follows `n.open`, lit by a gooseneck lamp on its crossbar (`SignLightAt`, a spot), the mailbox (`Prop_mailbox`: flag and envelope up every other night, E reads `MAIL`, some letters tip), a lean-to woodshed by the bay, two rowans with berries, and guests' cars in the lay-by (one per guest past the first, up to 3, swapped only out of view). A deer crosses the lane at dawn (`_hoof_line`, z 36-42 so its trail texels miss the yard's tracks). `drive_snow.gd` (`DriveSnow`): the lane fills on snowy nights (`RATE`, saved in `g.driveSnow`), the wagon plows and drags in it, the shovel digs it (hold left click; the porch's scoop plays the arms), and a lane cleared after a real fall pays 3 coins. The wagon's tyres crunch on snow and hiss on asphalt (`drive_car._roll_sound`, loops from `tools/bake_roll_sfx.py`). Check: `Driveway.check()` in `--inn --check`; shots `godot --path godot -- --inn --drive-shots <dir> --nohud` (tools/drive_shots.gd).
