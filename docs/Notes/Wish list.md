# The Cabin Keeper Wish List

Christian's master list, started 2026-12-27 from a playtest of `main` at `292a843c`. This is the list to work from.
Everything here should be high quality, with no mistakes. **When an item is finished and merged, delete it from this list.**

## Playtest of January 1 (Christian, 2027-01-01)
Christian played `play/jan1` (the merged test build). Split over twelve chats in four tracks; each chat owns one heading below and deletes its own items in its pull request. Rules: `D:\CabinKeeper\chat-rules-2027-01-02.md`. Ideas that are not to be built yet: [[Day and night ideas]].

### A2 cutting and soup
- [ ] FIRST, still wrong in the merged build (Christian, 2027-01-01, "really ugly"): the paper bag is picked up underhand and then flips. The hand comes to it overhand, takes it, and stays just like that
- [ ] FIRST, same build: firewood turns in midair, teleports into the hand, and the hand then jerks into its normal place. The hand closes on it, lifts it, and that is the hold: no turning, no teleport, no jerk
- [ ] The same for everything you pick up: once it is in the hand, neither it nor the hand turns or moves into a second pose. Judged by watching the real pickup in the game frame by frame, not by a check alone
- [ ] The knife rests through the counter
- [ ] Entering cutting: zoom in first, then pick up the knife (today a cut-off arm is seen grabbing it)
- [ ] The knife comes down faster
- [ ] Dotted cut lines are hard to see and clip: make them clear
- [ ] Pushing the cut pieces to the top: the arm jerks and teleports. Smooth
- [ ] Picking up the board after cutting: the hand does not grab it, it goes through the counter, and the food falls off
- [ ] Holding the board: turn the hand (not the arm) a little clockwise; the wrist leans left today
- [ ] Entering stirring: the arms are seen cut off for a moment
- [ ] A soup progress bar along the bottom while you stir
- [ ] Stirring has a clear end: it stops when it is done (today you can stir forever)
- [ ] Seasoning is a 3D minigame, comes every time once you own the spice rack, and never before that
- [ ] The perfect sounds are back (Christian, 2027-01-02: every pixel minigame turned 3D gets its own perfect sound back). Cutting: `cut_perfect` on a perfect cut, with the chime the pixel board had (`perfect_hit`, every third in a row `perfect_run`). It was taken out on 2026-12-28 for Kevin ("the knife is enough"); Christian wants it back. Stirring and seasoning keep theirs
- [ ] The broth is just there in the pot: make getting it in something you do, in 3D
- [ ] Instructions in minigames (the mouse circle on the stir, and every other): only the first time. They come back for the next go after about three mistakes. One shared helper, used by every minigame

### A3 baking and cocoa
- [ ] Pouring looks better, for everything that is poured: milk, cream, honey, cocoa, syrup, broth and the like (Christian, 2027-01-01). Each flows as it really does: milk thin and quick, cream a little thicker, honey a slow thick rope that folds and coils where it lands and draws out to a thread as it stops
- [ ] Taking the cookie tray jerks the arms into place
- [ ] The tray goes through the mitten
- [ ] There is already a tray on the counter: you take that very one, put it on the worktop, and the minigame starts there
- [ ] Rolling and cutting cookies in 3D, like everything else in baking
- [ ] Cocoa: the mug floats, flips round and jerks. Clean it up
- [ ] The marshmallow minigame comes every time, even when the mug is not full, and the arm no longer hides the marshmallows you drop
- [ ] A sound for a perfect fill
- [ ] Perfect sounds stay (Christian, 2027-01-02: every pixel minigame turned 3D gets its own perfect sound back): cocoa pour, rolling and cutting cookies, icing, and any other kitchen minigame made 3D. Each keeps its own sound plus the `perfect_hit` / `perfect_run` chime that `CozyPad.burst` gave it
- [ ] Holding cookies must not fill your hands: you can cook, serve and carry on with them
- [ ] Anything that can burn: a burning sound and a little smoke, never overwhelming

### B2 shopping and driving
- [ ] The taxi cutscene: no fades to black between the views, a sharp cut straight to the next one (Christian, 2027-01-01: the fades give a headache)
- [ ] The car is sometimes stuck when you get in to go shopping, and only "unstuck" frees it
- [ ] A route is set on the minimap by itself when you have to go to the grocery, and again for the way home. From now on: any quest that sends you somewhere a route can lead sets it
- [ ] A new recipe from the upgrades has to be stocked: you go and buy its ingredients
- [ ] Never show ingredients on the shelf that you do not have. Never
- [ ] Things taken from the pantry by mistake can be put back
- [ ] "Your hands are full" with only about four things on you: fix
- [ ] The cashier is a little faster
- [ ] The coins you pay with do not teleport into his hand: he sweeps them up
- [ ] The snow modelled along the sides of the roads does not match the real roadside snow's colour

