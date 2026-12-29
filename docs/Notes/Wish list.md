# The Cabin Keeper Wish List

Christian's master list, started 2026-12-27 from a playtest of `main` at `292a843c`. This is the list to work from.
Everything here should be high quality, with no mistakes. **When an item is finished and merged, delete it from this list.**

## Do first
- [ ] Finish the performance fix: Godot's render thread takes a third to a half off every frame on Christian's PC, but it is off by default because it stuttered on Kevin's RTX 4080 SUPER on 2026-12-27. Test it there with `godot/override.cfg` (see `docs/PERF.md`), then turn it on for everyone

## Nights 5 to 10 (the demo ends with night 10)
- [ ] Night 7, picked by Christian ("I love night 7"): Biscuit is missing. Follow the tiny paw prints past the pond to an old shed, where Biscuit is keeping a lost kitten warm; carry both home inside your coat. Teaches following tracks and carrying animals
- [ ] Night 5, teaches tools and the outdoors (Claude's suggestion, 2026-12-28): Opal's car is in the snowbank; split firewood, shovel and drive to get it out
- [ ] Night 6, teaches making the inn yours (suggestion): spend your tips, buy an upgrade, decorate, learn a second recipe; the Yeti knocks and wants it for dinner
- [ ] Nights 8, 9 and 10, no new lessons (suggestion): full house as the big test; Ada's locked box and the map; the night of lights as the finale

## New, from playing on 2026-12-28
- [ ] NEXT: hands wrap round everything they hold, the way they do with the firewood (Christian: "that looks great"): axe, fishing rod, pickaxe, ice pick, shovel, lantern, log, broom and the rest. A mitten fitted to each handle: tight, normal finger length, nothing poking through, the wrist straight (firewood: `mitt_log` in `keeper_arms.py`, `in_hand` in `log_toss.gd`)
- [ ] Town: make it run like butter (smooth, no stutter). Standing on Main Street is about 80 fps on Christian's PC (2026-12-28, `docs/PERF.md`); still to measure: walking and driving through it
- [ ] Residents asleep: arms resting, hands on their laps (some cross their arms), not out like a gorilla's
- [ ] Night 4: the candle on the window sill is hard to see
- [ ] Night 4: the power comes back on once Wren is fed and asleep
- [ ] No going to bed until everyone is fed and the night's main tasks are done (not the journal's)
- [ ] Night 4: Wren deeper in the forest; the power goes out when you give the guest the cookie; no blur in Biscuit's scene, so the light shows
- [ ] Night 3: the homesick guest hands you the tray of dough, and you put it on the counter yourself
- [ ] Pantry shows exactly how much you have of each thing, like the log holder
- [ ] Firewood in hand: one solid piece, thrown into the fire
- [ ] Task list: bigger, and Biscuit's stamp looks like a paw print

## Remodel in clay
Found by checking the model files on 2026-12-27, not by looking at each one in the game. Town shop interiors and the mine were not checked.
Left out: people, Biscuit, other animals, trees, snow, ice and glass (Christian, 2026-12-22: clay "excluding npcs").

- [ ] **Cabin, built in:** record shelf
- [ ] **Cabin, kitchen:** treat-making tools, cauldron, ladle
- [ ] **Cabin, small things:** plaque, open/closed sign, supply crates, garland, table candle, Biscuit's basket
- [ ] **Yard:** fence and gate, porch rocking chair, boot mat, wind chimes, doghouse, signpost, path stones, boulders, shrubs, fallen branches, barrel sauna, fire pit, wood sled
- [ ] **Things you hold:** axe, shovel (both Kevin's own painted models), notebook, town map
- [ ] **Road:** roadside cabins, benches, mailboxes, woodpiles, signs and other roadside props, the mail sled, sled run, solstice decorations

## Unclear, ask Christian
- "The cat. Hold on, Claude": never finished
- "Put the coins on the counter like Aura": who or what is "Aura"?

## Ideas for a 2-hour demo
The demo now ends around 15 minutes in, after Hollis comes in and you feed him the soup. These are suggestions, not decisions.
- Make it about five nights: chores and town each morning, guests each evening
- Add one new thing a day, such as fishing, baking, a snowstorm, decorating
- Bring Hollis back with a problem you solve over several visits
- Set one savings goal, such as the loft and its fourth guest bed
- Give each day a reason to visit town
- End on a full cabin under the northern lights, then tease the town inn
