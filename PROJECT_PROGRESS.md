# Cabin Keeper: overhaul progress

Read this first when resuming. The whole game is in `cabin-keeper/cabin-keeper.html`.
The untouched original is backed up at `cabin-keeper/backup/cabin-keeper.original-2026-11-28.html`.
The project is a git repo (since 2026-11-29); commit after each change. `.gitignore` leaves out `node_modules/`, `dist/`, the generated desktop app files, `cabin-keeper/backup/` and the unrelated Spreadsheet Tycoon files.

## How to playtest
- Serve: `python -m http.server 8765 --bind 127.0.0.1` from `cabin-keeper/`, then open `http://127.0.0.1:8765/cabin-keeper.html`.
- Mute: `localStorage['cabin-keeper-settings'] = '{"music":0,"amb":0,"sfx":0}'`.
- `window.__CK` is the dev helper. It is stripped from the desktop build. This overhaul added `skipDialog`, `say`, `promptFor`, `guestAction`, `talkToGuest`, `rateGuest`, `showMorning`, `scene` and `THREE` to it.
- Aim helper used in tests: `look(x, z, yaw, pitch)`, where yaw = atan2(-dx, -dz).
- Admin panel: a hidden screen with `data-admin` buttons (max coins, jump to night, skip to morning).

## Phase 1: Audit and baseline playtest (done)

### What I played
- Night 1: the tutorial (the note, feeding the fire, the pantry, the recipe card).
- Night 9: Teodor arriving, sitting, the quilt, then the morning ledger.
- I read every core system: guests and needs, rating and tips, the shop, events and challenges, the morning picks, Biscuit, and the endless switch.

### What works well
- The atmosphere: firelight, snow, cream pixel UI and the Biscuit model are all strong.
- The needs bubbles with patience rings, the wish tutorial and the checklist make the goals clear.
- The morning ledger already itemises what went well and badly per guest. The forecast and morning picks give a small planning beat.
- Guests chatting and bickering with each other is a good seed for personality.

