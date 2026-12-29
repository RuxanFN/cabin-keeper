# The Cabin Keeper Wish List

Christian's master list, started 2026-12-27 from a playtest of `main` at `292a843c`. This is the list to work from.
Everything here should be high quality, with no mistakes. **When an item is finished and merged, delete it from this list.**

## Do first
- [ ] Finish the performance fix: Godot's render thread takes a third to a half off every frame on Christian's PC, but it is off by default because it stuttered on Kevin's RTX 4080 SUPER on 2026-12-27. Test it there with `godot/override.cfg` (see `docs/PERF.md`), then turn it on for everyone

## Quality for the demo (Kevin, 2026-12-28)
Not story or tutorial: someone else is on those. Big weather moments wait for a task of their own.
- [ ] Hide the PLACEHOLDER boards on the empty town lots: they can be read from in front of the grocery store (`town_map.py`, Christian's)
- [ ] More of Biscuit: new sleeping spots, little gifts, riding on your shoulder
- [ ] Music that follows the moment: softer when the inn sleeps, fuller when it is busy, tense in a storm
- [ ] Photo mode: frames, filters, poses and a small logo in the corner
- [ ] Last (Kevin): fix the known crashes in `godot/BUGS.md` (while quitting, and once while the road streamed in)

## Inside the cabin
- [ ] Fill the holes underneath the windows
- [ ] Remodel the window frost

## Outside
- [ ] Remodel the birds in clay and make them land on things properly
- [ ] Remove the log holder outside the fence, and the stump there
- [ ] Replace the front yard snowman with something natural that doesn't look alive

## Cars and radio
- [ ] Redo the whole radio UI to be more like GTA: a logo for every station, scrolling through them, and a cute look
- [ ] Overhaul all the car models: your car, other people's cars, the taxi

## Grocery store and doors
- [ ] Make the text on every labeled item a flat 2D label, not 3D letters poking out
- [ ] Make the barrel's contents look like what they're supposed to be
- [ ] Make the store less cramped
- [ ] Make every door in the game open manually, with no automatic doors
- [ ] Stop NPCs standing in the doorway staring at the cashier
- [ ] Clean up the cashier's animation so it's clearer and doesn't clip through the basket, keeping the same design
- [ ] Throw your coins onto the counter when you pay, and have them actually appear there
- [ ] Remove the cashier's money counter and have the cashier say the amount

## Remodel in clay
Found by checking the model files on 2026-12-27, not by looking at each one in the game. Town shop interiors and the mine were not checked.
Left out: people, Biscuit, other animals, trees, snow, ice and glass (Christian, 2026-12-22: clay "excluding npcs").

- [ ] **Asked for by name:** firewood (held and on the ground), chopping block
- [ ] **Lanterns:** driveway lantern posts, hanging lanterns (including the one you carry)
- [ ] **Cabin, built in:** record shelf
- [ ] **Cabin, kitchen:** treat-making tools, cauldron, ladle, chopping board, knife
- [ ] **Cabin, small things:** plaque, open/closed sign, supply crates, garland, table candle, Biscuit's basket
- [ ] **Yard:** fence and gate, porch rocking chair, boot mat, wind chimes, doghouse, signpost, path stones, boulders, shrubs, fallen branches, barrel sauna, fire pit, wood sled
- [ ] **Driveway:** sign, markers, stones, woodshed
- [ ] **Pond:** dock, reeds, stump, brazier, drying rack
- [ ] **Things you hold:** logs, axe, shovel, broom, fish bucket, thermos, notebook, town map
- [ ] **Road:** roadside cabins, benches, mailboxes, woodpiles, signs and other roadside props, the mail sled, sled run, solstice decorations

## Unclear, ask Christian
- "The cat. Hold on, Claude": never finished
- "Put the coins on the counter like Aura": who or what is "Aura"?

## New places and things to do (Kevin, 2026-12-28)
The map feels empty: several side roads end at benches, and some places give nothing to take home. Rule for all of these: you bring something back, and the inn visibly changes or guests react. They are also side incomes, so the player can earn from more than the inn (Kevin); the inn stays the main living. Each needs a short design in `docs/superpowers/specs/` first.

- [ ] **Old ski hill, what is left** (the lift, the lookout and skiing down are built): skiers come to the hill and as new guests, a lift keeper sells tickets, and lamps for skiing at night. Design: [[2026-12-28-ski-hill-design]]
- [ ] **Restore the ski resort** (Kevin, 2026-12-28; after the ski hill's models): its broken sign hangs by one chain until you put it back up, and the lodge inside is in disorder for you to set right. Make restoring it fun. Design: [[2026-12-28-ski-hill-design]], "Restoring the resort"
- [ ] **Mountain beacons** (summit, ridge view, Pine Hollow, lookout, village): bring firewood and relight five old beacons. Each stays lit and brings a new guest; all five give a big night scene
- [ ] **Hot springs:** clear the snow, open the pools, soak under the stars. Bath salts for guests, who start asking for the springs
- [ ] **Husky kennel** (`east_snowfield`): drive a dog sled, deliver parcels for coins, open new trails, and bond with a dog that visits the inn. Needs a road or trail out to it
- [ ] **Ice cave** (High Pass): ring ice chimes to open chambers; glowing ice for lamps at the inn, and a rare find that changes daily
- [ ] **Treasure maps** in fish, geodes and guests' letters: a sketch of a real spot, where you dig up a chest
- [ ] **Sled run prizes:** coins for stars, new sleds for beating times
- [ ] **Guest requests:** a guest wishes to see a place; take a photo there for a tip and a keepsake

## Ideas for a 2-hour demo
The demo now ends around 15 minutes in, after Hollis comes in and you feed him the soup. These are suggestions, not decisions.
- Make it about five nights: chores and town each morning, guests each evening
- Add one new thing a day, such as fishing, baking, a snowstorm, decorating
- Bring Hollis back with a problem you solve over several visits
- Set one savings goal, such as the loft and its fourth guest bed
- Give each day a reason to visit town
- End on a full cabin under the northern lights, then tease the town inn