### B3 windows, doors and light
- [ ] `--check --only player` fails on the merged build: a right arm is about 1 cm longer than a real one, twice, around the car parking. Probably getting into or out of the car (`car_climb.gd`), not proven
- [ ] Wiping a window: the camera stays still, only the arm moves
- [ ] Leaving the window: the arm goes down out of view before the camera moves back (a floating arm today)
- [ ] Wiping sometimes misses: it clears everything under the cloth, its whole size
- [ ] Windows are wiped through people and Biscuit: who or what stands in front comes first
- [ ] Doors left open close by themselves after a while, the cabin's too
- [ ] You can put the lantern down
- [ ] It is obvious when you have mail (a line in the ledger, or the like)
- [ ] Turning the sign to Open: the time lapse really runs into night (today night only falls once you are back)

### C2 firewood and trees
- [ ] Logs carry over from night to night exactly as they were. None added, none taken away
- [ ] A stack of firewood is 20 at most
- [ ] The log holder always shows the true number (4 showed, one was taken, 1 was left)
- [ ] The holder inside the cabin starts empty and can be filled: the same model as in your hand, and a birch log shows as birch
- [ ] Throwing logs on the fire is a bit faster, not too fast
- [ ] Splitting logs with the axe is a 3D minigame
- [ ] The axe keeps its perfect sound in 3D (Christian, 2027-01-02: every pixel minigame turned 3D gets its own perfect sound back): `axe_perfect`, plus the `perfect_hit` / `perfect_run` chime the pixel pad gave it
- [ ] Felled trees always land inside the fence line
- [ ] Prompts show the left click, not E, for adding a log, taking the shovel, the axe and the like

### C3 the pond
- [ ] The oat sheaf on a pole by the cabin goes, every trace of it (Christian, 2027-01-01: "hay on a stick", "any remnant of that in the game, remove it"): `winter.gd` stage 6 and its line, `Sol_sheaf` in `build_solstice.py` and the model, notes and checks
- [ ] The two ice lanterns outside the fence by the mailbox go (`winter.gd` stage 3, and its line "lit by the gate")
- [ ] The mailbox faces the road, not the way in
- [ ] The mailbox does not say MAIL (`build_clay_props.py`, the same model stands along the road)
- [ ] Animal tracks look real (Christian, 2027-01-01: "just like one paw" and "just a straight line", it takes you out of the game): a whole set of paws, left and right, front and back, in the gait of that animal, with turns and small differences. Everywhere there are tracks: Biscuit, the lost cat trail of night 7, wild animals, visitors
- [ ] The ice under the pick really cracks, in high quality, not a white line
- [ ] The fishing rod can be put back
- [ ] 3D fishing is too hard and unclear (Christian has not caught one yet): clear directions, more forgiving

### D2 nights 4 and 5
- [ ] Guests have their own animation for drinking cocoa and their own for eating a cookie (Christian, 2027-01-01: cocoa in two hands looks like drinking soup, "looks trash"). Nothing reused from the soup or from each other
- [ ] Cookies are really bitten (Christian, 2027-01-01: "actually takes bites out of it instead of it shrinking", "make it like GTA 6"): a piece is missing after each bite, with tooth marks and crumbs, and the cookie never gets smaller as a whole
- [ ] Lighting candles in the power cut with something in your hands gives you three arms: put it down first, take it up again after
- [ ] Candles to light are highlighted, no marker over them
- [ ] Wren (night 4) holds the light properly only in the cutscene: also standing and walking
- [ ] Wren is further away, down the snowy road in the same direction
- [ ] A dial phone in the cabin. Night 5: the detective rings. The people of Maplewood Falls say Ada's granddaughter or grandson (whoever you play) keeps the cabin now; he looks into why Ada went missing and wants to see you at the police station the next day. That visit is the next day's activity

