# Sound effects ideas

Ideas for more sound in 2.0, listed 2026-12-25. Part of [[Home]].

**Done 2026-12-25:** all the minigame sounds below are redone (icing keeps its old loop), plus doors, a welcome bell on shops and food places, the sled run, spoons and eating, falling in the lake and the cold plunge, porch wind chimes, more fishing, and the cinema's popcorn machine. How it works: `godot/README.md`, Audio.

**Also done 2026-12-25 (second round):** the bonfire, soup pot, sauna, drips, power cut, birds and pigeons, kittens and Biscuit, the bear, reindeer and Yeti at the porch, three ways of knocking, yawns, laughs, sneezes, shivers and snores, the car heater, trinkets, cooling engine and new crash sounds, road animals, the fryer and grill at Burger Moose, the diner's grill, the bakery, street murmur, shop signs, traffic lights, menus and the photo shutter. The ideas below may list some of these still.

**Dialogue:** everybody has their own babble voice, like Animal Crossing (`godot/tools/pad_sounds/cast.py`).

**Rule (Kevin, 2026-12-25, again 2026-12-28):** new sounds come from Codex's Sound generator (Astra). Never, ever a sound made by code.

Marks: **S** = that system's script plays no sound today (searched in the code, not checked by ear). **R** = a sound plays, but it is a shared or generic one. No mark = an extra idea; check what plays today before building it.

## Mixing preference and latest additions

Kevin wants a comfortable mix for long sessions. Keep repeated sounds gentle, leave room for voices, and audition transitions and rapid repeats at normal gameplay levels. Check a capture of the game mix for peaks and clipping. Generate new recordings with Sound.

The Godot build now has 66 new one-shots and two engine loops. Menu sounds have their own trim under Audio and also follow Effects. The morning ledger pays once when counting starts, with an extra coin for a bonus or a tip of at least 25. The friendship bell marks the end of a quest line. Shy and sleepy guests have quieter reactions. A guest cools the second hot spoonful so the first reaction can be heard. Carried drinks respond to liquid motion, with one shared cooldown across the tray.

The introductory taxi blends cab_idle and cab_road by speed. The other traffic keeps its own motors. The keeper's wagon has quieter door and ignition peaks plus new seat, frozen seal, shift and dashboard sounds.

## Still made by code: replace first (checked 2026-12-28)
- Inn and hands: `knock`, `creak`, `creak_small`, `beam`, `thud`, `wood`, `thock`, `pickup`, `pinch`, `jump`
- Paper: `page_up`, `page_down`, `flip`, `scribble`
- Biscuit: `purr`, `mrrp`, `meow`, `meow_long`
- Night: `owl_near`, `owl_far`, `owl_hoot`, `wolf`, `gust_in`, `gust_out`, `whistle`
- Food: `serve`, `ladle`, `sip`, `bubble`, `plop`
- Tools and the car: `chop`, `split`, `nail`, `wrench`, `static`
- Outdoors: `whoosh`, `lap`, and `faint` when the keeper passes out

## Already recorded, not used
- Wind chimes (`windchime0-4`): on the porch in gusts. Only the lookout bench plays them now.
- `nail`, `chime`, `shovel_bite`, `shovel_toss`, `fell_groan`, `fell_pull`, `fell_snow`: no script names them. Listen first; some were probably replaced by better takes.

## Inn: hearth and room
- Log set on the fire: bark scrape, ember burst, flare-up (R: `thud`)
- Fire settling: a log slumping, a loud pop, embers ticking when it is low
- Match strike and catch
- Clock tick, only close to the clock (the hourly strike stays off, Christian 2026-12-05)
- Window rattle and a draft whistle in a storm
- Snow sliding off the roof, heard from inside
- Curtains drawn: rings on the rod, cloth swish (R: a page turn)
- Chair pulled out, sat on, pushed back (S)
- Bed: quilt rustle, mattress creak, a sleepy sigh (S)
- Door: latch, bolt, a wind rush when open, thump when shut (R: one `creak`)
- Open/Closed sign flipping: wood clack and string
- Coat pegs: cloth, zip, mitten pat (S)
- Boots stamping snow off on the mat
- Gramophone: needle drop, run-out crackle, crank

## Inn: cooking
- Kettle: filled, set on the hob, simmer building up to the whistle
- Soup pot: a quiet simmer that thickens as it cooks, lid clank (S for the pot itself)
- Oven door, tray slide, timer ding, bread crust crackling as it cools
- Bowl on wood, spoon in bowl, stack of dishes, cork pop, jar lid
- Pantry: crate pried open, paper rustle, tins knocking

## Minigames
**Decision (Kevin, 2026-12-25): redo all the minigame sounds from scratch**, not only fill the gaps. Same day: Kevin had Codex's Sound generator make them (none made by code) and Codex balance them.

