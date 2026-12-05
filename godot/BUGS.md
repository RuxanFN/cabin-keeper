# Christian's playtest list (2026-12-05, build = claude/port-stack-6)

Every issue found by playing the Godot port. Fix them, tick them off here, keep this file in step with the code.
Groups say which session owns it. Rule: no game numbers or rules change, only looks, feel and bugs. 1.0 (`cabin-keeper.html`) is the reference.

## A. Look and lighting (parity session: sky.gd, film, scenes, shaders, models)
- [ ] Lighting is terrible (1.0 is darker and moodier: firelight pooling, ACES tonemap)
- [ ] No film grain
- [ ] Fence removed
- [ ] Bed texture messed up
- [ ] Snow spawns inside the cabin
- [ ] Curtain way too far out
- [ ] The logs in the holder (log rack / hands) are stretched
- [ ] Weird block coming out of the indoor rocking chair
- [ ] Blankets don't cover customers when they are sleeping
- [ ] Hot cocoa mug holding model is backwards
- [ ] A lot of pixel art removed and replaced with really low quality art (`assets/px`, icons, bubbles, dishes)
- [ ] Clock doesn't actually tell the time any more (wall clock hands)

## B. HUD, menus and UI (HUD session: hud.gd, title, pause, journal, tutorial UI, cheats)
- [ ] Entire HUD messed up (1.0: Night/clock/weather/coins, Fire/Cabin/You bars, hotbar tile, J/B/H buttons)
- [ ] Entire main menu missing (title screen with the inn sign, New game, Continue, Settings, etc.)
- [ ] All menus look terrible, including minigames' UI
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
