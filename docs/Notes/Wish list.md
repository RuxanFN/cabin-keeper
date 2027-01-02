# The Cabin Keeper Wish List

Christian's master list, started 2026-12-27 from a playtest of `main` at `292a843c`. This is the list to work from.
Everything here should be high quality, with no mistakes. **When an item is finished and merged, delete it from this list.**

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
- [ ] **Everybody up, it's the lights:** on a rare night of huge northern lights, ring a bell and the guests come out in quilts. One group photo, which hangs on your wall for good

## Big payoffs (Kevin, 2027-01-02)
Picked by Kevin from a list of ideas. Each needs a short design first.

- [ ] **A tip jar you smash:** tips drop into a big glass jar on the counter and it visibly fills. Once full, take a hammer to it: the glass bursts, coins pour across the counter and you scoop them up. The next jar is bigger
- [ ] **The golden guest:** rarely, a knock sounds different and gold light shows under the door. A famous guest with one odd wish and a huge reward
- [ ] **Coin-by-coin morning:** last night's money lands in stacks, one guest at a time, the sound rising in pitch, the biggest tipper last. Beat your record and the stack topples over
- [ ] **Fireworks:** buy rockets in town, plant them in the snow and light the fuses. Guests run out to watch, and the colours light up the whole valley

## Mornings (Kevin, 2027-01-01)
- [ ] **Breakfast and goodbyes:** wake with the guests still there, make them breakfast, then they sign the guest book, wave from the gate and drive off. Two pull requests, goodbyes first. Design: [[2027-01-01-breakfast-and-goodbyes-design]]

## Ideas for a 2-hour demo
The demo now ends around 15 minutes in, after Hollis comes in and you feed him the soup. These are suggestions, not decisions.
- Make it about five nights: chores and town each morning, guests each evening
- Add one new thing a day, such as fishing, baking, a snowstorm, decorating
- Bring Hollis back with a problem you solve over several visits
- Set one savings goal, such as the loft and its fourth guest bed
- Give each day a reason to visit town
- End on a full cabin under the northern lights, then tease the town inn
