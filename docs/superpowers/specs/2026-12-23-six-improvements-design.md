# Six improvements: photo mode, collections, snowballs, winter moving on, wardrobe, sled run

Kevin picked these six on 2026-12-23 and asked for them to be built without questions. Everything marked "my call" was decided by Claude and is his to change. Each one is its own pull request, in this order; none is merged without him. See [[Home]].

**Why:** the game has a lot to do at night, but little to keep, little to play with outside, and night 20 looks like night 2. Three of these give the player something to keep (photos, collections, clothes), two give them something to play with in the snow (snowballs, sled), and one makes the story's end feel near (winter).

**Not in here:** controller support, a playtest bot, the power cut, sauna, telescope and procedural guests. No change to the town's own scenes (Christian's).

## 1. Photo mode and album
- **P** on foot (or "Photo mode" in the pause menu, which also works in the car) freezes the game and lets the camera fly, up to 15 m from the keeper and never through a wall.
- A small paper panel lists the settings; arrow keys pick and change them, the wheel zooms, a click takes the picture: zoom, tilt, focus distance, blur, light, frame, keeper shown or hidden.
- Pictures are saved at full size in the game's own folder (`user://photos`), and glued into a new **Album** section of the notebook, two to a page, with the night, the hour and the place. Taking one out of the album takes two clicks and leaves the file.
- My calls: sitting or driving, the keeper cannot be shown (they have no sitting pose). No filters beyond light.

## 2. Collections page
- One notebook section, **Collection**, that shows how far along everything is: fish, constellations, recipes, guests met, keepsakes, records, postcards, arcade prizes. Each line has a count and a bar of ticks; the constellations also get pages of their own, drawn as star maps (today a found one has no page at all).
- It only reads what the save already tracks. My call: no reward for finishing one yet.

## 3. Snowballs
- With empty hands outside on snow, hold the right mouse button to scoop and aim, let go to throw. Real flight, a burst and a white mark where it lands.
- Guests outdoors and townsfolk flinch, say something and some throw one back. A hit on a pine's boughs drops their snow. Biscuit runs after it, and is puzzled that it is gone.
- My calls: nobody is ever hurt or cross for long; a guest's rating never changes.

## 4. Winter that moves on
- One number, 0 on night 1 to 1 on night 21, read by everything: deeper snow on the roofs, sills, fence and banks, longer icicles, and a decoration added at the inn every few nights until the solstice. After night 21 it stays at its fullest.
- My call: the look only. No new chores and no slower walking, so the balance does not move.

## 5. Keeper's wardrobe
- Coats, hats and mittens to choose from at the peg rail by the door, for a few coins each. They show on the keeper in photos, in the shadow, and on the first-person sleeves and mittens.
- My call: colours and hats on today's keeper models, not new bodies.

## 6. Sled run
- (Moved 2026-12-23 from beside the inn to the High Pass mountain, finishing by the main road.) A sled by the top of a slope; E to sit, lean with A and D, a gentle packed run with bumps, a best time kept. You walk back up, or press E to be back at the top.
- My call: you can tumble into the soft snow but never get hurt.

## Approaches
- **Photo mode as a scene tree pause** (picked) or slow motion: a pause is what makes a snowflake or a wave catchable, and nothing in the game can go wrong while you frame it.
- **Album in the notebook** (picked) or a screen of its own: the notebook already draws glued-in photos, and it is where the player looks things up.
- **Winter as one number read everywhere** (picked) or new models per week: one number cannot get out of step with itself, and costs no memory.

## Checks
Each has a part in `--inn --check` or `-- --check`, and close-up pictures in the real game, clear and foggy.
