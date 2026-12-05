# Christian's playtest list (2026-12-05, build = claude/port-stack-6)

Every issue found by playing the Godot port. Fix them, tick them off here, keep this file in step with the code.
Groups say which session owns it. Rule: no game numbers or rules change, only looks, feel and bugs. 1.0 (`cabin-keeper.html`) is the reference.

## A. Look and lighting (parity session: sky.gd, film, scenes, shaders, models)
- [x] Lighting is terrible (ACES at 0.9, film pass, moon and ambient turned down, window frost starts clear, hearth light moved into the firebox with 1.0's falloff so the room is lit from the fire like 1.0; parity PR 23, still a little brighter outdoors and near the chimney than 1.0)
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

## D. UI and minigame presentation (HUD session, from Christian's second list)
- [x] Minigames zoomed out too far (1.0 draws every pad at clamp(240px, 25vw, 380px) wide, right of centre, with a nipped dark card and a Nunito label; stir, seasoning, cocoa pour, marshmallows, dough and the axe pad were a fixed 2x with no card, now `PadFrame`; the 1.0 camera does not move for minigames)
- [x] Cookie selection screen does not match 1.0, no selection sound (cookies not picked are dimmed as in 1.0; tick on choosing, pickup on confirming)
- [x] Hot cocoa: presentation and sounds (ladle at the start of the pour, tick and plop for marshmallows, plop for each cookie, as in 1.0)
- [x] Fishing minigame pixel art very poor (the pad is now a 112x80 pixel canvas, `PadPx`, with 1.0's `fish.png` and `fishgold.png` sprites and whole-pixel rings, lines and ellipses; `--fish-shots`)
- [x] Top-right text, especially the key buttons, extremely blurry (PR 113 fixes the clotting dark key letters; not done here: Silkscreen is drawn on an 8px grid, so 10px text is soft, an 8px size would be crisper)
- [ ] Overall UI still low quality vs 1.0 (done: title buttons, pause and settings views, cheats list, shop, ledger, pads, HUD hints. Open: the title's Settings tabs and key list, the axe pad is still vector shapes instead of 1.0's pixel stump, log and axe sprite, Silkscreen text elsewhere at sizes off the 8px grid)
- [x] Journal flickers and shows the previous page when switching pages (the landed sheet now stays over the page meshes for 3 frames until their viewports have re-rendered), and loads slowly (prebuilt)
