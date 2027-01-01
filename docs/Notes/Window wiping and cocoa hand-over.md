# Window wiping and cocoa: hand-over (2027-01-01)

Branch `claude/windows-cocoa-6b311b`. Stopped early: usage limit. **Only the clay models exist. No game code is changed, and nothing has been run in the game.** Delete this note when the work is done.

## Done
- `build_clay_props.py -- chores` writes `clay_chores.glb`: `Item_wipecloth` (the rag) and `Cocoa_spill` (`RunAt0..3` at the mug's rim, `Puddle`). Seen only in Blender's preview, without a hand. Not yet in `Hands.CLAY`, not imported.

## Curtains: cause not found
- Not the import's block cutting: `clay_beds.glb` has no import script. Each panel is one node with two surfaces, `Curtain` and the darker hem `CurtainD`, which meet at y -1.150.
- Not looked at in the game yet. Worth testing: that seam, the gather in `curtain.gdshader` (`tied`), and the panel's 0.34 width when open (`Decor.OPEN_K`).

## Wiping: measured, and the plan
- The bars stand about 6 cm in front of the frost on the room side: one cross on the side windows, two uprights and a crossbar on the front one. The hand has to ride over them. The `windows` upgrade's second sash sits 9 to 14 cm in; idea: slide it up into the wall while wiping.
- Cloth: z 0 is the glass, fingers to +Y, made for the `cradle` mitten with its middle 6 cm off the glass.
- `WorldArms.reach` takes `side` to bend the wrist and `back` for the back of the hand, so the palm can lie on the glass.
- View about 0.46 m from the glass, following the hand, and high enough that the sleeve clears the sill.
- `Cooking` writes `player.still` and `hands.stow` every frame: a new close view must run after it. Ease out on letting go, stepping away or finishing.
- Keep `start_wipe`, `_move` and `_end_wipe`: `check_player.gd` calls them. Keep `_squeak_soft` (the new sounds).

## Cocoa: what the pads do today, all to carry over
1. E or click at a ready kettle starts it, with the lid's sound. A guest may want it to the brim, with a note.
2. Hold to pour, let go to stop. The kettle leans with a delay, and what is in the air still lands.
3. The sound climbs as the mug fills. Gold and good bands show where to stop.
4. Over 1.0 it spills; pouring stops at 1.06. Under 0.12 is a slip: the pour goes on, or ends if you walk off.
5. Settled for 0.12 s it is graded (`Cocoa.on_pour_done`: quality, streak, coins), and the mug shows for 1.25 s.
6. A perfect pour gives three marshmallows, the last one sometimes golden: aim with the mouse, E or click drops. In, off the rim, or missed; 14 s at most (`on_drop_done`).
7. An open menu holds the pour.

Plan: the room's own kettle (spout on +X, wooden grip on top) and `Item_mug`, whose `CocoaTop` can rise and whose `Mallow0..2` can be hidden until they land. `Liquids` already makes it slosh.

Uses to change when the pads go: `notebook.gd` (`busy`), `check_cocoa.gd`, `tools/` `qa_keys`, `trailer_shots`, `pad_strips`, `pad_shots`, `pad_cozy_shots`. `CozyCocoa.COPPER` is used by `cozy_coffee.gd` and `cozy_syrup.gd`. Dough, icing and oven stay in `CocoaPads`, drawn by `CozyCookie`.
