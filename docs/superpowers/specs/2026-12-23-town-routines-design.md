# Morning and evening in Maplewood Falls

Approved by Kevin, 2026-12-23. Part 6 of the livelier map ([[2026-12-23-town-cars-design]] was part 5).

## Why
The townsfolk already live a whole day, but nothing in the town looked like morning or evening: every street lamp switched on in the same instant, windows could glow at midday, and nobody dealt with the snow.

## What
- **Morning, 5:30 to 10 AM.** Elias, Otto, Mara and Hazel shovel the sidewalk before their houses. The clerks of the bakery, cafe, grocery, post office, diner and record shop sweep before their shops on their way in. The strip of fresh snow shrinks with every shovelful and powder flies. Stop a regular and they lean on the shovel and talk; after a blizzard the snow is twice as deep and they grumble.
- **Evening.** Street lamps flicker on one after another from the west end of town to the east, 0.4 of a game hour (40 s) from first to last, and go out the same way in the morning. Each house lights its windows at its own moment, and only if someone is home and it is getting dark.

## How
- A chore is an ordinary entry in a person's day (`shovel` at a `path_*` place, `sweep` at a `sweep_*` place), so nobody is ever in two places. `TownChores` owns the snow strips and how far each has got.
- The strips lie on the grey sidewalk, not on the yards: there the cleared stone shows, and the ground models need no change.
- The shovel is the keeper's own. The corn broom is new (`cabin-keeper/blender/build_broom.py`).

## Approaches considered
1. **Entries in the timetables** (picked): the clock, spawning, talking and walking all work already.
2. Separate shovelling actors: simpler to place, but Mara could be seen shovelling and at the post office at once.
3. Clearing the real ground snow: the ground maps are baked, and nobody would see the difference from a strip.

## Left out
Clearing roads and roofs, the hardware store (its step has no sidewalk to sweep), and the keeper helping a neighbour for a coin or a cookie (a possible follow-up).
