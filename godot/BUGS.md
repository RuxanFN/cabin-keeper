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
- [ ] Journal (notebook) loads slowly and is missing icons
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