**Status 2026-12-25:** 100 sounds made, waiting for Kevin to listen (`godot/assets/sfx/pads/`, `godot/tools/pad_sounds/`). The game does not play them yet. Still missing: the taut fishing line and the icing bag, which did not come out right. Codex also suggests, not done: `shovel_rec` 5-7 dB quieter; `page_up`, `page_down` and `scribble` 12-15 dB louder.

Each line further down starts with what plays today (from the code); all of that gets replaced, and the ideas after it are what the new set should cover.

### To redo
- [x] Axe pad: `axe`, `thock`, `split`, `thud` (log on the block)
- [x] Felling: `fell_hit`, `fell_hit_deep`, `fell_creak`, `fell_crack`, `fell_fall`, `fell_crash`, `fell_limbs`
- [x] Chopping: `thock`, `pickup`, `pinch`
- [x] Pouring into the pot: `pour` loop
- [x] Stirring: `bubble`
- [x] Seasoning: `tick`, `pinch`
- [x] Skillet: `sizzle` loop, `plop`, `thud`, `whoosh`, `serve`
- [x] Bread: `thud`, `flip`, `whoosh`, `roll` loop
- [x] Pie: `tick`, `thud`
- [x] Toasting: `sizzle` loop, `pickup`, `whoosh`, `strike`, `ding`
- [x] Cookies: `roll` and `ice` loops, `pickup`, `plop`, `tick`
- [x] Cocoa: `ladle`, `pour` loop, `plop`, `tick`
- [x] Coffee: `grind` and `pour` loops
- [x] Fishing: `wood`, `whoosh`, `plop`, `thud`, `reel` loop, `splash`
- [x] Choosing what to cook: `tick`, `pickup`
- [x] Shared by all: the combo notes (`combo0-14`, `combop0-14`) and `jackpot`

Watch out for:
- Many of these names also play outside the minigames (`pickup`, `tick`, `thud`, `plop`, `wood`). Give the minigames their own new names, so the rest of the game does not change by accident.
- `axe` is Christian's own recording: ask Christian before replacing it.
- `fell_fall` must keep at least 2.4 s before its landing (see `godot/README.md`).

### What the new set should cover

- **Axe pad** (one `axe` recording on every blow, `thock`, `split`):
  - 4 to 6 axe takes, picked by grade: a dull glancing knock on a miss, a deep clean bite on a perfect
  - Swing whoosh before the blow, a breath of effort
  - Axe stuck and wrenched free on a miss, and the log cracking a little more each time it does not give
  - Its own split for each wood: birch papery and bright, a knotty log a loud crack
  - Halves tumbling off the block, chips pattering on the snow
  - Log set on the block: wood on wood (now `thud`)
- **Felling a pine** (the fullest set: hits, creaks, crack, fall, crash, limbs): needles and snow raining down after a hit, a hush then birds leaving after the crash
- **Chopping** (one `thock` for every cut, whatever the food):
  - Carrot snap, onion crisp and wet, potato dense, mushroom soft, herbs in quick light cuts
  - Knife tap on the board, pieces rolling, a clean "shing" on a perfect cut
  - Board scraped into the pot, then a plop per piece, heavy or light
- **Pouring into the pot** (`pour` loop): the pitch rising as it fills, last drips
- **Stirring** (`bubble` when you take the spoon and when it ends, nothing while you stir):
  - A swirl loop that follows your speed, spoon knocking the iron, soup getting thicker
  - Slop over the rim when too fast, a slow glug when too slow
- **Seasoning** (`tick`, `pinch`): salt grains, pepper grinder, crumbled herbs, each its own; a small fizz as it hits the broth
- **Skillet** (`sizzle` loop, `plop`, `thud`, `whoosh`, `serve`):
  - Butter squeak then foam, batter hiss as it lands, a harder crackle for fish
  - Flip: pan scrape, air, slap on landing; a sad flop on a miss
  - Sizzle turning sharp just before it burns
- **Bread** (`thud`, `flip`, `whoosh`, `roll`): soft dough slap for push, stretchy fold, flour dusting, blade scoring the crust, crust crackling as it cools
- **Pie** (`tick`, `thud`): soft pastry strip laid down, fork crimping the edge, berries squishing, filling bubbling through
- **Toasting** (`sizzle` loop, `strike` as it catches): food pushed onto the fork, sausage fat hissing, cheese bubbling, marshmallow puffing, a flare and a blow-out puff
- **Cookies** (`roll`, `ice`, `pickup`, `tick`): cutter pressing through, dough peeling off, cookie set on the tray, sprinkles pattering, icing bag squeeze
- **Cocoa** (`ladle`, `pour`, `plop`, `tick`): kettle lid rattle, cocoa stirred in, marshmallow bobbing softly
- **Coffee** (`grind` and `pour` loops): beans rattling in, single beans cracking, drawer sliding out, bloom hiss, drips into the mug
- **Fishing** (`whoosh`, `plop`, `reel`, `splash`): line singing as it nears breaking, nibble taps, fish thrashing under the ice, line snap, fish flapping on the snow
- **Every pad:** a soft open and close, a breath of quiet before the grade, a gentle "aw" for a miss, never a buzzer

