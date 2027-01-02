# Performance (gameplay session)

Measured with `godot_console --path godot -- --inn --perf-spots` (windowed, vsync off, 240 frames per fixed viewpoint, RX 6800 XT,
Forward+). Other tools in `tools/perf_walk.gd`: `--perf-bisect` (switch each scene child's per-frame scripts off in turn and print the
frame-time drop, `--perf-all` also splits the inn), and a census of meshes per owner printed at the start of `--perf-spots`.
Not compared with 1.0 in the browser: not measured.

## Mean frame time (ms), draw calls

| Spot | Before | After | Draw calls before | After |
|---|---|---|---|---|
| indoors hearth | 29.7 | 8.5 | 1699 | 1175 |
| indoors table (windows in view) | 42.8 | 11.5 | 13410 | 2261 |
| porch | 37.8 | 13.3 | 5454 | 2937 |
| yard | 50.5 | 14.2 | 14061 | 2641 |
| yard, looking at the woods | 44.5 | 17.4 | 7703 | 3774 |
| night, snow, indoors | 25.7 | 9.1 | 1616 | 1180 |
| night, snow, yard | 37.2 | 11.7 | 4813 | 2179 |

## What cost what, and the fix

1. `snow_look.gd` rebuilt its list of snow materials every frame by walking every mesh in the scene (about 5,000): about 20 ms a frame.
   Now cached for 3 s. Found by `--perf-bisect` (switching that node off dropped the frame from 29 to 10 ms).
2. The sun's shadow map drew every caster out to 120 m in 4 cascades, and the inn has about 5,000 meshes (4,600 casting shadows).
   Now 2 cascades to 45 m (`scenes/mountain_inn.tscn`), and meshes under 0.3 m stop casting (`scripts/perf_tune.gd`): draw calls
   outdoors fell from 11-14k to about 2.7k.
3. Orphan model libraries (`Hands._roots`, `Cooking._kitchen`) were never freed, leaking about 4,000 meshes at exit (116 left).

## Still expensive (not done)

- About 2,700 `MeshInstance3D` in the cabin model, 730 in the pantry, 700 each in the outside props and the pond, 1,100 in the
  guests: merging static meshes by material (or MultiMesh for repeats) would cut draw calls again, but decor recolouring and the
  game's by-name lookups depend on the individual meshes, so it needs its own careful pass.
- The film/tonemap pass was not profiled.

## QA pass, 2026-12-05 (port-stack-10 plus fixes)
Same tool (`-- --inn --perf-spots`, 1280x720 windowed, RX 6800 XT). Mean frame ms, before/after the `sky.gd` fix:
hearth 13.7/7.4, table 15.8/10.2, porch 20.0/13.5, yard 16.8/11.3, yard looking at the woods 22.6/20.8, night snow indoors 14.2/11.4,
night snow yard 17.3/16.8. The cause was `_frost_step` walking the whole inn tree with `find_children` every frame (4 ms, found with
`--perf-bisect`); it is cached for 3 s now. Draw calls did not change. The title screen went from 8,044 to 3,747 draw calls (2 shadow
cascades to 45 m and `PerfTune`). After the fix `--perf-bisect --perf-all` shows no single script above about 1.5 ms: `hud.gd` (1.5),
`porch_snow.gd` (1.3), `keeper_prints.gd` (1.1) are the largest, within about 1 ms of the run-to-run noise.
`tools/qa_soak.gd` (`-- --inn --qa-soak N`, or `0` to idle) prints node, orphan, memory and draw counts per Main menu/Continue trip.

## Quality setting, 2026-12-09 (RTX 4080 SUPER, Ryzen, 1440p 240 Hz)
Graphics tab, Quality: High (default, the full look), Med, Low (`scripts/quality.gd`; `-- --gfx 0|1|2` for one run). Lamps past
45 m now fade out (`PerfTune`). `--perf-spots`, mean frame ms High/Med/Low, fullscreen 1440p: hearth 8.2/8.0/7.8, table 7.8/6.3/6.4,
porch 7.4/7.1/7.0, yard 6.9/6.8/6.4, woods 8.3/8.1/8.0, night snow indoors 8.2/8.0/7.8, night snow yard 6.4/6.4/6.2.
On this GPU the effects cost about 1 ms in all: the frame is CPU-side (4,000-5,200 draw calls, up from 1,200-3,800 above, 7,000
objects). `--perf-bisect --perf-all`: no script above the 1 ms noise. `--print-fps`: road 146, inn 157, title 177 fps. The presets
are for weaker GPUs. Still to do: the draw calls (mesh merge, see above), and a 135 ms hitch the drive check reports 460 m along the
road from the inn to town.

## Drive to town hitches, 2026-12-09 (same PC, windowed, `-- --world --check`)
Before: 27 frames over 40 ms, worst 246 ms. After: about 7, worst 89-96 ms (headless `--inn --check`: 135 to 101 ms).
1. The town loaded and dressed at 55% along the road: loading and the worker's RenderingServer work (pines' MultiMesh,
   sign labels) stalled the main thread 100-290 ms. Now it is loaded and prepared off-tree right after the road, by the
   inn, and only fed in past `TOWN_LOAD` (`world.gd`, state "ready").
2. 391 town collider shapes were missing from `data/colliders.res` (stale since the town models changed), so each was read
   back from the GPU: rebaked. `world.gd` now prints when shapes miss the file.
3. Adding a shop cost 30-95 ms, nearly all Jolt adding its static bodies (a trimesh costs about 0.6 us a triangle). Plain
   static bodies are now added switched off and switched on under the same per-frame budget (`_asleep`).
4. `on_air()` loaded every song of a station on the main thread (diner jukebox, first radio tune): the cache is shared and
   `CarRadio.warm()` loads all songs on the loader's threads at the start.
5. Every 3 s `snow_look.gd` walked every mesh (~20 ms, more with the road and town in) and `sky.gd` walked the inn for frost
   (~4 ms): the snow's window light is now two global shader uniforms (`snow_lit`, `snow_inn_inv`), frost meshes are found
   once and then by `node_added`.