### D3 Biscuit's nights
- [ ] The cabin's new rank announces Ranger Ike with somebody else's face: that look has no model (`quests_data.gd` "ike"; "no model for look1549140355" in the log of Christian's game, 2027-01-01). Give Ike a body, and check that everyone a rank announces has one
- [ ] Night 7: a cutscene of Biscuit running away, as good as the others, and only once everyone is fed
- [ ] Picking up Biscuit and the kitten: both hands, one in each, with a real hold; the lantern arm does not stay out. Putting them down just as good, no teleporting
- [ ] Biscuit has the bell in the mouth after being put down
- [ ] Morning of night 8: you mend the broken fence, a satisfying 3D minigame (hammer in nails)
- [ ] The secret bookcase cannot be opened before night 10. Night 10: a cutscene of Biscuit meowing at it, then it opens. (The demo will end there, in a cut version of its own: **do not build the demo version or its ending yet**)

### E1 metal
- [ ] All metal in the game shines like metal, none of it flat like plastic (Christian, 2027-01-01). Everything: pots, kettle, knife, axe, shovel, lanterns, stove, hinges, keys, coins, till, signs, railings, lamp posts, the train, tools and town. **Not the car** (Christian): it and the other cars, which share its shine (`car_shine.gd`), stay exactly as they look now. Each its own: polished brass and copper, brushed steel, dark iron with a soft sheen, rust where it is old. To know first: the world has no environment reflections (`car_shine.gd`: only cars get a picture to mirror), and much of the clay carries one metal value for a whole model (`clay_look.gd`, `clay.gdshader`), capped at .3 in `build_cabin_clay.py`. Solve it once in the shared look, not model by model, and measure the frame time. After the twelve chats, for it touches files of all tracks

### E3 cookies in clay
- [ ] Everything to do with cookies and cookie dough is remodelled in clay, sculpted new by Opus 5.6 (Christian, 2027-01-02: "updated 5.6 clay models"). Still the old models from `build_items.py`: the four baked cookies (`Item_cookie_choc`, `_sugar`, `_snick`, `_ginger`), their raw dough (`Item_dough_*`), the baking tray (`Item_bakingtray`) and the cookie plate (`Item_cookieplate`). Already clay but older, so made again to match: the baking set on the counter (`Treat_cookieset`) and the dough bowl (`Treat_doughbowl`). Also whatever the 3D rolling and cutting (A3) needs: the dough sheet, the rolling pin, the cutters and the shapes they cut. Keep the node names and sizes, so hands, tray and guests still fit, and keep burnt cookies dark (`_burn` in `cocoa.gd` goes by names that begin with "Cookie"). After A3 and D2, which change the same cookies (rolling in 3D, real bites) Then `python tools/bake_clay_icons.py <blender.exe>` from `godot/`, so their pictures follow.

## Do first
- [ ] Performance: merge the town's meshes so the processor has less to draw. On Kevin's RTX 4080 SUPER the way into town still has frames of 20 to 34 ms, and town runs at about 100 fps at 1440p. Godot's render thread would help, but it can freeze the game: leave it off (`docs/PERF.md`, "No stutter on the way into town")

## Nights 5 to 10 (the demo ends with night 10)
- [ ] Night 5, teaches tools and the outdoors (Claude's suggestion, 2026-12-28): Opal's car is in the snowbank; split firewood, shovel and drive to get it out
- [ ] Night 6, teaches making the inn yours (suggestion): spend your tips, buy an upgrade, decorate, learn a second recipe; the Yeti knocks and wants it for dinner
- [ ] Nights 8, 9 and 10, no new lessons (suggestion): full house as the big test; Ada's locked box and the map; the night of lights as the finale

## Quality for the demo (Kevin, 2026-12-28)
Not story or tutorial: someone else is on those. Big weather moments wait for a task of their own.

## Better graphics (Kevin, 2026-12-31)
Only once 120 fps holds everywhere: measure each one on the real drive from the title into town. Best value first; 5 and 6 cost frame time.

- [ ] **1. Warmer light against colder snow:** amber windows and lamps against blue snow, tuned for each time of day
- [ ] **2. Better mountains:** more believable rock, snow lines and layers of haze (a known weak spot, in almost every view)
- [ ] **3. Snow that looks lived in:** soft drifts against walls, fences and steps, and some sparkle up close
- [ ] **4. Baked shadows where things meet:** soft darkening under roofs, porches and furniture, stored in the textures
- [ ] **5. Softer bounced light in town:** baked in advance, so firelight and lamps spill onto the walls
- [ ] **6. Mist and light beams:** a glow around the street lamps on foggy nights

## Remodel in clay
Found by checking the model files on 2026-12-27, not by looking at each one in the game. Town shop interiors and the mine were not checked.
Left out: people, Biscuit, other animals, trees, snow, ice and glass (Christian, 2026-12-22: clay "excluding npcs").

- [ ] **Road:** roadside cabins, benches, mailboxes, woodpiles, signs and other roadside props, the mail sled, sled run, solstice decorations

## Unclear, ask Christian
- "The cat. Hold on, Claude": never finished
- "Put the coins on the counter like Aura": who or what is "Aura"?

## New places and things to do (Kevin, 2026-12-28)
The map feels empty: several side roads end at benches, and some places give nothing to take home. Rule for all of these: you bring something back, and the inn visibly changes or guests react. They are also side incomes, so the player can earn from more than the inn (Kevin); the inn stays the main living. Each needs a short design in `docs/superpowers/specs/` first.

- [ ] **Restore the ski resort** (Kevin, 2026-12-28; after the ski hill's models): its broken sign hangs by one chain until you put it back up, and the lodge inside is in disorder for you to set right. Make restoring it fun. The snow groomer should drive at night too; it is too wide for the jumps and gates on the run, so it needs a way of its own. Design: [[2026-12-28-ski-hill-design]], "Restoring the resort"
- [ ] **Mountain beacons** (summit, ridge view, Pine Hollow, lookout, village): bring firewood and relight five old beacons. Each stays lit and brings a new guest; all five give a big night scene
- [ ] **Hot springs:** clear the snow, open the pools, soak under the stars. Bath salts for guests, who start asking for the springs
- [ ] **Husky kennel** (`east_snowfield`): drive a dog sled, deliver parcels for coins, open new trails, and bond with a dog that visits the inn. Needs a road or trail out to it
- [ ] **Ice cave** (High Pass): ring ice chimes to open chambers; glowing ice for lamps at the inn, and a rare find that changes daily
- [ ] **Treasure maps** in fish, geodes and guests' letters: a sketch of a real spot, where you dig up a chest
- [ ] **Sled run prizes:** coins for stars, new sleds for beating times
- [ ] **Guest requests:** a guest wishes to see a place; take a photo there for a tip and a keepsake

## Rewards you can see (Kevin, 2026-12-31)
Picked by Kevin from a list of ideas. The secret cellar is built: [[2026-12-31-secret-cellar-design]]. So is its tunnel: [[2026-12-31-cellar-tunnel-design]]. Each needs a short design first.

- [ ] **Guests ride the pump cart:** some evenings a guest asks what is rattling under the floor. Take them along: they shout in the dip and tip big at the frozen falls. The tunnel itself is built: [[2026-12-31-cellar-tunnel-design]]
- [ ] **A real plow for the truck:** bolt on a blade and clear the church lot, the diner or a buried cabin in the morning for coins. Snow curls off, clean road is left behind you, and bigger blades throw it further
- [ ] **The valley changes because of you:** at 10, 25, 50, 100 and 200 guests something stays for good: the inn carved into the pass signpost, a lit road sign, a painting of the cabin in the diner, a dish named after you
- [ ] **Your own house special:** mix any ingredients, find secret combinations and name the dish. Guests who love it ask for it by name, and the diner puts it on its menu
- [ ] **The night the train gets stuck:** snow blocks the line and its lights stand still in the dark. Lead twelve passengers back by lantern; they sleep on rugs, on the stairs and by the fire. The fullest night in the game and the biggest payday
- [ ] **Voices on the radio:** fix an old radio in the loft and turn the dial through the static. Some nights someone is lost out there: work out where from what they can see, drive out and bring them home as guests
- [ ] **Guests who aren't who they say:** a "salesman" with perfect boots and no samples. Notice the clues in their bag, hands and stories, and guess. Guess right for their real story and something rare
- [ ] **Zipline home:** mend the old cable from the lookout tower and fly over the treetops down to your own yard
- [ ] **Everybody up, it's the lights:** on a rare night of huge northern lights, ring a bell and the guests come out in quilts. One group photo, which hangs on your wall for good

## Ideas for a 2-hour demo
The demo now ends around 15 minutes in, after Hollis comes in and you feed him the soup. These are suggestions, not decisions.
- Make it about five nights: chores and town each morning, guests each evening
- Add one new thing a day, such as fishing, baking, a snowstorm, decorating
- Bring Hollis back with a problem you solve over several visits
- Set one savings goal, such as the loft and its fourth guest bed
- Give each day a reason to visit town
- End on a full cabin under the northern lights, then tease the town inn
