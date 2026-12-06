# Christian's playtest list (2026-12-05, build = claude/port-stack-6)

Every issue found by playing the Godot port. Fix them, tick them off here, keep this file in step with the code.
Groups say which session owns it. Rule: no game numbers or rules change, only looks, feel and bugs. 1.0 (`cabin-keeper.html`) is the reference.

## A. Look and lighting (parity session: sky.gd, film, scenes, shaders, models)
- [x] Lighting is terrible (ACES at 0.9, film pass, moon and ambient turned down, window frost starts clear, hearth light moved into the firebox with 1.0's falloff so the room is lit from the fire like 1.0; parity PR 23, still a little brighter outdoors and near the chimney than 1.0; pass 3 made the renderer do 1.0's maths: PARITY.md "Pass 3")
- [x] No film grain (scripts/film.gd)
- [x] Fence removed (scripts/yard_fence.gd, no colliders, gate leaf stands open)
- [x] Bed texture messed up (scripts/bed_quilt.gd: 1.0 draped quilt and puffed pillows)
- [ ] Snow spawns inside the cabin (not reproduced: the shader culls near, mid and far flakes in 1.0's cabin box; parity views with the door open, a blizzard and 4 AM show none. One soft blue flake appeared mid-room in a guest-shots frame (`--guest-shots`, sleep_chairs) and could not be traced; if you see it, note the hour, door and weather)
- [ ] Curtain way too far out (parity shots of the three windows match 1.0 with curtains drawn back; may only show when drawn shut, not reproduced)
- [x] The logs in the holder (scale was applied in world axes; now local like 1.0, scripts/inn_dress.gd)
- [x] Weird block coming out of the indoor rocking chair (the spike's extra throw slab removed; the model has its own)
- [ ] Blankets don't cover customers when they are sleeping (not reproduced: `--guest-shots` shows the plaid quilt over the cot and loft sleepers, and the shawl round seated guests; say which seat if it still happens)
- [x] Hot cocoa mug holding model (the hold is now worked out from the handle like 1.0 SEATS_FP.mug, hands._seat_spec upright)
- [ ] A lot of pixel art removed and replaced with really low quality art (the 56 sprites in `assets/px` are 1.0's own, baked from PXS with the same sizes, so the art itself matches; what is low quality is the UI that should draw them: hotbar, needs bars, weather, coin icons in `hud.gd`, owned by the HUD session. Needs checking there)
- [ ] Clock doesn't actually tell the time any more (hands use 1.0's formula from `NightClock.sky_hour()`; identical to 1.0 in close-ups at 2:30 AM and 7:15 PM, `pair_l/clock_close*.png`; not reproduced)

## B. HUD, menus and UI (HUD session: hud.gd, title, pause, journal, tutorial UI, cheats)
- [x] Entire HUD messed up (1.0: Night/clock/weather/coins, Fire/Cabin/You bars, hotbar tile, J/B/H buttons)
- [x] Entire main menu missing (title screen with the inn sign, New game, Continue, Settings, etc.)
- [x] All menus look terrible, including minigames' UI
- [x] Journal (notebook) loads slowly and is missing icons (the model and pages are built 2 s after the inn loads, first J 0 ms; the carrot, turnip and barley sprites were blank white squares in the page viewports, now drawn from code-made textures)
- [ ] Lots of text overlapping in the tutorial; tutorial completely broken
- [x] Cheats missing in the cheats menu (1.0 list: coins, jump to night, frost the windows, spawn visitors...). "Guests knock now" and "Spawn a visitor" now work (QA pass 3, `QA_CHEATS=1 ... --qa-ground <dir>`): a spawned traveler walks up the path and knocks within 25 s with the sign closed, taking a free seat or the seat of someone not yet on the road (1.0 cheatSpawn); the porch kinds (reindeer, bear, Yeti...) walk to the porch. Not yet: the named residents and the mail carrier are not in the Visitor list.

## C. Interaction, performance, gameplay (gameplay session)
- [x] Clicking/using something is tedious: you must stand and look at an exact spot (loosen the look-ray pick, bigger radii, like 1.0)
- [x] Holding W does not walk straight, you walk at an angle (not reproduced in a 75-spot scan; pitch/roll flattened and input normalised from yaw only, please confirm in play)
- [x] FPS drops drastically every time you walk into something
- [x] Game stutters every time you do something (all baked sounds load on threads at startup, hand models load in Hands._ready; shader compile not addressed, unmeasured)
- [x] Chopping firewood doesn't give you firewood to hold (it can be placed in the fireplace, but never shows in hands or the inventory)
- [x] Picking up the shovel or axe does not remove it from its spawn spot
- [x] Shovelling has no sound and no percentage on completion
- [x] All minigames changed or messed up, especially wood cutting (axe); most don't function correctly (read against 1.0: axe, stir, season and fishing logic match; only sounds were missing. Scoop, dough and reel feel not re-read)
- [x] Window cleaning (wiping frost) removed
- [x] Footsteps in mid air when driving the car
- [ ] Glitches and bugs for residents and cars
- [x] Knocking animation a bit weird (the new axe and NPC face animations are better than 1.0, keep them)
- [x] A lot of sound effects missing, mostly for minigames and actions (every 1.0 sound with a Godot counterpart is hooked; drafts, boarding up and fainting are not ported so nail and faint stay unused)
- [x] Biscuit's meow never heard

## D. Models and characters (parity session; before/after shots in `screenshots/parity/d_before` and `d_after`)
- [x] 1. The road clips through the house (the yard's plowed driveway and wheel tracks started at z=2, under the cabin and porch; `build_inn_yard.py` now starts them at the gate, z=11, `inn_yard.glb` rebuilt; `d_before/top_road.png` / `d_before/top_yard.png` vs `d_after/top_yard.png`. The street and mountain-road scenes show no clipping, `d_before/town`)
- [ ] 2. Sauna roof has holes (not reproduced: roof close-ups from above, the gable, the eave and the back in `d_before/sauna_*.png` show a closed roof; the slabs cross over the ridge in `build_props.py`. Needs the angle or hour where it shows) Pass 3: 1.0 and 2.0 side by side from 8 angles at dusk and at 11 PM, the roof edge close up and from under the eave: identical and closed. The orange glow on the logs and roof at night was the hearth light shining through the cabin walls, fixed in pass 3.
- [x] 3. Doghouse roof is detached (the "doghouse" is the ice-fishing hut `Prop_icehut`; its roof tilts back, which lifted the front edge about 14 cm over the walls. `build_props.py` adds two side fillers and a front board under the roof, `props.glb`/`props.json` rebuilt, so 1.0 gets the same fix; `d_before/ob/out_icehut.png` vs `d_after/ob/out_icehut.png`)
- [x] 4. Logs against the sauna use outdated models: the crude 5-sided pieces in `build_props.py` are now round bark logs built like `Item_log` (bark, end grain, ring) in a nestled 6/5/4 pyramid with snow on top; `props.glb`/`props.json` rebuilt, so 1.0 gets them too. Renders checked from three angles.
- [x] 5. Move the car parking station outside the gated fence so it does not clip the fence (bay moved from (7.5, 10) to (9.8, 17): `build_inn_yard.py` BAY, `inn_yard.glb` rebuilt, `mountain_inn.BAY`, drifts and forest keep-outs; `top_yard.png` in `d_before` and `d_after`)
- [x] 6. Every other footstep print is black (mirrored prints have reversed winding, so the engine flipped their normal; `npc_prints.gd` undoes that, and prints get the snow's night floor; `prints_zoom.png` before/after, `tools/print_shots.gd`)
- [x] 7. The delivery man's legs detach from his body (standing and walking close-ups look joined; the crouch to lift and set down crates folded his knees and lifted the boots off the snow with the hips left at standing height, so the legs hung from the coat. `mail_carrier._plant_feet` lowers the body so the soles stay planted; `d_before/hob`, `d_after/hob`. If it still shows in another pose, say which)
- [ ] 8. Hand lighting is broken on several models, especially holding the shovel and firewood (not reproduced: `d_before/hands/hands_{out,in}_{axe,shovel,rod,lantern,wood}.png` show every hold lit warm indoors and cool outdoors like 1.0 `vmHemi`/`vmKey`; the hand light is uniform ambient plus one directional key, no ground term, key energy 1.1 where 1.0 uses 1.5. Needs a 1.0 side-by-side of the broken pose)
## D. UI and minigame presentation (HUD session, from Christian's second list)
- [x] Minigames zoomed out too far (1.0 draws every pad at clamp(240px, 25vw, 380px) wide, right of centre, with a nipped dark card and a Nunito label; stir, seasoning, cocoa pour, marshmallows, dough and the axe pad were a fixed 2x with no card, now `PadFrame`; the 1.0 camera does not move for minigames)
- [x] Cookie selection screen does not match 1.0, no selection sound (cookies not picked are dimmed as in 1.0; tick on choosing, pickup on confirming)
- [x] Hot cocoa: presentation and sounds (ladle at the start of the pour, tick and plop for marshmallows, plop for each cookie, as in 1.0)
- [x] Fishing minigame pixel art very poor (the pad is now a 112x80 pixel canvas, `PadPx`, with 1.0's `fish.png` and `fishgold.png` sprites and whole-pixel rings, lines and ellipses; `--fish-shots`)
- [x] Top-right text, especially the key buttons, extremely blurry (PR 113 fixes the clotting dark key letters; not done here: Silkscreen is drawn on an 8px grid, so 10px text is soft, an 8px size would be crisper)
- [ ] Overall UI still low quality vs 1.0 (done: title buttons, pause and settings views, cheats list, shop, ledger, pads, HUD hints. Open: the title's Settings tabs and key list, Silkscreen text elsewhere at sizes off the 8px grid)
- [x] Journal flickers and shows the previous page when switching pages (the landed sheet now stays over the page meshes for 3 frames until their viewports have re-rendered), and loads slowly (prebuilt)
## D. Second round from play (gameplay session)
- [x] D1 Shovelling still broken: right shovel sounds, a progress bar that updates while shovelling, the correct completion sound (1.0's `.sprog` bar as `shovel_bar.gd`, chime per bite rising with the clear share, cumulative quarter notes, section-clear chime, jackpot only on ALL CLEAR; the coin jingle no longer plays)
- [x] D2 Interactions imprecise: the player must look at the object (crosshair ray), not just be near it; accidental picks around the pot (a Usable is offered only while the crosshair is on it, tighter cone; non-Usable prompts such as the car still go by distance)
- [x] D3 Firewood can be added to the fire without holding it (hearth needs firewood selected in the hotbar; brazier and fire pit not changed)
- [x] D4 Fishing only works with the rod equipped (the rod and rack path already matched 1.0; casting now also clears hands-free so the rod is in hand)
- [x] D5 Ada's note cannot be read (opens the conversation dialog, one line per click)
- [ ] D6 Pantry broken: nothing inside, nothing can be grabbed (NOT reproduced: the dev screenshots show every shelf stocked with prompts, and the cooking check grabs from it; needs the exact steps that fail)
- [x] D7 Log minigame does not match 1.0; a log on the stump turns grey instead of keeping its colours (colour bug fixed: tint now starts from the log's own colours; the axe flow itself was already compared in C)
- [x] D8 Player freezes when stuck inside an object: add an unstuck / push-out (jam for 1 s while pushing: moves to the nearest free spot, else the last free one; untested in play)
- [x] D9 Driving: footprints still left, hand still visible, trees and scenery have no collision for the car (prints and mittens hidden while driving; every pine within 60 m of the road is solid; rocks and other props not checked)
- [x] D10 Quit crash (exit code -1073740771) after leaked RIDs at exit, and nodes piling up on Main menu then New game (cause found: model libraries and pond clones that were never added to the tree and never freed; quitting now leaks no meshes, shaders, textures or instances, only 121 harmless RefCounted objects. Menu <-> inn x4 holds at 6734 / 10673 nodes with no growth (`--inn --perf-cycle`). The crash itself was not reproduced, so it is unconfirmed that it is gone; 2,085 orphan nodes remain by design (static model libraries))

## E. QA pass on claude/port-stack-10 (Christian's Claude, 2026-12-05)
Run with `godot_console` on Windows, RX 6800 XT. "Verified" means I ran it and looked at the output or screenshots; everything not listed here was not tested.

### Fixed and verified
- [x] E1 `ERROR: Condition "slot >= slot_max"` 539x in `--check` (backtrace `usable.gd` `prompt_for`): `Tutorial` put Ada's note (a Usable whose label is a lambda on the Tutorial node) and the marker in the inn and never removed them, so `check_tutorial` freeing its Tutorial left a Usable with a dead lambda that errored on every prompt scan. `Tutorial._exit_tree` frees both. `--check` now has 0 of these (4 runs).
- [x] E2 Flaky `tutorial: expected the shop lesson, got notebook`: `check_tutorial` marked only 3 lessons learned and did not drop a lesson already picked up during the waits, so any other eligible lesson (or a lesson still active) could win. It now marks every lesson but `shop` learned and clears `tut.lesson`. Base `--check` passed 6 of 6 runs after the change. The flake did not show in my one run before it, so this is fixed by construction, not by watching it fail.
- [x] E3 The parse error `Expected indented block after if` does not reproduce: all four checks load every script they use with no parse errors, and a scan of every `.gd` for a block opener not followed by a deeper line found none. Most likely a merge artefact in an earlier branch.
- [x] E4 Frame time: `sky.gd` `_frost_step` called `inn.find_children("Frost", ...)` every frame, walking about 10,000 nodes (4 ms; found with `--perf-bisect`). Cached for 3 s (`_frost_nodes` already existed unused). `--perf-spots` mean ms, before/after: hearth 13.7/7.4, table 15.8/10.2, porch 20.0/13.5, yard 16.8/11.3, night snow indoors 14.2/11.4 (PERF.md's older table was 8.5/11.5/13.3/14.2: the HUD, film and lighting work had added about 5 ms since).
- [x] E5 Leak per Main menu/Continue trip: `Pond._build_shore` cloned a stone or reed and dropped it when the spot was not clear, 181 orphan nodes per trip. Now clones only when the spot is clear. `tools/qa_soak.gd` (`-- --inn --qa-soak 6`): orphans per trip 181 to 20, objects 201 to 40, node count steady at 10,885, memory flat (369 MB at every trip). The remaining 20 orphans per trip are `MarginContainer`s (key caps/HUD rows, see "Not fixed").
- [x] E6 Title screen: 8,044 draw calls and about 40 fps (4 shadow cascades to 100 m over the whole yard). Now 2 cascades to 45 m and `PerfTune`: 3,747 calls, about 50 fps in `--qa-soak`.
- [x] E7 Title screen at 1920x1080: a screen-sized pale square floated in the sky (the spike's `CPUParticles3D` billboard snow, 5 cm quads that grow to 100 px as they pass the camera). Removed; the inn's own `Snowfall` is 1.0's snow. Bright-pixel count in the sky region 10,840 before, about 600 in 3 runs after.
- [x] E8 Walk speed: the port walked at 3.2 m/s, 1.0 walks at 2.4 (run 3.6 is unchanged). Also missing and added: wading in deep porch/path snow slows by up to 42%, carrying a crate slows by 22% (1.0 `sink`, `N.crate`). Mouse look 0.0025 to 1.0's 0.0021 rad per pixel, pitch clamp 1.4 to 1.3. All four checks pass at the new speed. Footstep sound for running now follows the Shift key, not the speed.
- [x] E9 Closing the F9 cheats left the mouse uncaptured (needed a click to look again); it is captured again when a player exists (not on the title).

### Verified working (no change)
- Real key presses through `tools/qa_input.gd` (`-- --inn --qa-input <dir>`): J opens/closes the notebook (Esc and a second J), B opens/closes the upgrades board, Esc pauses (`get_tree().paused`) and resumes, H hides the HUD, F9 opens/closes the cheats, the hotbar keys run, W walks. `ui_open` and the mouse mode were right after every step (one exception, E9).
- Cheats list matches 1.0's admin panel entry for entry (all 13 plus Visitor spawn and Night jump).
- Interaction precision (`tools/qa_pick.gd`, `-- --inn --qa-pick`): aimed at each of 67 prompted Usables from 1.0-1.8 m, 60 picked exactly that one, 7 picked a neighbouring jar of the same ingredient in the pantry (harmless), none picked nothing. The pantry is stocked and every shelf prompts (D6 not reproduced).
- Looping sounds in the inn after a keypress tour: one fire crackle, one wind, one music track, no doubled loop (`qa_input.gd` lists every playing player at the end).
- No growth while idling in the inn for 150 s at 4x (`--qa-soak 0`): node, object and orphan counts flat, memory +2 MB.
- Quit: `--quit-after 5/30/120/600` frames in the inn and 5/120 on the splash all exit 0. The `-1073740771` crash did not reproduce; it was seen on a window close or Quit button, which I could not drive headlessly. Leaks at exit are about 160 objects (20 `MarginContainer`s and the RIDs they hold) and no crash.
- Window sizes 800x500, 1024x768, 1920x1080: the title and the inn HUD scale and stay readable.
- Driving: no mittens or boot prints while driving in the road shots; the wagon and headlights look right.

### Not fixed / could not verify
- [ ] Guide page key caps (`Tutorial.rich`, `[bgcolor]` runs) are as tall as the whole text line, so they look heavy next to 1.0's small caps (the card at the bottom uses real bordered controls and is fine). A fix needs inline images or a `KbdLine`-style row per paragraph.
- [ ] 20 orphan `MarginContainer`s per Main menu/Continue trip (HUD rows and key caps; not traced to one owner).
- [ ] `ERROR: Parameter "material" is null` (`material_get_instance_shader_parameters`) appears about 10 times per headless `--check`; it is the dummy renderer, windowed runs show none.
- [ ] Not played by hand for a full night: minigames (shovel, log, fishing, cookies, cocoa, soup), residents, quests, decorating and the shop were exercised only through the existing checks and shot tools. Nothing here proves they feel right.
- [ ] Sauna and ice hut roofs from inside and every angle, the curtain (A), the blanket (A), clock (A), hand light (D8): not re-examined beyond the shots in `outbuilding-shots`, which show closed roofs.
- [ ] `PERF.md` "still expensive": the yard looking at the woods is still 20.8 ms, 3,681 draw calls (the forest and the cabin's 2,700 meshes).
- [ ] The wagon start: `--inn` and Continue both put the keeper beside the parked wagon looking at its side, in the dark at dusk. By design of the 2.0 story, but it is a poor first frame; 1.0 starts on the porch.

## QA pass 2 (user report: stuck on bump, FPS single digits, shovel sounds, left click)
- [x] Bump stalls: `tools/qa_bump.gd` (wall-clock timing around test_move + move_and_slide) found the sauna's 7000-triangle trimesh colliders costing 15-38 ms per bump; dense mid-size meshes are now simplified convex hulls (`static_collision.gd`). After: sauna spots gone from the list; remaining spots are terrain 2-10 ms. Swept x -7..-3 only; the rest of the yard is not swept.
- [x] Left click interact (`player.gd`, interact on release): `tools/qa_click.gd` sends real mouse presses, 23 of 25 usables answered, 0 in the no-click control.
- [ ] Shovel/minigame sounds re-baked from 1.0's synth code (`Sfx.combo`, `Sfx.jackpot`), NOT listened to; runs are muted (`audio.gd` `_silent_run`).
- [ ] Not ported: yard snow heap digging, door drift, 1.0 `popStyled` pop-ups, `hitStop`.

## QA pass 3 (user report: prints, reindeer, hands, soup, floating props, sauna, hearth)
Checked with side-by-side renders against 1.0 (headless Edge on the 1.0 page, `tools/qa_ground.gd` on 2.0, same views; `QA_HOUR`, `QA_DEER`, `GS_EAT=wide` env switches).
- [x] Firewood mitten backwards: `_seat_spec` took the shoulder through the camera and world transform (the held group is already under the hand when 2.0 dresses it; 1.0 dressed it first). Now in the group's frame; armR equals 1.0's to 4 decimals. The same fix applies to every SEATS_FP hold (lantern, mug).
- [x] Left mitten flipping off the shovel: setting `quaternion` on the mirrored arm reset its scale sign every frame (`_aim_arm` now sets the whole basis); numbers match 1.0.
- [x] Guests eat soup with a spoon (1.0's hot/blow, dip, lift to an open mouth, tip the bowl at the end); the soup surface sinks as it is eaten and stays inside the bowl. 40-frame close-ups and wide shots checked.
- [x] Footprints washed out and glowing: vertex colours were sRGB fed in as linear, and the prints took no shadows. Both fixed (`npc_prints.gd`, also the keeper's prints); now match 1.0's blue-grey dents.
- [x] Reindeer prints: always laid (55 on one walk-in, 110 in the check) but nearly invisible white-on-white; visible after the colour fix (render of a real walk-in).
- [x] Floating yard props (grass, branches, bonfire, sauna, potties, ice hut, telescope, feeder, sign, sled): settled onto the terrain (`OutsideProps.settle`), measured gap now -0.02. Grass and branches under the sauna hide once it is bought (1.0 `SAUNA.clutter`).
- [x] Sauna logs and roof glowing orange at night: the hearth light (range 100, no shadows; 1.0's castShadow sits inside a comment) shone through the cabin walls. Now it casts shadows from an invisible box just outside the log walls only (`fire.gd _keep_light_in`), so the room is lit as before and nothing outside is. The sauna model itself matches 1.0 from 8 angles.
- [x] Firewood into the fireplace needed a look at the floor: the hearth usable now picks at the firebox (`qa_pick`).
- [x] Stuck on furniture and slopes: no stepping onto convex hulls or slopes, tiny decor has no collider, unstick when wedged. `--qa-walk-in` 0 stuck; outdoor `--qa-walk` 276 walks, 0 stuck, 6 frames over 60 ms (worst 87, measured while renders ran beside it).
- [x] Hearth shadow cost: `--perf-spots` 8.9 to about 10.6 ms by the fire with dual-paraboloid shadows (run-to-run noise is about 2 ms; outdoor spots unchanged within noise).
- [x] Hotbar: the Firewood slot now shows 1.0's three-log sprite and "3x" (`hud_hotbar.gd` had no `wood` entry). Render matches 1.0.
- [x] Shovel progress bar not like 1.0: redone in QA pass 4 below.

## F. Minigame pads 1:1 with 1.0 (Kevin, 2026-12-05)
- [x] F1 Every pad is now 1.0's own drawing code ported line by line (`scripts/pad_art.gd`, `PadArt`): the axe (stump, log, end grain, sweet spot, the pixel axe sprite, sway, swing down, glance and spark on a miss, the split into two tipping half-logs with chips), stir, seasoning, pour, marshmallows, dough pick and scoop, and the Dutch oven. Bursts (`padBurst`), the miss shake, the `padin` slide, the axe pad while you only look at the block, the seasoning and dough pads lingering (`padHold`), and the arms giving out after 4.5 s are back. `node godot/tools/pad_ref.mjs` renders 1.0's real pad code in headless Chrome; `godot_console --headless --path godot --script tools/pad_shots.gd` draws the same 17 scenes with PadArt and diffs them: 0 px differ on 16, 9 px on one split frame (its wood chips are random). Side-by-sides in `screenshots/pads/cmp_*.png`.
- [x] F2 Axe swing lag and the missing 3D split. The pad's split half-logs now draw on the GPU (`scripts/pad_split_gpu.gd`: the same points and projection in a vertex shader, two 112x80 SubViewports layered under and over the axe; 7-8 px differ from 1.0, its random chips), the stump and log are drawn once per log and copied, and the half-log models build on a worker thread. In the yard the log splits into three bark-and-wood wedges that fly, tumble, bounce twice with a thud and rest, then hop and pop (1.0's updateSplit), with a crack on blows that don't split and a small camera shake (`chopping.gd`, `_start_split`/`_update_split`). Frames: `godot --path godot -- --inn --chop-shots <dir>`.
- [ ] F3 Labels under the pads show "E" as plain text, not 1.0's `<kbd>` cap; the label does not fade with the split.

- [x] F4 Wood chip particles at the block and the yard pines removed (Kevin).
- [x] F5 Walking hopped and lagged. `_step_up` lifted the keeper a full 0.35 m whenever anything touched the capsule (a floor seam, a tree, a wall) and dropped him again: 2-10 hops per walk in `--perf-walk`, now 0. It now steps only after the last slide met a wall, rises by the ledge's real height from a sweep down, and the eye eases over it. Physics is Jolt now (`project.godot`): with Godot Physics, touching the cabin shell's 95,600-triangle trimesh cost ~5 ms per `move_and_slide` (24 ms per 5); with Jolt 0.6 ms, inside walking physics 8.5 ms per tick down to under 1. Small props' convex hulls are simplified, since Jolt rejected the stump top's raw hull. `godot --path godot -- --inn --perf-walk` prints hops, end height and wall costs.

## QA pass 4 (Christian's 'Next Batch of Game Fixes', 2026-12-05)
- [x] Soup: a two-bubble mixing sound on every circle, `Sfx.combo` notes for good/great stirs (rising with the combo) and a perfect seasoning, and a pinch sound per salt pinch. Muted in runs: NOT listened to.
- [x] Path: 1.0's `Prop_pathstones` were never placed; now at (2.35, 8.225) under the path snow (`outside_props.gd`), uncovered when shovelled (QA_SHOVEL render).
- [x] Clock: the night clock stopped whenever any panel set `ui_open`, so it froze while the notebook was open; 1.0 keeps simulating in 'play'/'dialog'. Now only real pauses stop it (`night_clock.gd`, `nbOpen`). QA_CLOCK: 1.15 s of night per 3 real s with the notebook open (the tutorial rate), 0 in the pause menu.
- [x] Shovel: why earlier fixes failed: the old bar was a separate CanvasLayer widget, not 1.0's `.sprog` row inside the prompt, so tweaks to it never matched. Now `shovel_bar.gd` is that row (62x4 gradient track, ring, glow, bump, eased width, 'Path n% clear', milestone words, '+n%' gain) under the 'E: Hold' prompt, shown on 1.0's condition (`porch_snow._update_bar`). Bite sounds `shovel_bite`/`shovel_bite_deep` baked from 1.0's startScoop; finish chime and `coin_fly` on a clear path; snow lump (`Item_snowload`) on the blade during the lift (`hands.gd`). QA_SHOVEL run: lump visible, bar 0% -> 16%, full path 1.00, chime once, 'Path clear!'.
- [x] Log sled moved beside the chopping stump on the feeder side, off the path (`inn_dress.gd`).
- [x] Bonfire and seats rebuilt in `build_props.py`: two stone courses with snow, ash bed, charred logs, coals, a six-log teepee with kindling and birch curls, a spare-log stack, bark-ridged stump seats, a wool blanket on one. props.json +290 KB.
- [x] Grass/branch snow mounds used the plain 'OutSnow' material; 1.0 swaps it to pileMat. Now the yard snow shader in EFF3FA (`snow_look.gd`); render matches the surrounding snow.
- [x] Guide: 29 cards rewritten shorter, lesson keys kept (`data/tutorial_data.gd`); `tools/port_tutorial.mjs` keeps the hand-written GUIDE and only regenerates ADA_NOTES.
- [ ] Not ported: 1.0's snow-bit burst when a path section clears. `coin_fly` is only used by the shovel so far.

## QA pass 5 (Christian's second batch, items 9-16, 2026-12-05)
- [x] Pause menu: every button (menu, Settings tabs, Guide) plays 1.0's soft `tick` on click (`pause_menu._clicky`; buttons built later are hooked through `node_added`). 1.0 has no menu click sound, so `tick` was chosen. Tested in the main `--check`; not listened to.
- [x] Residents walking in: 2.0 never ported 1.0's rule that opening the door lets knocking guests in (`toggleDoor` -> `arriveKnocking`), nor 'the door is already open, come straight in'. Now `fire.set_door(true)` calls `Guests.let_in`, E on a knocker opens the door, and a guest reaching an open door walks in. They also no longer sink 7 cm into the porch boards on the way. `QA_DOOR=1 --qa-ground`: knock, door opens, the guest walks through at x 2.0 with the door at 1.5 rad, sits after 9 s, no jumps (the 0.12 m steps line up with the screenshot pauses).
- [x] Left click: holding the shovel or axe blocked every left-click interaction. 1.0 only lets those tools take the click when they dig or raise (`shovelPress`/`chopPress`); now the same through `n.clickUsed`. `--qa-click`: 24/25 hands free, 25/25 with the shovel, 25/25 with the axe.
- [x] Biscuit's Zs (and guests'): Label3D 'z' drew no rim and looked grey. Now `SleepZ`, a sprite of 1.0's own zTex (baked from 1.0's canvas code at 4x into `assets/sleep_z.png`) with 1.0's 2.8 s drift, sway, growth and fade; Biscuit's at .65. Close-up rendered.
- [x] Music: the record player (Teodor's gift, 1.0's only way to switch music) was never made usable. Now E on it: 'Play the next record (name)', a wood clunk, 'Now playing', and seated guests' music wish is met (`inn_use.gd`, `Sfx.next_record`). The `--check` cycles all three tracks. Not ported: 1.0's three generated songs between the tracks.
- [x] Curtains: the prompt only showed within ~13 degrees of the window centre. Each panel now has its own Usable with a look-ray test against its bounds (`decor._ray_on`); the `--check` aims at a panel and draws and opens it.
- [x] NPC speech font: guest bubbles were in the Silkscreen pixel font; 1.0 draws them in 700 Nunito 26px. Now Nunito (`guest_bubble.gd`), and the porch visitors' lines too (`visitors.gd Say`). Guest bubble rendered; the porch line not rendered.
- [x] Creepy single note: `SFX_LOG=1` over two idle minutes logged the wall clock's strike 21 times (6, 7 and 8 strikes as the fast afternoon hours passed). It is a bare 392 Hz sine (the most tonal baked sound, 0.98) with room reverb. Its sound is removed (`audio.clock_strike` no longer connected); `hour_struck` still fires. After: gusts, beams, owl, cat, wind and fire remain. Not listened to (runs are muted); if it was something else, the next candidate is the far owl hoot.

## QA pass 6 (Christian's third batch, items 1-11, 2026-12-06)
- [x] Telescope: after standing up WASD walked the wrong way. The sit/stand blend wrote the camera's global transform every frame, so yaw stayed in the camera's own rotation after the blend. Now the blend keeps the camera's local yaw and roll at 0 (`player._camera`). `QA_SCOPE=1 --qa-ground`: 5 sit/stand rounds with mouse turns during the blends, camera local yaw 0 each time, walking within 9.5 degrees of the view (the scope's collider nudges it). Before: 175 degrees off.
- [x] Bonfire seats: three stumps like the chopping stump (ridged bark, dark furrows, ringed and cracked top, root nubs), a bit smaller and seat height (`seat_round` in `build_props.py`). Rendered.
- [x] Fence and gate: Blender `Prop_fencepost`, `Prop_fencerail` and `Prop_gateleaf` (boards, crossbars, brace, hinges, latch, a wreath) laid on 1.0's fence line and merged per material, each post on the yard ground (`yard_fence.gd`). The gate opens as the keeper, a guest, Hob or a porch visitor nears it and shuts behind them with a soft clack (1.0 `updateGate`). `QA_GATE=1 --qa-ground`: out and back twice, it opens to 1.00 at the gate and shuts to 0.00 after, two clacks. Rendered.
- [x] Window frost: 2.0's shader drew fbm haze, which read as milk. Now each pane uses 1.0's own fern pattern (baked from 1.0's `frostPattern` by `tools/frost_ferns.html` into `assets/frost_ferns.png`) under the same coverage map, coloured to match 1.0 on screen (pane averages 165-181 / 181-186 / 208-209 vs 1.0's 169-186 / 181-198 / 204-222). Rendered beside a 1.0 render with `cheatFrost`.
- [x] Petting hearts: 2.0 had 7x6 pixel hearts. 1.0's are its `hearts` particles: tex.flake (a soft round glow), additive, pink [1, .45 -> .65, .55], rising .5 m/s for 1.4 s. Now the same for Biscuit, the kittens and guests (`Cat._heart`, `guests.hearts`). Rendered.
- [x] Reading lamp: Blender `Decor_lamp` (turned base, brass collars, pleated shade with red trim bands, pull chain), with a glowing shade and bulb (`inn_dress.gd`). Rendered.
- [x] Floating snowman and crates: the crate spots and the snowman assumed ground at y 0; the yard is at -0.06 there. Crates now stand on the ground found under each spot (`Visitors.crate_spot`, also Hob's set-down), the third flush on the first; the snowman sits 9 cm into the snow. QA LOW: crates -0.02 into the ground, snowman -0.10. Rendered.
- [x] Door sign: its prompt reached through the closed door from indoors. Now only from the porch (`night_flow._on_porch`). `QA_SIGN=1 --qa-ground`: indoors the prompt is the door and the sign stays Closed; from the porch it flips Open.
- [x] Pillows: the cot and loft pillows were other shapes; now all three are 1.0's pillowGeo in the same cream (`BedQuilt.swap_pillows`). Rendered.
- [x] Prompts: shortened to 'E: verb thing' everywhere, no how-to text or parentheses; cooking and cocoa keep only a short status (42%, golden: now!). Lower case after 'E:' throughout. Checks updated.
- [x] Wipe sound: it was the notebook pencil `scribble` pitched up (the crunch). Now 1.0's own squeak every 0.3 m of rubbing (baked `squeak`), plus a looping cloth rub (`wipe_loop.wav`, baked by `bake_sfx.mjs`) whose volume follows the cloth's speed and that stops the moment the button is let go. `QA_FROST=1 --qa-ground`: two rounds, loop playing while rubbing, -80 dB with the cloth still, stopped on release. Runs are muted: NOT listened to.

## Deforming yard snow (2026-12-06, after the 80.lv Frost Kin article)
- [x] Yard snow dents under every foot and fills back in: `SnowTrails` (trail map wrapped over the world at 2.5 cm a texel with a timestamp fade; ground map rasterised from `Yard_terrain`; a 16 m ring of 8 cm snow round the camera that dents for real, the terrain sinking under it; trails shaded on the terrain out to 40 m). Feet on the yard terrain stamp it instead of placing a print mesh; porch and path snow keep the old prints. `--inn --check` checks the ground map against the collider, dent, rim, fill-in and shovel. `QA_TRAIL=1 --qa-ground` stamps a walk for renders. Rendered at dusk: no seam at the ring edge, no holes.
- [x] Porch and path (shovelable) snow dents the same way: footprints there stamp the trail map and the cells sink by it (snow.gdshader mode 3, never deeper than the snow); a shovel bite wipes the dents it scoops. Checks pass; not rendered yet.
- [ ] Not done from the article: grooves along a swinging foot, fires melting snow, the middle and outer rings (past 8 m trails are shaded only), tyre tracks on the drive.
- [ ] Flaky, not from this change: main `--check` failed once on "roof snow: the clump did not fall (3.31 to 3.02)" and passed on the next runs.