## Guests
- Own knock for each guest: shy, loud, a rhythm (R: one `knock`)
- Eating: spoon clinks, slurp, blowing on hot soup, happy "mmm"
- Small voices: yawn, laugh, hum, sneeze, cough, shiver, sigh of relief by the fire
- Snoring upstairs, different for each guest
- Coat shaken off, bag set down, boots off
- Quilt tucked round someone: soft cloth and a content murmur
- Quiet murmur when several guests are in the room
- Friendship gained, favour done: a small warm chime

## Biscuit, kittens and visitors
- Biscuit: chirp at birds, trill hello, hiss at a storm, yawn, sneeze
- Kneading, scratching, licking, lapping water, crunching food
- Paws on wood, jump up and landing thump, bell on the collar
- Knitted mouse: soft toss, squeak, scamper, skid (S)
- Kittens: tiny mews, tiny purr, tumbling (S)
- Porch visitors: fox yip, raccoon chitter, deer snort, sniffing and nibbling (S)

## Yard and outdoors
- Bonfire: catch, roar, pops, hiss when snow lands in it (S)
- Sauna: stove door, water on stones, steam hiss, wood creak (S)
- Cold plunge: splash, gasp, teeth chattering, drips (S)
- Chickadees: "dee-dee-dee", wing flutter, seed pecks (S)
- Icicle drips, plink on ice or in a puddle; icicle snapping (S)
- Snow slumping off boughs: soft whump (S)
- Porta-potty: door spring, latch, scrub brush, knock from inside (S)
- Telescope: brass slide, focus click, a soft note for each star joined (S)
- Snow falling: the near-silent hush of a heavy night
- Trees creaking in hard cold, a branch cracking far off
- Pond and lake: ice booming, water lapping, fish jumping
- Fishing: cast plop, line tension, fish flapping on the dock
- Mailbox: squeaky door, flag flip, letter slide
- Woodpile: each log knocks differently as the stack grows
- Fence, shed door, lantern handle squeak, lantern lit
- Loons, geese passing over, a woodpecker by day

## Driving
- Seat belt, seat creak, glove box, key jingle
- Heater fan and vents, glass clearing
- Turn signal and gear lever
- Things in the trunk sliding on a bend
- Dash trinkets jingling on bumps (S)
- Wipers on dry glass, a snow lump hitting the windshield
- Engine ticking as it cools after you park
- Bridge planks, gravel, ice cracking under tyres
- Tunnel or trees passing: a soft whoosh
- Snow plough passing, sled dogs, a far chainsaw
- Animals crossing: hoof clops, moose grunt, reindeer bells (S)

## Town
- Shop door bell, a slightly different one for each shop (S)
- Street murmur that follows how many people are out (S)
- Pigeons: cooing, wing burst when they scatter (S)
- Traffic light: relay click on each change (S)
- Street lamps: buzz and tink as they come on at dusk (S)
- People: "hey!", laugh, shoes scuffing, a whistled tune (S)
- Shop rooms, each with its own quiet bed:
  - Diner and burger: grill sizzle, order bell, fryer
  - Bakery: oven hum, tray, paper bag. Cafe: steam wand, grinder, cups
  - Pizza: oven door, dough slap. Ice cream: scoop, freezer hum
  - Grocery: till, bag, fridge hum. Hardware: nails in a tin, paint shaker
  - Pets: puppies, budgies, fish tank. Library: page turn, stamp, a "shh"
  - Post office: stamp thump, parcel tape. Cinema: projector, popcorn, muffled film
  - Church: candle lit, pew creak, large echo. Clothing: hangers, curtain
  - Fire station: radio chatter. Doctor: clock, clipboard
- Arcade: cabinets blipping across the room, claw motor, tickets printing
- Flags and banners flapping, shop signs creaking in gusts (S)

## Menus and HUD
- Hover, press, back and "can't do that", all wood and paper (R: one `tick`)
- Panel opening: paper unfold. Closing: paper fold
- Slider: small wooden notches. Toggle: a peg
- Notebook: pencil tick when a task is done, a stamp for a new find
- Coins counted up one by one on the morning screen
- Upgrade bought: hammer taps, then a warm chord
- Hotbar: a different pick-up for wood, metal, glass, cloth and paper (R: one `pickup`)
- Low fire or hungry guest: a gentle nudge, never an alarm
- Photo mode: a real shutter and film wind (R: `tick`)
- Save done: a tiny pencil scratch

## Rules for whichever we build
- Generated with Astra (Codex's Sound generator), cut by `tools/pad_sounds/cut.py`. Never made by code.
- 3 to 6 takes of anything that repeats, with small pitch and level changes.
- Little sounds stay quiet and close; a cap on how many play at once, so the inn stays cozy.
