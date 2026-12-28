# The Cabin Keeper Wish List

Christian's master list, started 2026-12-27 from a playtest of `main` at `292a843c`. This is the list to work from.
Everything here should be high quality, with no mistakes. **When an item is finished and merged, delete it from this list.**

## Do first
- [ ] Finish the performance fix: Godot's render thread takes a third to a half off every frame on Christian's PC, but it is off by default because it stuttered on Kevin's RTX 4080 SUPER on 2026-12-27. Test it there with `godot/override.cfg` (see `docs/PERF.md`), then turn it on for everyone

## New, from playing on 2026-12-28
- [ ] Biscuit doesn't sleep properly in the bed
- [ ] Radio: remove the white box behind the stations, so it is only the icons and names, and move it closer to the top of the screen
- [ ] Skip the taxi ride: when you open the taxi door, the camera looks up at the sky, it goes black, and it cuts to you arriving at the cabin
- [ ] The taxi is really jittery when it drives
- [ ] The log holder shows how many logs you actually have
- [ ] See through the window in the cabin's front door
- [ ] The "Mountain Inn" sign and the "Inn" sign in front of the cabin say "Ada's Cabin"

## Remodel in clay
Found by checking the model files on 2026-12-27, not by looking at each one in the game. Town shop interiors and the mine were not checked.
Left out: people, Biscuit, other animals, trees, snow, ice and glass (Christian, 2026-12-22: clay "excluding npcs").

- [ ] **Cabin, built in:** loft, upgraded windows, fireplace log holders (firedogs), record shelf
- [ ] **Cabin, kitchen:** slow cooker, treat-making counter and its tools, cauldron, ladle, chopping board, knife
- [ ] **Cabin, small things:** visitors' gift shelf, corkboard, hanging herbs, plaque, open/closed sign, supply crates, garland, candle, Biscuit's basket
- [ ] **Yard:** fence and gate, porch rocking chair, boot mat, wind chimes, doghouse, signpost, path stones, boulders, shrubs, fallen branches, barrel sauna, fire pit, wood sled
- [ ] **Driveway:** sign, markers, stones
- [ ] **Pond:** dock, reeds, stump, brazier, drying rack
- [ ] **Things you hold:** axe, shovel, broom, fish bucket, thermos, notebook, town map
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