6. Model textures were lossless (uncompressed in VRAM): now BC7 (high quality) and BC5 for normal maps.
Left: the diner's `DinerMesh` collider is one 105k-triangle trimesh (68 ms on its own, the worst frame left); the post
office's two garlands are 20k-triangle trimeshes. Simpler collision meshes in Blender (or `NoCol` on the garlands) would
remove the last spikes. Spikes at 100-120 m and 260 m along the road (40-50 ms) are not explained yet.
Tried and reverted: a separate render thread (`buffer_update` errors; see "The render thread"), physics on its own thread (scripts query the
space in `_process`), warming shaders and shapes ahead (no gain).

## Town life, 2026-12-13 (RTX 4080 SUPER, windowed, `-- --inn --qa-town x --perf-town`)
The keeper on Main Street at 5 PM, 16 townsfolk out (8 crowd, regulars, clerks). Mean frame ms, two runs each:
town life on 13.3-22.6 before, 8.2-10.0 after; with town life off 6.6-7.8. Draw calls did not change (about 3,700).
Cause: every Guest body keeps all of people.gltf's outfit variants hidden (each hat, hair, coat, costume): about 1,280
nodes a person, so each walker moved per frame pushed transforms through all of them (the crowd's `_physics_process` alone
was 3-7 ms). `Guest.prune()` frees the hidden parts right after `build()` for the town's bodies (crowd, regulars,
clerks): about 96 nodes a person. Not for inn guests or visitors, whose costumes go on after build. `--perf-town` also
prints the frame with each town-life loop switched off in turn; what is left (about 1.5-2.5 ms) is spread across them.

## Stutter on the way into town, 2026-12-13 (RTX 4080 SUPER, 1920x1080 windowed, vsync off)
Measured with `tools/hitch_log.gd`: `-- --road --check --hitch-log` drives the autopilot in real time and prints every frame
over 20 ms with that frame's physics ticks, the scripts' `_process`, render and sync, pipelines compiled and nodes added;
`--hitch-ab` (parked) times person builds and the town showing, and the hidden town in and out of the tree; `--hitch-bisect`
switches each script off in turn on Main Street; `-- --title --check --hitch-log` watches the inn's first 20 s after the
loading screen. Run-to-run variance is large (weather and hour differ), so compare windows, not means.
Before, entering town (55-60% along the road): about 2 s of 25-145 ms frames. All in `_process`: the town added in pieces,
each fading, then about 1,800 static bodies switched on a few a frame (Jolt building trimesh shapes, past the 4 ms budget a
body at a time), and each townsperson built from people.gltf's 1,280 nodes in the tree (60-90 ms for two). After, two drives:
one or two frames of 55-60 ms at the moment the town shows, the rest under 40 ms.
1. The town loads once under the loading screen and stays in the tree, hidden and still (`world.gd _resident`). Parked on
   the road, with it in the tree or taken out: 7.25 / 7.17 ms a frame, the same. The loading screen waits 3.7 s more.
2. Showing it: about 250 meshes a frame, each part fading in (all at once was 40-70 ms of render).
3. People: dressing painted all 1,095 meshes (15 ms) and pruning freed 1,100 nodes (7 ms). Bare bodies now prune first:
   10 ms; a copy of a kept body of the same look: 3 ms; the town's looks are built while it loads. Inn guests and visitors
   still build whole (17 ms, their costumes go on later).
4. `snowfall.gd` walked the whole tree for lights twice a second (10-15 ms frames with the town in).
5. In the inn's first seconds after the loading screen (title, New game): no frame over 29 ms.
Left: some shows (often the second of a trip, after a hide) still have one 60-80 ms render frame and a physics catch-up
after it; not pinned down (the town's lamps and shadows pairing again is a guess). Inn guests' and visitors' 17 ms builds.
During the drive the scripts' steady cost has 15-20 ms frames now and then (`CarParts._wipe`, the windscreen panes, and
`PorchSnow._draw_cell` lead the profile: `godot_console -d --profiling` prints per-function times per frame).

## Town frame rate and lantern shadows, 2026-12-21 (RTX 4080 SUPER, 2560x1440 windowed, High, vsync off)
Old and new code measured back to back. Main Street at 5 PM (`-- --inn --qa-town x --perf-town`, two runs each): 36.2 and 43.0 ms
(about 25 fps) before, 15.0 and 14.1 ms (about 69 fps) after. The inn (`-- --inn --perf-spots --settled`, road and town loaded in)
gained little: the seven spots average 10.6 ms before, 10.0 after (about 94 and 100 fps); the two night-snow spots gained most,
12.8/11.2 to 10.4/9.7. Triangles a frame at the inn: about 13 million before, 4-8 million after.
1. `TownNav.walk_point` asked the navigation server, which looks through all 13,905 walk polygons (0.3 ms a call), up to three times
   per walker per physics tick: 7 ms a tick, and slow frames then ran several ticks each. A 0.5 m grid of triangles answers now
   (about 0.01 ms), with the same points to 0.1 mm (checked in `check_town_life.gd`).
2. The porch lantern (11 m range) drew 7.6 of the frame's 13 million triangles into its six shadow faces, because a mesh is culled by
   its whole box: the mountain ranges (shadows off now), the apron (`PerfTune.FAR_LAYER`, which lamps skip), the yard's forest
   (now a MultiMesh per 10 m square) and the snow ring (now 16 tiles).
