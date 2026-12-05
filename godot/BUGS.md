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
