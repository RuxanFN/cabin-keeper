# The fishing village: a full rebuild (2026-12-22)

Asked for by Kevin: "we need to COMPLETELY overhaul it and redo everything ... make it look higher quality and not like a
prototype", then "make it so u can buy bait and fish there". Related: [[WORLD_DESIGN]] (the drive, the far village).

## Why
The village was scenery, built to be seen from the lookout 60-110 m away. The lane down came later, so the player now stands
next to nine near-identical dark log boxes with flat glowing windows, hard-edged grey paths and blocky props. Nothing in it says
fishing.

## Goals
- A real fishing village in the town's clay style, good from a metre away and from the lookout.
- Buy bait at a bait shop, then fish off the pier with the pond's own fishing game.
- Take a launch out from the boathouse and fish from it, on a lake rebuilt for it (added by Kevin the same day).
- The lane down and the two at the fire ring stay. The frozen bay with its rink and ice fishers is gone (Kevin: "remove this thing").

## Not goals
No walk-in buildings: the bait shop sells through a hatch. No new fish, no new fishing game.

## Approaches
1. **Clay, laid out by `build_road.py` (picked).** New models in `build_village.py` on the town's clay kit; the road script keeps
   placing things, since it knows the ground's height. Costs a road rebuild (about a minute; it reproduces the current file exactly).
2. A hand-placed Godot scene: quicker to nudge, but every height and path would be by eye and drift when the road changes.
3. Better versions of the old low-poly models: cheapest, but it would still not match the town or the clay cabin.

## The village
- **Harbour** (angle 84 of the lake, one frame for all of it): a plank quay, a pier with an L head, rope rails, lamps.
  No lighthouse: tried and dropped (Kevin, 2026-12-22: "it doesnt make sense" on a small lake).
- **Bait shop** on the quay, half on land and half on piles: hatch, awning, goods, a carved trout on the gable, a keeper inside.
- **Boathouse** over the water with an open slip and the launch in it, a small **fishing boat** moored at the pier, a **skiff**. The boats bob.
- **On land**: a two-storey net loft, a smokehouse, a barrel sauna, seven cottages in four designs and colours stepping up the
  shelf, all vertical boards on stone footings, with real window depth (curtains, something on the sill, a lit room).
- **Gear**: drying racks, crab pots, net piles, crates, barrels, an upturned dory, a well, a fire ring, lamps, a carved sign.
- **Ground**: trodden paths with soft ragged edges, a softer shoreline.

## Bait and fishing
- The hatch opens the shop panel: worms, minnows and glow lures (each a pack of casts), smoked fish for the pantry.
- Bait is kept in `g.bait` (casts left of each kind), one used per bite, best at the pier or the pond alike. The "tin of bait" upgrade still works and stacks.
- No rod with you: the keeper lends one at the hatch for free, handed back when you leave the valley.
- The lake uses `Fishing` as it is, through a small `Pond` subclass (`lake_pond.gd`) that puts the hole where you look: off the pier, the
  shore or the boat. The catch goes in the same pail.

## The launch and the lake
- Board her in the boathouse, drive with the walk keys, look round freely. An outboard with a real three-bladed propeller, a bow lantern.
- She slides along ice and piles and cannot be lost. Step ashore at the pier or the boathouse; far from you she goes home to the slip.
- The lake is bigger, with an arm to the south where the water is deep and the rare fish bite. Swell, wake, rings, clear shallows, slush at the ice.

## Checks
`-- --road --village --check` also buys bait, casts off the pier, lands a fish and checks a bait was used, then takes the launch down the arm, fishes from her and steps ashore. Pictures at eye level by
day, on a clear night and in fog, and from the lookout.