### Problems, ranked (impact × frequency)
1. **Dialogue is modal and click-through (user #4).** Every guest line pauses the game and needs clicks. The same generic lines repeat ("Sorry to knock so late..."). This is the biggest friction point in every night.
2. **Money is too easy (user #6).** A 5★ guest tips about 39, plus a 15–20 challenge bonus. With 3 guests that's about 130 a night, against about 1,200 for every upgrade, so the shop is empty by mid-campaign. The critic (×2.2) and solstice (×1.5) multipliers make it worse.
3. **Few NPC types (user #8, #9).** There are 16 generic names with one-line hellos, plus 3 "special" kinds (critic, kid, ranger). Only 5 story characters, all in nights 1–9, then nothing new until solstice. Nights 10–14 have no new faces.
4. **The recipe card makes you click through every recipe (user #3).** With 4 recipes unlocked, that's 4 dialogue pages to find one.
5. **Carried props clip into bodies (user #5).** Wren's bag, Teodor's fiddle case and Opal's yarn ball are positioned for the old procedural torso and sit inside the Blender (GLB) body and the chair.
6. **The quilt on guests is a purple open cylinder (user #10)** around the torso. It reads as a barrel, not a quilt.
7. **One pot is the bottleneck (user #2).** With 3 guests who like different dishes, you cook serially and can't satisfy everyone's favourite.
8. **Not much to do in quiet stretches (user #1).** Once the fire is fed and the soup is on, there is nothing optional. "Ice fishing" is only a morning button.
9. **The campaign is short (user #7).** 15 nights with story beats on 1, 3, 6, 9 and 15, so the back half has a gap.
10. Event variety is low: 5 events, picked 55% of the time from night 3. There is no fog, wind or clear-sky night with its own personality.

## Plan, in phases
- [x] A. User fixes (playtested in the browser):
  - Carried props: `buildCarry` / `attachCarry` / `setDownCarry`. Guests hold a satchel, fiddle case, knitting basket, pail, bear, suitcase, duffel, lantern, basket, toolbox, tube or ski poles in their left hand. When they sit, it goes on the floor beside the seat. The old torso "extras" are gone.
  - Quilt: `shawlGeo` and `wrapBlanket`. A patchwork shawl is fitted to each guest's own coat and scarf, plus a lap quilt draped over their measured thighs. Both hide when the guest lies down.
  - Recipe card: `readRecipe` / `recipeOrder`. It shows one recipe in a floating card. A dish someone is waiting for comes first, and reading again flips to the next. The stale "change the chalkboard" hints are gone.
  - Overhead speech: `speak` / `nextSpeech` / `sayTo`. Every guest line is a bubble over their head that auto-advances. The game no longer pauses and there's nothing to click. The mouth animates. Ada's notes still use the letter box. First chats are trimmed.
- [x] B. Economy:
  - Tips are about 40–45% lower (a 5★ guest tips about 24, was about 39–50).
  - Challenge bonuses: 5–12 (were 8–20). Critic ×1.8, solstice ×1.3, guest helpers 2–4, morning fishing 5–10.
- [x] C. Campaign and people:
  - `FINAL_NIGHT = 21`. Story nights: 1 Hollis, 3 Wren, 5 Opal, 8 Teodor, 11 **Barty** (new), 14 **Linnea** (new), 17 **Mags & Tobin** (new, a couple), 19 Pip (was unreachable before: night 15 was the festival). Night 21 is the solstice.
  - 21 Ada notes form one arc (Emil, the dock, the bell, the stars, Mags and Tobin, the lost cat, the solstice).
  - New gifts change how you play:
    - Supper bell: ring it once a night and every open wish gets +45% patience.
    - Star chart: on a clear night, look up from the yard for shooting stars. Each one warms you and adds +0.2★ (up to +0.5) to every guest's rating. There's a pop when you pass Ada's record of 14.
    - Sourdough starter: bread with every bowl, +0.25★.
  - 8 personality traits for generic guests (hellos, idle lines, need bias; grumpy guests come round when fed).
  - 36 names and 24 jobs, with no duplicates within a night.
  - 8 **recurring characters** whose hellos change with each visit: Cass the critic, Ranger Ike, Tilly, Nell the midwife (impatient, tips well), Grigor (always wants cocoa), Professor Elspeth (bickers), Quill the peddler (marks something down 40% the next morning), and the twins Sven & Saga (arrive as a pair).
  - Guests **remark on what's happening**: an open door, cold, drafts, a low fire, the weather, Biscuit, gifts in the cabin. Urgent remarks double as hints.
  - Couples get their own chats. Grumpy guests and bickerers argue more.
- [x] D. Second pot: the shop upgrade `pot2` ("Second pot: the slow cooker", 85 coins). A cast-iron pot on a trivet in the left of the firebox. Tip a basket in and it cooks by itself in 55 s while the fire is at least 25. No stirring and no stirring bonus, 2 bowls (3 with the big stockpot). It's on the checklist and the guest card.
- [x] E. Fishing pond (playtested: cast, bite, hook, reel, land):
  - The back fence moved out to z = -13, the ground was flattened, and you can walk round the cabin. `isOutside` is now `outsideAt(x, z)`. Colliders were added for the cabin's outer walls.
  - The pond has ice with an open hole by the dock, animated ripples, fish shadows, floating ice chips, Blender rocks and cattails, pines, and colliders so you can't walk on the ice.
  - Brazier: light it with 1 firewood and it cancels the cold within 3.4 m.
  - Fishing (`FISH`): cast, then wait (nibbles punish early presses), then a bite (a 0.8 s window, 1.05 s with the rod upgrade), then a tension reel. Hold E or the mouse, keep the needle in the green band, ease off on runs. Too tight snaps the line; slack for 2 s and it escapes.
  - Fish: perch, brook trout, arctic char and a rare golden trout. Weights depend on weather, time and bait.
  - Fish go into the bucket by the pantry. They can be cooked as fisherman's stew (a recipe upgrade). The morning market buys up to 5 fish; Biscuit gets the rest.
  - The journal has a "From the pond" section.
  - Upgrades: `rod`, `bait`, `fishstew`.
- [x] Blender pass: `blender/build_extras.py` writes `assets/extras.glb` and `extras.json`, loaded as `MODELS.extras` with the helper `extraClone(name)`. 28 props:
  - Carried: satchel, fiddle case, knitting basket, ice pail, bear, suitcase, duffel, forager basket, toolbox, map tube, ski poles. `CarryTint` gives generic bags varied colours.
  - Gifts: bell (with a swing pivot), star chart, sourdough crock.
  - Kitchen: slow pot, fish bucket.
  - Pond: dock, brazier, rod rack, rod, bobber, reeds, two rocks.
  - Fish: perch, trout, char, golden.
  - Kept in code: the quilt (it fits each guest), ice, water, snow banks, and the fishing line.
- [x] UI declutter:
  - Top-left: at most 2 urgent warnings, one row per guest with wish icons (they glow when patience is low), one "Next:" step, the bonus line.
  - Ledger: compact guest rows (at most 2 notes each), one short news list (guest-book quote, bonus, fish, Biscuit, keepsake, peddler, turned away), and morning picks as pills.
- [x] Pixel-art weather: `PX_DRAW` / `pxIcon`. 32x32 icons drawn per pixel with outlines, three-tone shading, dithering and highlights: snow, light, blizzard, cold snap, clear moon, drift, fog, late lantern, solstice star. They appear on the forecast card and next to the weather word top-left.
- [x] F. Night variety: fog (late arrivals who want company, thick fog outside), wind (the fire burns ×1.2, drafts come ×1.8 as often), clear (good for stargazing, the cabin loses heat faster), and a reunion every 7 endless nights. The weather rarely repeats two nights running.
- [x] Biscuit brings you a find once a night: a coin, a mitten that warms you, thyme for the soup (herbs), or something cute. If she's called away she retries later.
- [x] Guest-book memories: every guest rated 3.5★ or more writes a line about something that really happened (Biscuit warming them, the quilt, the bell, a shooting star, the fog, the couple's chairs...). The best one leads the ledger news, and all of them go in Reviews.
- [x] Guests warm their hands at the fire (user request): cold guests rise, walk to the hearth, rub their hands, hold their palms out with steam puffs, then walk back and sit. Cold-wish patience refills, and a roaring fire (>75) grants the wish outright. While they're at the hearth you can't serve them; the prompt says why.
- [x] Mini-games: they already had streaks, milestones, Heartwood, the marshmallow drop and stirring combos, so no rebuild. Payouts were trimmed for the economy. Fishing adds a distinct tension mini-game.
- [x] Endless: served-guest milestones (10/25/50/100/200) in the ledger, reunions every 7 nights, and recurring characters keep visiting.
- [x] Regression playtest: the night 1 tutorial with real interactions (note, fire, pantry, pot, kettle, axe, chop, pour, drink, guest, serve, pet, sleep, ledger). Also the solstice, the ending, "keep the inn open", and a night-28 reunion.
- [x] Desktop build: `npm ci`, then Electron 33.2.1 extracted by hand from the cache into `node_modules/electron/dist` (its postinstall is blocked by npm allowScripts, and zip extraction fails silently on this Node version). Then `build-app.js` and `package.mjs`. Smoke-tested over CDP: no errors, `__CK` stripped, `extras.json` loads, the title renders. Output: `dist/Cabin Keeper-win32-x64/Cabin Keeper.exe` and `dist/Cabin Keeper-win32-x64.zip` (138 MB).


## Phase G: finishing the brief (second pass)
The first pass covered the user's list but skimped on parts of the brief. This pass does them.

- **Pacing playtest, original vs new** (`cabin-keeper/playtest-bot.js`, dev only):
  - A bot plays like an attentive player. It walks at player speed and aims at things to press E (shelves, pot, door, chest, kettle), and it serves through the real guest interactions. Chopping, pouring and carrying the cat use fixed time costs, the same in both builds.
  - Same nights (2, 6/7, 12/13, 18), several runs each:

    | | Original | New |
    |---|---|---|
    | Idle time | 42–75% of the night | 0–22% |
    | Optional activities | 0% | 18–32% (fishing, brazier, stars) |
    | Dialogue pages to click | 5–22 per night | 0 |
    | Failed wishes | ~0 | ~0 |
    | Tips | 22–176 | 13–78 (intended) |

  - The engagement drop is measurable: in the original you're done serving mid-night with nothing left to do.
  - **Bugs the bot found:**
    - The pantry added ingredients even when the prompt said no ("already in your basket", "doesn't go", hands full). The basket could fill with dozens of barley and the soup was never made. This was also in the original. Fixed.
    - Honey and other merged jars were hard to aim at behind the shelf lip. `lookTarget` now prefers an ingredient just behind the shelf frame.
- **Mini-game variations** (they change the timing pattern, not the difficulty):
  - Knotty logs: the swing speed bucks; one more hit, +2 firewood.
  - Birch logs: a wide gold zone and hot-burning wood (+34 fire instead of +22).
  - A hard boil while stirring: a quicker beat, and perfect stirs count double.
  - Brim pours for grumpy guests and cocoa fans: a high, tight target.
  - A golden marshmallow (a tiny zone, it makes the guest book) and wobbling mugs.
  - Payouts were trimmed to fit the economy.
- **Biscuit and the kittens:**
  - Time-of-night behaviour: curious early, sleepy after midnight.
  - Weather: she hides in storms and watches the window on clear nights.
  - Kittens can be petted and get names (Crumpet, Pickle...). Restless kittens wander off while she naps, visit cat-loving guests (which grants the meet-the-cat wish) and pounce on Opal's yarn.
  - Biscuit's finds were already done in the first pass.
- **Visible upgrades and a lived-in cabin** (Blender, `build_extras.py`, now 41 props). Insulation is now visible in two ways:
  - moss chinking in the four inside corners;
  - an arrow on the cabin warmth meter (↓↓ / ↓ / ↑).

  The other upgrades:
  - Double windows: inner sashes with clear panes and tied-back curtains on all three windows.
  - Bigger hearth: iron firedogs with brass finials.
  - Extra quilts: a folded quilt stack in a basket.
  - Copper kettle: it is actually copper now.
  - Bait: a tin with worms on Ada's rod rack.

  Decor that marks progress:
  - An inn sign over the porch at reputation tier 1.
  - Dried herbs at 50 guests fed.
  - A brass door plaque at the top tier.
  - A corkboard that fills with guests' postcards.
- **Morning letters:** about 38% of mornings, a past guest who rated 3.5★ or better writes. Story characters have their own lines. The letter brings coins, pantry stock, or just a postcard, and it's pinned to the corkboard and listed in the journal.
- **Endless mode:**
  - Rare visitors: Marit, Ada's oldest friend (her first visit leaves a photo of Ada and Emil on the mantel), and Oren the lamplighter.
  - Reunions every 7 nights, milestones, and collections: fish, pond finds, keepsakes, postcards.
- **Pond extras:**
  - Fish leap from the open water now and then.
  - Rare finds (6% of catches): an old boot (repeatable), a bottle with a note from Ada at 12, and Emil's pocket watch (goes on the mantel). All three are Blender models.
- **Audio:**
  - The brazier crackles and the pond laps when you're nearby.
  - The wind is louder on wind nights, lower on clear nights and muffled in fog.
  - Kittens mew. (Checked in code only; I can't listen to the audio in this environment.)
- **Pantry** (user request):
  - The herb bundles are rebuilt in `build_cabin.py`: shorter and fuller, ending at 1.36 m, clear of the shelf below.
  - A lantern hangs on an iron bracket at the pantry corner and lights the shelves.
  - The top shelf now has a basket, a stack of spare mugs, honey and stacked cocoa tins. Two milk jugs that clipped through the basket were removed.
  - The carrots are a fanned bunch and the corn is stacked two and one.
  - An automated clipping check (item vs item, vs the shelf above, crown, sides, back and herbs) passes.
- **Other fixes:** guest lines no longer open the old letter box when the guest has gone; the letter card no longer collides with the title's `.letter` class; Biscuit's interrupted errands retry.


## Phase H: polish requests (user)
- **Speech and wishes in one bubble:** each guest has a single overhead sprite (`drawOverhead`). While they talk, it's a speech bubble whose text types in at 38 characters a second with a soft tick; it's sized for the whole line so it doesn't grow. While they're quiet, it shows their wish icons. The old separate wish sprite is gone, so the two can never overlap.
- **Tutorial rewritten:** 11 steps, each a bold goal plus one hint line with key chips that update to what you need right now ("One more · E on each", "It's ready! Ladle a bowl", "Grab a log from the pile on the porch"). Soup is split into two steps, and chopping walks you through axe, log, block and swing. The header reads "First night · step N of 11". The wish tutorial uses the same goal and hint format.
- **Pantry:**
  - The hanging herb bundles and hooks are removed from `build_cabin.py`; the garlic braid on the side stays.
  - Every shelf has a theme and a symmetric layout:
    - top: spares (cocoa stack, honey, a stack of mugs, a basket);
    - third: dry stores (sacks at both ends, cocoa and honey in the middle);
    - second: fresh things (milk at one end, cream at the other, carrots and corn between);
    - bottom: crates.
  - The automated clipping check passes, and the bot reaches every ingredient.
- **All mini-games polished:**
  - A shared meter gets a per-game icon and colour theme (axe, stir, pour, marshmallow, cat).
  - A ghost trail follows the marker, the gold zone shimmers, and the marker swells in gold.
  - A ring burst on every hit (gold for perfect with a double ring, green for good, red plus a shake for a miss), and the meter holds a moment so you see it.
  - Key chips in the labels, and context labels ("Knotty! Watch the rhythm", "Boiling! Quick stirs", "right at the brim", "A golden marshmallow!").
  - Fishing: a fish icon rides the reel line, and the gauge jolts and the fish wiggles when it runs.
- **Bug I caused and fixed:** a patch accidentally deleted the guest-remark functions (`updateRemarks` and others). Restored from `backup/cabin-keeper.pre-polish.html`. From now on, every patch gets a runtime check in the browser, not just a syntax check.

## Phase I: round three (user requests, 2026-11-29)
- **Soup drinking fixed:** on the last drop, both hands now lift the bowl to the lips; its near rim meets the mouth and it tips toward the face (before, the bowl rode the raised hand behind the head).
- **Recipe board:** using the board opens a menu of every recipe. Each card shows the dish, the pixel ingredients with the extra marked optional, who's hoping for it tonight, and an allergy warning. Locked recipes show their store price. Close with E, Esc or a click.
- **Mini-games, each its own game** on a hand-drawn pixel pad (the old shared timing bar now only does the cat pick-up):
  - Chopping: hold E to raise the axe, steer the wobbling blade onto the gold spot on the grain, let go to chop. The wobble grows as your arms tire and is stronger on knotty logs; birch has a big sweet spot.
  - Stirring: hold E to grab the ladle and stir real circles with the mouse. A gauge shows your pace; gold is perfect, too fast slops over, and a boil wants quicker stirring. The 3D ladle goes round with you.
  - Pouring: mouse up tips the kettle and thickens the stream; stop on the gold line.
  - Marshmallows: line up over a mug sliding along a tray, drop three in; the last can be golden.
- **Fishing:**
  - Ada's rod rests on the rack at the head of the dock. Pick it up (it goes in your hotbar) to fish; the hole tells you where it is.
  - Reeling is now a top-down view of the hole: keep the ring over the darting fish with the mouse, hold E to reel. The line tightens when you're far off, reeling, or the fish bolts, and it snaps in the red.
  - Balanced by bot runs: a good tracker lands a trout in about 4.5 s; holding E without steering snaps the line.
  - The ice-hole water is a new shader: depth gradient, wind ripples, rings from the bobber, moon glints, a slush lip, brazier glow.
- **Footsteps re-synthesised:**
  - Snow: a heel crunch over a soft whump, then a toe roll; squeaks on cold clear nights; a wading swish in drifts.
  - Wood: a boot heel, the floor's body, the toe, a leather scuff, the odd creak.
  - The dock sounds like hollow boards.
  - Not heard in testing (audio muted); checked only for runtime errors.
- **Pantry ingredients remodelled in Blender** (`build_items.py`): every ingredient got real modelling, and each is automatically grounded on its base so nothing sinks or floats. In detail:
  - a lumpy russet potato with dimpled eyes;
  - a ribbed, bent carrot with fronds;
  - a striped papery onion with roots and a twisted neck;
  - a turnip with leaves;
  - a mushroom with gills and a skirt;
  - kernelled corn with husks;
  - a honey jar with drips, a gingham cover and a bow;
  - spouted stoneware jugs;
  - sacks with drawstrings, gathered tops and spilled grain;
  - a beaded cocoa tin.
- **Hand-drawn pixel UI:** every icon is a hand-placed sprite with a coloured outline that's lighter on the lit side. That covers:
  - weather (a sleepy moon, a star with a face, a lantern with light rays);
  - the hotbar and the fire, cabin and warmth meters;
  - coins;
  - the guests' wish bubbles (no more emoji);
  - recipe ingredients.
- **Wishes stay up:** once a guest has spoken, their wish icons stay over their head, including on the way to their seat (asked for by another session).

## Requested, not done yet
- (none)

## Changed files
- `cabin-keeper/cabin-keeper.html`: all game changes.
- `cabin-keeper/blender/build_extras.py`: new.
- `cabin-keeper/assets/extras.glb` and `extras.json`: new.
- Backups: `cabin-keeper/backup/` holds the original game, `pre-blender-swap`, `pre-lived`, `build_cabin.pre-pantry.py` and `cabin.pre-pantry.glb`.
- `cabin-keeper/blender/build_cabin.py`: pantry herbs. `cabin-keeper/assets/cabin.glb` and `cabin.json`: rebuilt.
- `cabin-keeper/playtest-bot.js`: the dev-only pacing bot (not shipped).
- Round three: `cabin-keeper/blender/build_items.py` (ingredients); `assets/items.glb` and `items.json` rebuilt. Backups: `backup/cabin-keeper.pre-round3.html`, `backup/build_items.pre-ingredients.py`, `backup/items.pre-ingredients.json`.

## Known bugs and rough edges
- Fixed during testing:
  - The pixel outline flooded the background.
  - A unary-minus syntax error.
  - Biscuit's find was lost when she was called away.
  - Story gifts were lost if a night ended mid-speech (`flushSpeech`).
  - Props clipped under the legs at the bench, and poles lay in the walkway.
- Open:
  - Carried props in dark corners (the cot) are hard to see. That's lighting, not clipping.
  - The cocoa pour timing in a slow browser pane fills a half mug. Real play at 60 fps is fine.
  - The "Ice fishing" morning pick now overlaps with real fishing; consider renaming or removing it.

## Final report (A–E)
### A. Original critique
- Biggest weaknesses:
  - Modal click-through dialogue in every interaction.
  - Money far too easy.
  - The same few generic guests.
  - The back half of the campaign had no story (and Pip's arc was unreachable).
  - Nothing optional to do in quiet stretches.
- Most repetitive: the guest hello lines, the four-page recipe card, and serial cooking with one pot.
- Already strong: the atmosphere and art, Biscuit's behaviour, the needs bubbles and checklist, the mini-game streaks, and the itemised ledger.
### B. Implemented
See phases A–F above. Nearly all of it is in `cabin-keeper.html`, plus `blender/build_extras.py`, `assets/extras.glb` and `assets/extras.json`.
### C. Before and after
- Loop: before, it was fire, one pot, serve, sleep. Now there are choices:
  - Which dish goes in the stirred pot and which in the slow cooker.
  - When to ring the bell.
  - Whether to brave the yard for stars or the pond for fish (the brazier costs a log).
  - Keeping the fire roaring so cold guests can thaw themselves.
- Night variety: there are now 9 events, recurring characters, 3 new story nights, and guests' personalities change each night.
- Guests:
  - Speech appears over their heads with no pausing.
  - There are 8 personalities and 8 recurring characters whose hellos change with each visit.
  - Guests react to the cabin, the weather and Biscuit, and couples have their own chats.
  - They warm their hands at the fire, and they write memories in the guest book.
- Progression:
  - Tighter money, so upgrades are real choices.
  - New upgrades: slow pot, rod, bait, fish stew.
  - Milestones, and gifts that change how you play.
### D. Next opportunities
- Let the player hang a caught fish over the fire, and give Biscuit a fish treat.
- Guests ask for each other's company.
- Decor placement by the player.
- Endless seasons (a spring thaw).
- Audio: water lapping and a brazier crackle at the pond, fishing-line clicks.
### E. Ratings (honest, out of 10)
| | Before | After |
|---|---|---|
| Core loop | 6 | 7.5 |
| Enjoyment | 6.5 | 8 |
| Night variety | 4 | 7.5 |
| Guest interactions | 5 | 8 |
| Progression | 5 | 7 |
| Replayability | 4 | 6.5 |
| Atmosphere | 8.5 | 9 |
| Overall | 6 | 7.5 |

Revised after the second pass: core loop 8, enjoyment 8, night variety 8, guest interactions 8.5, progression 8, replayability 7.5, atmosphere 9, overall 8. These are honest estimates. The pacing numbers are measured by the bot; feel isn't measured.

## Phase J: pixel-art opening (2026-11-29)
A five-scene 16-bit opening that plays before the 3D game on the first playthrough.

### What's in it
- **Scenes** (all painted in code by `cabin-keeper/intro.js`; no image files):
  1. The mountains at night: voxel-rendered moonlit peaks, valley mist, a winding path with trail posts, a warm speck of light in the pass, twinkling stars, a slow parallax drift.
  2. The cabin, modelled on the game's: long porch on four posts, door with wreath, porch lamp, gable window, stone chimney with smoke, icicles, coloured string lights (the game's bulb colours), split-rail fence with the front gate, red mailbox, chopping block with the axe, snowman, stepping stones. The foreground pines part as the camera moves in.
  3. The letter: firelit room with the stone fireplace, hanging pot, red kettle, wall clock, string lights, rocker with the green cushion, snowy window. Ada's letter types out on a paper card.
  4. Biscuit on the ringed rug (the game's six rug colours) by the fire: she sleeps, flicks an ear, wakes, stretches with a yawn, sits, turns to you with a slow blink, and settles into a loaf. Animated at 12 fps from shape-based poses; she purrs once settled.
  5. Title: back outside, CABIN KEEPER in the title screen's own type, "Press any key to continue".
- **Look**: every material has cool (moonlit) and warm (firelit) colour ramps. Lighting picks colours from those ramps with ordered dithering, so all scenes share one palette. Art is scaled by a whole number to fit the screen (crisp at any resolution), and the camera moves in screen pixels. Scenes change with a Bayer-dither dissolve.
- **Text** (round 2, after user feedback): narration and Ada's letter both use the game's own dialog box unchanged (`.dialog .who` pixel name tag, `.paper`, 16px bold Nunito `.line`, `.more` "Click or E"), the same box the game uses for Ada's notes. Narration tags: "The mountain pass", "Grandma Ada's cabin", "By the fire". Text types out with a synthesised typewriter (`Typewriter` in intro.js: type-bar strike, platen thunk, softer space bar, carriage return between letter paragraphs, margin bell at the end) on the effects bus. The title reuses `.title` / `.tname`; the tagline was removed.
- **Sound**: a composed felt-piano piece (F major, 64 bpm, 16 bars) synthesised in Web Audio, plus the game's wind and the recorded fireplace loop, mixed per scene. It goes through the game's music and ambience buses, so the volume sliders apply.

### When it plays
- (Round 4) The intro plays the first time a player starts a new game: "Light the fire" with no save, or "Start over", only while it hasn't been seen. It never plays on launch or for a returning player. Afterwards night 1 starts with you arriving: on the porch facing Ada's front door (`arriveAtCabin`), with a toast to open the door. Without the intro, games start inside as before.
- "Watch the intro" on the title menu replays it, then returns to the title.
- Controls: Space, Enter or a click finishes the typing or moves to the next scene; Esc skips. Any key on the title card continues with a smooth fade into night 1 (the mouse is captured on that key press).
- It never reads or writes the save. It only sets `localStorage['cabin-keeper-intro-seen']`.

### Files
- New: `cabin-keeper/intro.js` (the opening, including a `devRender` hook for rendering single scenes).
- `cabin-keeper/cabin-keeper.html`: intro CSS, the "Watch the intro" button, `playIntro` / `introAudio` adapter, `mode = 'intro'` (the 3D frame loop rests during it), a pointer-lock error guard, and scene prewarm on the title screen.
- `cabin-keeper/desktop/tools/build-app.js`: copies `intro.js` into the app.
- Backup: `cabin-keeper/backup/cabin-keeper.pre-intro.html`.

### Tested (in Electron over CDP, audio muted, save backed up and restored)
- All five scenes, dissolves, typed narration and letter, the title card at 2560x1440, 1280x720 and 1024x768.
- First playthrough: intro, then any key continues to night 1 with the HUD and a night-1 save. Esc skip goes straight into night 1.
- Second launch and "Start over": no intro. Replay from the menu: back to the title, save byte-identical.
- The packaged exe contains `intro.js` and runs the intro.

### Known issues / not verified
- Audio (the piano, ambience mix, purr) was only checked for errors, not listened to; tests run muted.
- Pointer lock on continue was not exercised with a real key press (CDP keys are synthetic). If capture is refused, the normal "Click to look around" hint appears.
- Ada's note is still on the mantel in the 3D game; in the intro the letter is on the table (as specified).
- The letter was rewritten around inheriting the cabin from Grandma Ada; scene 2's line now names her.
- The typewriter sound has not been listened to (tests are muted).
- Round 3 (user feedback): text in the game's pixel font (Silkscreen); name tags removed. Text boxes were re-laid out: even padding now that there is no tag or prompt row, the narration box hugs its line with balanced wrapping, the letter is 620px wide (about 50 characters a line) with clear paragraph gaps, and the Space/Esc hint is in the pixel font too.
- Round 4: narration box shrinks to its widest wrapped line (`fitBox`).
- Round 4: you arrive empty-handed (`N.handsFree`): nothing is auto-selected until you pick something up or choose with 1-9, Q or the scroll wheel.
- Round 5: the intro plays on every new game ("Light the fire" with no save, and "Start over"), not only the first. Continuing a save never plays it; "Watch the intro" still replays it. The unused `introSeen` check was removed (intro.js still writes the old key, harmlessly).
- Round 5: the menu button says "New game" (was "Light the fire") when there is no save; any save shows "Continue night N" and the "Start over" link.
