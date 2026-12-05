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
- [ ] Cheats missing in the cheats menu (1.0 list: coins, jump to night, frost the windows, spawn visitors...)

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
- [ ] 2. Sauna roof has holes (not reproduced: roof close-ups from above, the gable, the eave and the back in `d_before/sauna_*.png` show a closed roof; the slabs cross over the ridge in `build_props.py`. Needs the angle or hour where it shows)
- [x] 3. Doghouse roof is detached (the "doghouse" is the ice-fishing hut `Prop_icehut`; its roof tilts back, which lifted the front edge about 14 cm over the walls. `build_props.py` adds two side fillers and a front board under the roof, `props.glb`/`props.json` rebuilt, so 1.0 gets the same fix; `d_before/ob/out_icehut.png` vs `d_after/ob/out_icehut.png`)
- [ ] 4. Logs against the sauna use outdated models (use the newer ones as in 1.0) (the split wood on the sauna's south end is `Prop_sauna`'s `SaunaWood` from props.glb, the same data 1.0 draws; `assets/models/props.gltf` is a gitignored copy, so re-run `node godot/tools/sync_assets.mjs` if yours is older. If 1.0 now uses `Item_log` there, say where)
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
- [ ] Overall UI still low quality vs 1.0 (done: title buttons, pause and settings views, cheats list, shop, ledger, pads, HUD hints. Open: the title's Settings tabs and key list, the axe pad is still vector shapes instead of 1.0's pixel stump, log and axe sprite, Silkscreen text elsewhere at sizes off the 8px grid)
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
- [ ] D10 Quit crash (exit code -1073740771) after leaked RIDs at exit, and nodes piling up on Main menu then New game (partly: orphan model libraries in Hands and Cooking are now freed, leaked meshes at exit 4000 -> 116; crash not re-tested, remaining orphans and the node-count check still to do)