3. Townsfolk's parts under 12 cm cast no shadow.
Screenshots of ten inn views before and after differ no more than two runs of the same code.
New tools: `--perf-ablate` (engine features off one at a time; with `--perf-town` in town), `--perf-tris` (triangles per owner and per
shadow light, `--under <node>` to go deeper), `--perf-town --perf-scripts` (each script's cost called by hand).
Left: the inn's 2,000-4,500 draw calls (mesh merge, as above), and the townsfolk's bodies, about 96 nodes each moved every tick.

## Toward 144 fps: shadow blur and merged furniture, 2026-12-21 (same PC and settings)
`-- --inn --perf-spots --settled`, seven spots: 10.0 ms (100 fps) before, 7.3 ms (136 fps) after; each spot 6.7-7.9 ms (126-150 fps),
95th percentile 8.5-9.6, worst frames 15-18. Town (`--perf-town`): 14.5 to 12.4 ms (about 81 fps). 144 fps is 6.9 ms.
1. Shadow softness: with a light size (`light_size`, `light_angular_distance`) every lit pixel searches for how soft its shadow is.
   About 3 ms of GPU at 1440p. The sun, porch lantern and hearth now have size 0 and a fixed `shadow_blur` (3 and 4) picked to look the same.
2. `StaticBatch` (`scripts/static_batch.gd`): each still piece of the inn is drawn as one mesh per material, about 3,000 surfaces fewer.
   The pieces' own meshes stay in the tree, switched off in the renderer, so colliders, lookups by name and scripts work as before.
   A piece in which a part moves, hides or changes material goes back to its own meshes, and prints `static batch: put back ...`;
   if that shows a piece that always moves, add it to `MOVING`. Runs behind the loading screen (about 1.6 s more).
   `-- --no-batch` turns it off. Checked in `-- --inn --check`. `--perf-tris --left` lists what is still drawn one by one, and why.
Left: 4x MSAA (1.8 ms; 2x gave stripes in the fog), `snow.gdshader` (0.9 ms), the sun's cascade blend (about 0.8 ms), physics-tick frames
(the 95th percentile), and the town: its buildings are not merged, and its people wait for the new models.

## The town's buildings merged, 2026-12-21 (same PC and settings, little else running)
`--perf-town` on Main Street, runs by turns: 10.0 ms (100 fps) without the merge, 9.3 ms (107 fps) with it; draw calls about 4,570 to 3,450.
The 81 fps noted above was the same code as the 100 here, measured with more running on the PC: compare only runs made one after the other.
- `StaticBatch.start_town`: the shops, houses, inn, street furniture and lamps, merged while the town is still hidden (`World._feed`), 23 pieces,
  1,090 surfaces fewer, about 1.2 s. The arcade, church and gas station are left out (moving parts). A part a script moves needs its name
  in `DRIVEN` or the meta `moves`. The drive in `-- --inn --check` fails if a town piece went back.
- The porch snow is not redrawn with the camera over 150 m away, and the merge looks at 12 parts a frame for changes, not 40.
- `--perf-town --perf-ab` turns things on and off by turns in one run (medians). Of a 10 ms frame: the townsfolk 3.3 ms (2.5 of it drawing them),
  physics ticks 2.7 (part of it the townsfolk's), interpolation 1.3, the inn's scripts 1.25. With the townsfolk off: 6.65 ms (150 fps).
  So what is left in the town is mostly the people: the new models decide it. `--perf-town --perf-owners` lists draw calls per part of the scene.

## Fullscreen, 2026-12-22 (RTX 4080 SUPER, 3440x1440, High, vsync off)
Every number above was taken windowed. In fullscreen the same build and spots were much slower: 10-12 ms windowed, 15-41 ms fullscreen.
`PixelUi.px()` called `DisplayServer.window_get_size()`, about 190 times a frame from the HUD: next to nothing windowed, about 0.06 ms a call
in fullscreen (12 ms a frame with `-d --profiling`). It reads `root.size` now: 0.2 ms.
`--fullscreen -- --inn --perf-spots --settled`, old and new by turns with other programs busy: old 19-31 and 21-41 ms, new 20-25 and 12-14 ms
(in the slower new run the GPU time had doubled to about 20 ms, against about 10 in the other three).
- Measure in fullscreen too, and do not ask `DisplayServer` for the window size every frame.
The `Parameter "uniform_set" is null` errors after a menu start are explained and gone: see the next section.

## A stable 120 fps in fullscreen, 2026-12-23 (same PC, 3440x1440 fullscreen, High, vsync off, no cap)
120 fps is 8.33 ms a frame. "Before" is main at 257a17a7, "after" this work with main's effects kit and loading screen merged in.

| Where | Before, mean ms | After, mean ms | After, 95th percentile | After, frames over 8.3 ms |
|---|---|---|---|---|
| inn, seven spots, started from the menu | 10.6-12 | 6.3-7.1 (142-159 fps) | 6.9-7.8 | 0% |
| inn, seven spots, `--inn` directly | 8.3-9.8 | not run again | | |
| Main Street with its people | 11.6-11.8 | 7.3 (137 fps) | 8.3 | 4% |
| the drive to town (15 s of loading included) | not measured | 8.2, median 7.7 | 12.1 | not counted |

What did it:
1. **The menu start.** `player.tscn` still held the prototype's `Snow` particles. Started from the menu they failed to draw every frame
   (the `uniform_set is null` errors) and cost about 4 ms. A direct `--inn` start never shows it, so measure from the menu (below).
2. **GPU, about 3 ms.** Soft light (SSIL) off on High, 2x MSAA with SMAA for 4x, the sun's shadow atlas at 4096 at most, bounce light at half
   resolution, no contact shade on the mittens, and `snow.gdshader` reads its noise from a baked texture (`tools/bake_snow_noise.py`).
   Reflections stay on: 0.2 ms, and without them the lake loses the village's lights.
3. **The town's trees** are planted in 40 m blocks (`Pines.plant`, `_maples`), so those behind you are skipped, and the shops' rooms cast no
   sun shadow: 17.4 to 12.6 million triangles a frame.
4. **Physics-tick frames in town** (every other frame was 3 ms longer). Townsfolk out of view are posed 20 times a second (`TripoSkin.rest`),
   talkers are looked for 5 times a second, homes far away 4 times, and a parked car over 60 m off rests.
5. **Once-a-second hitches.** Porch snow and window frost do one cell or pane a frame. Driving into town froze for 30 ms about once a second,
   because the crowd searched up to eight routes in one frame for a place to appear; it tries one person a look now.

Compared in pictures old against new: town by day and night, the inn, road, lake and mittens at night, clear and foggy (no stripes in the fog
with 2x MSAA, which an older note here warned of; they did come, by the town's river on an RX 6800 XT, so it is 4x again since 2026-12-23). The snow's ripples are not in exactly the same places.

Tools: `-- --title --check --perf-spots --settled` (the spots after a real menu start), median, 95th percentile and share of slow frames in every
report, `QA_FPS=120` (measure under a cap), `--hitch-log` with `QA_HITCH_MS` (what counts as slow) and `QA_HITCH_SECS` (stop after). `--shots`
now holds the `--event` it is given: the night's own setup used to overwrite it, so older "foggy" pictures were not foggy.

Left: each townsperson appearing costs one 15-30 ms frame (building the body is 4-10 ms of it), about 20 on the way into town: the new NPC models
decide that. The first seconds of the road while it loads. `drive_snow.gd` rebuilds for 1.7 ms once a second. Only measured on this one PC.
The `px()` fix does not cause the check's "town meet: pip is ... off the timetable after the chat": a chat lasts a random 8 to 12 s
(`town_meet.gd`), and after a long one Pip has not caught up when the test looks. Pinned to 11.9 s the code before the fix failed 2 of 2;
pinned to 8.1 s the fixed code passed 2 of 2. The test still needs mending.

## Presets that raise the frame rate, 2026-12-24
Med and Low hardly helped: they switched off screen effects, but a weak chip was busy with geometry, which no preset touched. Measured on
the Ryzen 7 7800X3D's own graphics (2 compute units, far under any gaming card), 1920x1080 windowed, vsync off, `--perf-spots --settled --qa-presets`:

| Spot | High, ms | Med, ms | Low, ms | Low against High |
|---|---|---|---|---|
| indoors by the hearth | 278 | 160 | 84 | 3.3 times faster |
| yard, looking at the inn | 291 | 163 | 71 | 4.1 times faster |
| yard, midnight, snow | 282 | 162 | 66 | 4.3 times faster |

Before, by the hearth only (cut-short run, not settled): 330 / 285 / 164 ms, so Low was 2 times faster than High and Med 1.2 times.
On the RTX 4080 SUPER the processor is the limit and the presets still differ little: Main Street 6.4 / 5.7 / 5.3 ms (158 / 177 / 188 fps), with
graphics time 5.4 / 3.5 / 2.2 ms. That run switches every 4 s, so the smaller crowds of Med and Low had not gone home yet and are not in those numbers.

What did it, on Low unless it says otherwise:
1. Shadows: the porch light drew 2.9 million triangles into its shadow map. It sees only a box inside the log walls now (`Quality.lamp`,
   `Fire.LAMP_LAYER`), so its light stays out of the room. The sun has one 25 m shadow instead of two to 45 m: 4.4 to 0.7 million triangles with it.
2. The pines had no simpler versions (the importer could make none), 7,000 triangles each at any distance. `Pines._with_far` puts the far pine
   in as one, for every place that plants them. High changes only past about 120 m at 1080p.
3. Hidden footprints (`NpcPrints`) were drawn all the time, 245,000 triangles a frame. Not any more, on any preset.
4. Snow and clay skip their fine noise (`snow_cheap`, `ck_cheap`). Boot trails stay.
5. Resolution 60% on Low and 85% on Med, the mittens too. Med uses SMAA without MSAA, never 2x MSAA (stripes in the fog).
6. The Crowds row: 35% of the town's background walkers on Low, 70% on Med.

Tools: `--qa-presets` with `--perf-spots` or `--perf-town` measures the presets by turns (`QA_PRESET_PICS=<folder>` saves a picture of each).
`--gpu-index 1` before the `--` picks a second graphics chip. `QA_PERF_FRAMES=6` keeps `--perf-ablate` short on a slow one.
Do not limit the game to a few processor threads to imitate a weak processor: the frame times jumped about and meant nothing.
Left: the town and the road on a weak chip (the town run did not finish loading in time), a real low-end PC or Steam Deck, and what is left on
Low: mountains (0.5 million triangles) and the inn itself.

## The wagon's freeze, pop-in and the relight, 2026-12-27
Ryzen 7 5800X, RX 6800 XT, 1920x1080, High, vsync off, `QA_LIGHT=car -- --inn --qa-light <dir>` (`tools/qa_light.gd`):

| | Before, mean ms | After | Worst before | After |
|---|---|---|---|---|
| on foot by the car | 14.3 | 14.6-16.4 | | |
| getting into the driver's seat | | | 1115 | 33-41 |
| at the wheel, parked | 19.8 | 18.2-18.7 | | |
| driving off | 23.6 | 18.4-19.6 | | |

1. **The freeze** was 217 graphics pipelines compiled in the first frame of the cockpit view. `drive_car.warm()` draws that view all the way round behind the loading screen.
2. **The mirror** drew the whole world again every frame (4,200 draws against 1,900). It is redrawn 20 times a second, to 120 m, with simpler models and no screen effects.
3. **Pop-in.** The road's birches and maples were one MultiMesh each, shown or hidden as a whole: now one per 40 m (`mountain_road.gd _multi`). Roadside things draw to 80 m at least, tracks to 80 m (were 40), the trail map
   covers 51 m before it wraps (was 25.6), and pines change to the far model at about 200 m on High.
4. Particles keep a 40 m range in `_draw_distances`: a system has no buffers on the first frame it is drawn, an engine error each.

Left: the processor is the limit at the inn (about 5 ms of scripts in 152 of them, none over 0.7 ms, 2.3 of physics, 5.7 of render setup; the graphics card needs 8). `--hitch-bisect` with `QA_AT=yard` lists them.
Only a leaner scene or fewer scripts running at once would bring much more.

On foot nothing got faster: at the seven `--perf-spots` this and the version before it are level (14.5-25 ms, the same build differs by 20% from one start to the next on this PC, so always compare by turns).
`--perf-ablate` by the hearth: 9 ms of the frame is the processor preparing the 3D picture, 10 ms scripts and physics, one after the other; no effect or shader is worth more than about 1 ms.
The render thread was left off here for its errors and slow frames; the next section has both causes.

## The render thread, 2026-12-27 (RX 6800 XT, Ryzen 5800X, 1920x1080, High)
**Off, and it must stay off: it can freeze the game for good (2026-12-30, last section).** It was first turned off later that day (Kevin): **it stuttered on an RTX 4080 SUPER.** The train arrival at 2560x1440, vsync off, two runs each way by turns, frames over 25 ms in about the first 20 s after
loading: 246 and 264 with it, 73 and 73 without. Probably `snow_trails.gd` `_gather_one` (off the main thread since 2026-12-28, `_gather_some`), which read one mesh from the renderer each frame until the ground is in (rule 4 below); the shops' `_build_sign` and
`Hands.clone_item` do it too as the town is built. Once that was over it ran at 6-7 ms with it. One session on that card also logged 19,763 `uniform_set is null` errors (explained since: the town's waterfall spray, next section).
Move those reads off the main thread before turning it on again, and measure on both cards.

`rendering/driver/threads/thread_model=2` in `project.godot`: Godot prepares the picture on a second thread while the scripts work on the next frame. `--render-thread separate` turns it on for one start, to compare.
Two runs each way by turns, nothing else open, ms:

| | Mean off | On | p95 off | On | Worst off | On |
|---|---|---|---|---|---|---|
| by the hearth | 23 | 12.2 | 28 | 14-15 | 57-65 | 20-21 |
| yard | 15.5 | 8.6 | 19 | 10.8 | 24 | 13-15 |
| woods | 17.6 | 9.4 | 21.5 | 11.2 | | |
| getting into the car | 18.5 | 9.5 | | | 33-35 | 21-22 |
| driving off | 17.3 | 9.6 | 22 | 12.8 | 27-72 | 19-21, 57 once in a third run |
| the drive to town | 28 | 20 | 48-51 | 41.5 | 692-709 | 317-325 |

The cost: the loading screen into the inn takes about 18 s, was 16, and the curtain over it has 9-16 frames over 25 ms (2-3 without), the worst 43-90 ms.

Rules, or it is slower than without:
1. **MultiMeshes have physics interpolation off.** Godot 4.7.2 interpolates them on the main thread: that was the 262 `buffer_update` errors, not a script (godotengine/godot issue 124798).
2. **A picture that is redrawn and sent again is sent as a copy** (`tex.update(img.duplicate())`): the render thread reads it later, while the script already draws on.
3. **Long work goes through `Job`, not `WorkerThreadPool`.** The render thread is itself one of the pool's workers and takes on queued jobs while it waits in mid-frame: building the townsfolk froze the picture for 11.7 s.
4. **Don't read from the renderer in play** (`surface_get_arrays`, `SurfaceTool.append_from`, render times): each read waits for a frame. `static_batch.gd` does its reads on the render thread; joining the town took 60-226 s without that, 2-3 s with it.

Left: up to 8 `p_image.is_null()` errors at the start and one `finalize` error at the end. Both also come up in a nearly empty project, so they are the engine's.

## "The game runs terribly", 2026-12-28 (RX 6800 XT, Ryzen 5800X, 1920x1080 windowed, High, vsync off)
**What helps is the render thread, and it is still off in the project.** It takes a third to a half off the frame everywhere. Nothing else tried moved these numbers.
"Before" is `328a37b2`, "after" the same day's fixes (below). By turns, two runs each except the town with the thread, started without a terminal. Mean ms:

| | Before | After | After, render thread on |
|---|---|---|---|
| by the hearth | 17.1, 16.8 | 16.9, 17.1 | 8.8, 8.8 |
| at the table | 11.0, 10.9 | 10.9, 11.0 | 6.1, 6.2 |
| porch | 12.1, 11.8 | 11.8, 11.8 | 6.4, 6.4 |
| yard | 11.4, 11.0 | 11.1, 11.2 | 7.8, 7.8 |
| yard, looking at the woods | 13.3, 13.2 | 13.1, 13.7 | 8.5, 8.6 |
| night, snow, indoors | 17.1, 16.9 | 17.1, 17.1 | 8.9, 8.5 |
| night, snow, yard | 11.4, 11.2 | 11.3, 11.1 | 8.0, 8.0 |
| the drive to town (`--road --check --hitch-log`, loading included) | 17.5, 17.6 | 17.4, 17.4 | 11.3, 11.2 |
| ...frames over 25 ms | 715, 695 | 663, 555 | 198, 176 |
| ...worst frame | 653, 634 | 684, 663 | 299, 303 |
| first 20 s after loading (`--title --check --hitch-log`) | 18.0, 18.2 | 18.0, 18.3 | 13.5, 13.5 |
| ...frames over 25 ms | 68, 67 | 71, 73 | 58, 59 |
| Main Street with 21 people (`--perf-town`) | 17.9, 17.9 | 17.5, 17.1 | 10.4 |

The old code with the render thread was as fast (after loading 13.4 and 13.1, 71 and 69 frames over 25 ms).

The merged round of 2026-12-28 (train, taxi, keeper and these fixes together), one run each, off / on: hearth 25.9 / 14.5 (the first spot measured, worst frames 81 / 61; the same view on a snowy night 18.6 / 11.9), table 12.0 / 8.0, porch 13.1 / 8.1,
yard 12.3 / 8.1, woods 14.2 / 8.9; the first minute of a new game, train and taxi included, median 15.4 / 9.2, frames over 25 ms 109 / 93.

**Turning it on for one PC:** make `godot/override.cfg` (not in git) with these lines; Godot reads it at every start. Take it away to turn it off.
```
[rendering]

driver/threads/thread_model=2
```
It stays off for everyone (last section: it can freeze the game). On the RTX 4080 SUPER it stuttered on 2026-12-27. Here it did not: fewer slow frames in every run, before the snow's reads were moved too, so that move is not proven to be the cure there.

**What was fixed besides:**
1. **`uniform_set is null`, six errors a frame wherever the town shows** (BUGS.md, main menu): the town's waterfall spray drew from freed buffers. About 9,500 in one drive, 60,000 in a town run, none now. They cost
   nothing to speak of without a terminal, but **a game started from a terminal has to print them**: there the town ran at 95-110 ms a frame (about 10 fps) and runs at 16-17 now, and the last stretch of the drive at 100-180.
2. `snow_trails.gd` reads its meshes on the render thread. No difference measured, see above.
3. The snow that dents reaches 24 m, not 8 (tracks popped up): up to 0.4 ms outdoors with the render thread, not on Low. Lamps fade between 90 and 180 m, not 45 and 55: not measurable.

**The measuring tool was wrong.** `tools/hitch_log.gd` wrote a line for every slow frame, and that made the next frame slow as well: one frame over 20 ms and it stayed at 31, on a drive that runs at 16. It writes every 2 s now, with a
`PACE` line that also times a fixed loop (if that changes between runs, the PC did). **Numbers from it before today are too high**, the render thread's "drive to town" above included. Also new: `--hitch-drive` (what each script's `_process`
costs, measured), `--hitch-kinds` (what Godot itself works on). Measure errors' cost, or anything that prints, with `godot`, not `godot_console`.

**Where the time goes now:** on the drive 5 ms scripts (151 of them, none over 0.6 ms but the wagon's glass, about 1 ms), 3 ms physics, the rest preparing the picture; the graphics card needs 9. The slowest part is the last stretch, once the
town shows: 23-28 ms, with 3,500 draws. Physics interpolation is not it (0.5 ms).

## Main Street like butter, 2026-12-28 (RX 6800 XT, Ryzen 5800X, 1920x1080 windowed, High, vsync off)
`--inn --qa-town x --perf-town`, 21 people out, standing on Main Street, old (`19426878`) and new by turns, two runs each, ms:

| | Mean old | New | p95 old | New |
|---|---|---|---|---|
| render thread on | 22.4, 17.3 | 14.8, 12.3 | 34.3, 27.0 | 24.0, 16.8 |
| render thread off | 26.5, 23.6 | 18.2, 17.8 | 40.5, 33.7 | 24.5, 23.7 |

Three more runs of the new build with the thread: mean 12.7, 12.0, 11.9, p95 18.5, 16.1, 16.5. Walking and driving through town: not measured.

- The clouds are drawn at a quarter of the size (`sky.gdshader`): 2 ms of the graphics card on Main Street, over 4 looking up.
- The parked wagon never slept: it creeps, so `drive_car.gd` puts it to sleep once the keeper is 60 m off.
- Someone new in town cost 8-10 ms to build and 5 for their way: both are made ahead on a side thread (`Guest.make_ahead`, `TownLife.ask`).
- A post-hole in deep snow took 10 ms at once: its rows go in over a few frames (`snow_trails.gd` `_dig_some`).
- The channel the shins drag through deep snow was still worked out at once, 10 ms a call, many times a second (Christian, 2027-01-01: "drops your FPS like by a quarter"). Channels and post-holes are now worked out on a
  `Job` worker, only where the last one had not been, and pressed in 0.4 ms a frame. Walking in a dune at 1280x720: 14.5 ms a frame to 9.9, the slowest 1% 36.7 to 20.5. To measure: `--inn --yard-fix-shots <dir>` with `QA_PARTS=perf`.
- The cat, the floor's dust and the record player rest while you are far off; doors, clerks, homes and what you can use are looked for less often.
- `--perf-ablate --perf-ticks` prints what every script really takes a tick and a frame, and each call over 2.5 ms.

## Main Street walked and driven, 2026-12-29 (RX 6800 XT, Ryzen 5800X, 1920x1080 windowed, High, vsync off, render thread off)
`--inn --qa-town x --perf-route`: Main Street at 5 PM, stood on, walked end to end and round the square (150 m), and driven in from the mountain road,
round the east side and back (569 m), with the real controls. Old (`bb34b20e`) and new by turns, three runs each, no other game running:

| ms | Mean old | New | p95 old | New | Frames over 25 ms, old | New | Worst old | New |
|---|---|---|---|---|---|---|---|---|
| standing | 14.6, 14.6, 14.7 | 13.6, 14.2, 13.6 | 19.0 | 18.0 | 2-3 | 1-2 | 29-31 | 26-28 |
| walking | 18.4, 17.9, 18.4 | 16.9, 17.0, 16.7 | 28.7 | 25.7 | 742-948 | 315-447 | 46-55 | 48-54 |
| getting in the car (3 s) | 27.7, 25.8, 27.0 | 23.2, 23.5, 22.5 | 39.4 | 31.7 | 33-46 | 15-29 | 97-191 | 90-112 |
| driving | 22.3, 22.2, 22.6 | 20.1, 20.5, 19.8 | 32.2 | 28.2 | 1482-1643 | 758-921 | 46, **202**, 51 | 47, 42, 46 |

So 68 to 73 fps standing, 55 to 59 walking, 45 to 50 driving. Draw calls on the drive: 3,650 to 2,950. The mean of each run is given; p95 is the mean of the three.

- **The long freeze** (202 ms here, 244 in an earlier run) was a plane with an advertisement: its banner was sewn as it appeared. All are sewn on a side thread at the start (`AdPlane.sew_all`);
  a plane now takes 3 ms to appear. The fairgoers are built on the side thread as well (`fair_people.gd`).
- The cabin's 1,400 draw calls were still made from Main Street, 580 m off. Its own meshes under 6 m go out of view at 420 m, past the tower's binoculars (`perf_tune.gd`). Not its MultiMeshes: the falling snow is one, and goes where the camera goes.
- The wagon's body throws its shadow as one mesh (`drive_car.gd` `Bulk`), and the mirror draws no shadows: a twin of the sun with none lights it (`car_cockpit.gd`).
- The fire on the way into town drew its shadow map (180 calls) however far off (`town_way.gd`). The town's far trees join up as those on the road do.
- People over 40 m off move 30 times a second, a walker looks only at those within reach, and one ray finds the ground instead of two; lamps look at the hour 4 times a second.
- Tried and dropped: hills as occluders. Main Street is nearly level with the cabin, so they hid about nothing; the town's own buildings hide it.

**Still slow:** looking or driving west along Main Street, 21-25 ms: the whole street, the way in and the valley are in view (3,400-4,000 draws). That is the processor preparing the picture, which the render thread takes over (above); it stays off until it is tried on Kevin's PC.
Getting in the car the first time still has one frame of about 95 ms: 85 shaders for the cabin and the mirror are made then. One of the drives with the new code, while this was worked on, had a single 103 ms frame in a script; what it was is not known.

## Video memory: the Textures setting, 2026-12-28 (RTX 4080 SUPER, 1920x1080 window)
Dedicated memory the game holds in Windows (`GPU Process Memory`), peak of one `--inn --qa-town` run each with the inn, road and town in, at the grocery:

| Textures | everything else on High | the whole preset |
|---|---|---|
| High | 10.2 GB | 10.2 GB |
| Med | 6.6 GB | not measured |
| Low | 5.3 GB | 4.3 GB |

It was up to 7.9 GB on 2026-12-23. The clay maps are 5.5 of the 7.2 GB of compressed textures in the project. Side by side Med looks like High; on Low the small
lettering (price cards) goes soft. On 2027-01-01 (RX 6800 XT, 1920x1080, whole card, 1.5 GB of it the desktop) the inn with the world in held 12.8 GB on High and 10.4 on Med, and
Main menu, Continue peaked at 15.0 on High, so the High preset now picks Med. Not tried: a card with 8 GB or less, and other shops. How it works: `godot/README.md`, "The Textures setting".

## FSR 2 measured, and taken out, 2027-01-01 (RX 6800 XT, 1920x1080, High, vsync off, 9 PM in the snow)
The camera stepping and turning in town, ms a frame (the graphics card's own ms in brackets):

| | Off, before and after | FSR 2 at 67% | FSR 2 at 100% |
|---|---|---|---|
| Main Street | 12.9, 12.1 (9.7, 9.6) | 13.0 (6.1) | 12.7 (7.7) |
| by the gazebo | 10.2, 9.4 (8.1, 8.0) | 11.9 (5.6) | 11.4 (7.0) |

The processor is the limit, so the card's saving buys no frames. At 67%, railings and road lines turn to stair-steps in motion and falling snow smears into blocky streaks.

## No stutter on the way into town, 2026-12-30 (RTX 4080 SUPER, Ryzen 7 7800X3D, 2560x1440, High, vsync off, no cap)
The drive from a third of the way to the town's sign (road 0.35 to 0.97), two runs each after every fix:

| | At the start | Now (as it ships) | With the render thread |
|---|---|---|---|
| worst frame | 160 ms | 34.1, 32.8 ms | 16.5, 16.2 ms |
| frames over 16.7 ms | many | 125, 159 | 0, 0 |
| frames over 20 ms | many | 35, 55 | 0, 0 |

**The render thread freezes the game, so it is off.** `--road --cockpit-shots` stopped for good in 3 of about 75 starts with `driver/threads/thread_model=2`, each time while the town was loading and `static_batch.gd` was merging the inn. Main and render thread both stand still, and the render thread no longer answers `call_on_render_thread`. With it off: 14 of 14 fine. The exact cause inside Godot is not known.
Not the cause by themselves: 105,000 model loads on many threads, or merging on the render thread. The town's scenes with their scripts, loaded again and again on many threads, lock up with either setting. Before trying it again, run that start 100 times.

The road runs at 9 to 11 ms (90 to 110 fps), the way into town at 12 to 15. The graphics card needs 10.3 ms there, about a third of it the 4x MSAA over a dense town.
Tried for that and not worth it: coarser meshes (2 px: 0.3 ms), occluders in every town building (0 to 0.5 ms). The rest is the processor preparing 1,300 to 1,400 draws, so merging the town's meshes comes next.

**What the stutters were,** worst first, and the rule each leaves:
1. The fairground's people were built on two threads at once as you came near. `Guest.make_ahead` and `fair_people.gd` build one at a time long before, with a rest after each.
2. The car's reflection was drawn again every 2 s with the whole valley in it (8 to 15 ms). While the camera moves `car_shine.gd` draws only snow, mountains and sky; the full picture comes once it has stood still for a second.
3. The town woke all at once when it came into view. `world.gd` puts its parts to sleep one by one and shows them one a frame; walks, window spots and lanes are worked out ahead (`routes_ahead`).
4. **With the render thread, anything that asks the renderer a question waits for a whole frame.** Besides `surface_get_arrays`: `duplicate()` of a mesh node (`Hands.clone_item` packs a scene once instead), and showing a node with `GPUParticles3D` in it.
   Show it with `set_deferred("visible", true)`: that runs at the frame's end, where the game waits anyway.
5. Snow strips, the avalanche's path and the snow round the car were worked out in one frame; they are on a `Job` now.
6. `static_batch.gd` keeps the meshes' LODs when it merges them; rooms inside town buildings are drawn only close by (`town_insides.gd`); `song_join.gd` joins songs without decoding them in one go.
7. The big ground models are cut into blocks on import (`tools/import_blocks.gd`, see README.md).

**Measuring:** `QA_PACE=15` (printing every 2 s is itself a slow frame), `QA_HITCH_MS=1` logs every frame. `QA_DRAWN=1` adds the graphics time, only with `--render-thread safe`. `-- --road` starts in a cold car while the world still loads, so the first third of that drive says nothing;
`-- --title --check --hitch-log --drive` goes the player's way: title, train, inn, wagon, town.

## Is 120 fps reachable? 2026-12-30, later the same day (same PC and settings)
Target: 99% of frames at or under 8.33 ms, none over 16.7. **Not met. Close indoors and in the yard, far off in town.** One run of each with no other game or Blender running, ms:

| Where | Median | p99 | Worst | Graphics card |
|---|---|---|---|---|
| Inside and in the yard (`--perf-spots --settled`, after the fix below) | 7.5-8.7 | 10.9-12.4 | 12.8-17.4 | 6.3-8.2 |
| Main Street standing, day / night | 12.6, 11.1 | 19.1, 17.4 | 25, 24 | 9.6, 9.6 |
| Main Street walking, day / night | 12.6, 11.4 | 27.1, 21.3 | 58, 48 | 10.2, 10.1 |
| Driving in town, day / night | 15.0, 13.3 | 27.8, 23.4 | 47, 32 | 11.7, 11.6 |
| Road 0.35 to 0.97 (`QA_ROAD`) | 12.6 | 24.0 | 30 | |

(One spot, the hearth measured first, was 10.6 / 16.1 / 31 while the world settled; measured again at the end it is in the table.)
In town the graphics card alone needs 9.6-11.7 ms, so merging meshes or trimming scripts cannot bring it to 8.33 without cheaper graphics. Main Street by day, one thing off at a time: clay shader about 1.9 ms,
sun shadow 1.6, MSAA 0.9, others about 0.5 each (measured with other load, so rough). Not tried: a cheaper clay shader that looks the same, merging town meshes across buildings.

**Fixed:** facing the shut front door from the hearth drew the whole valley behind it. The door is an occluder now, round its pane (`inn_dress.gd _door_occluder`): 2,594 to 1,135 draws there, pictures the same
(`--perf-draw --settled`, `QA_DOOR_PICS`). `road_life.gd` listed the people to make ahead every frame (about 0.5 ms); now four times a second.

**Measuring:** other programs add several ms a frame. A first try beside a game, and one beside Blender builds, both read far too slow. Look before a timed run.

## 120 fps on the whole way, 2026-12-31 (same PC and settings, with Discord, Medal and Wallpaper Engine open)
Measured on the player's way: title, train, inn, wagon, the drive into town, then parked on Main Street. "Lowest" is the lowest reading of a 1-second fps counter.

| | Road: average, lowest | Into town | In town | Frames over 16.7 ms |
|---|---|---|---|---|
| Night, before the last two fixes (three drives) | 162, 117-131 | 130-134, 98-112 | 127-129, 102-109 | up to 14 a drive |
| Night, now (three drives) | 173, 126-137 | 144, 115-123 | 142, 104-117 | 0 to 10 |
| Clear day | 185, 146 | 147, 122 | 149, 125 | 1 |
| Foggy night | 173, 132 | 140, 115 | 139, 109 | 3 |

(The averages of the last two rows and of the road are the middle reading of the counter.) On foot, gliding down Main Street at 5 m/s while looking left and right: night 146 on average, 122 at the lowest; fog 149, 121; day 156, 128. The inn's yard 162, 129.
So 120 holds by day and on foot; driving in town at night still dips to about 105-117 for a few seconds of a drive. Kevin is fine with dips to about 110. Those programs cost about 10 fps in town.

**The largest single fault was in the import cache, not in the code.** `town_ground.glb` and `mountain_road.glb` must come out of the import cut into blocks of about 30 m (`tools/import_blocks.gd`). Both were whole, in the main folder and in the worktrees that copied it,
though the `.import` file named the script. The whole ground was drawn at full detail in every view and in both shadow maps. How the first uncut one was made is not known. `refresh_main.mjs` now never copies a model that has an import script from another folder, and imports it again when it is older than the script or its settings. To check: `Road_terrainfar_b0` and its neighbours must exist under the road.

**The rest, by what it cost:**
1. Shadows: a building throws its shadow as one shape with its corners welded and simplified to 12 mm, coarser farther off (`static_batch.gd _cast_read`, `_add_up`). The models' own simpler versions are poor, because the seams in their textures lock them. Shadow triangles in town: 5.4 to 2.3 million.
2. Draws: twins of one model are drawn together (`_twins`), three kinds of pine to a cluster (`Pines.KINDS`), the empty lots' panes and doors together (`town_lots.gd`). Flat things on the street throw no shadow.
3. Scripts: `paced.gd` runs what is far off or slow to change on every second frame or less, spread so that they do not meet. It calls `_process` itself, so **`set_process(false)` on those scripts does nothing**: a test that switches one off must do it in `RenderingServer.frame_pre_draw`.
4. Freezes: `shader_warm.gd` draws one of everything behind the loading screen as the car sees it. Three frames wait in the queue (`rendering_device/vsync/frame_queue_size`), so one slow frame of the processor does not stop the card; it costs about a frame of delay on the controls.
5. Hidden things that still moved with the car every frame: 300 nodes to 129.

**What limits it now is the graphics card,** about 7 ms a frame on Main Street. Left over, each 0.1 to 0.2 ms: simpler far versions of the town hall, inn and station; the HUD's rim, which copies half the screen while Biscuit's list shows; the empty canvas layers of the mini-games.

**Tried and dropped:** the render thread (the first stretch of road fell to 66 fps, besides the freeze above); variable rate shading; no depth pre-pass; a pre-pass for the mountains; softer shadow filters (no gain); occluders in town; SMAA off; a changing resolution (hitches, soft);
lighting the windscreen per corner (its snow came out paler); a coarser LOD threshold; lower LOD bias for shop rooms, people and trees, and lamps fading from 40 m (0.1 ms or less each, some of it visible).

**Measuring:** a drive differs from the next by about 6 fps, so take three. A walk must wait for the arrival to end: while it plays, the picture comes from its own camera and the numbers are the ride's.
