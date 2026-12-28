# The cabin's inside, remodelled

2026-12-28. Kevin: the outside was remodelled, so the inside must be too. Two reference pictures (from above, and at eye level) are a guide, not a target: fix what looks wrong in them. Everything in clay, final quality for the Steam demo. Follows [[Inn layout]].

**What Kevin asked for by name**
- The ladder faces into the cabin, not the front door.
- A tall leafy plant in place of the Christmas tree.
- The fireplace in line with the chairs and the rug.
- The pantry not stranded away from the kitchen.
- Upgrades stay upgrades: the room must look finished with none of them, and with all of them.

**What was wrong in the pictures, and the answer**

| Problem | Answer |
|---|---|
| The fire is right of the rug and chairs | Hearth, rug and chairs share the line x 0 |
| The chairs turn their backs to the fire | Both face it, mirrored |
| The side table blocks the way to the pot | It stands at the rocker's elbow; the middle is open from the door to the pot |
| The dresser floats between kitchen and hearth | It closes the counter's end, a step from the pot |
| The gramophone and table wall the kitchen in | Records keep their own corner; the table stands clear |
| The bunk's ladder is at the door end | On the room side, facing the hearth |
| Pegs and mittens lie on the floor | On the wall over the boots |
| Two benches and a sofa by one window | One window seat, the bench upgrade |

**Approaches:** (1) move today's furniture: quick, but it stays thin next to the new outside; (2) one new room model: looks right, but breaks upgrades and paint finishes; (3) resculpt each piece on its own, with the names of parts and materials the game uses. Chosen: 3.

**Without upgrades:** counter with sink, chopping board, mugs and pans; dresser; hearth with armchair, rocker, stump table and a plain rug; log holder; records; the bed in its curtained alcove; round table with two stools; chest, pegs, boots and mat by the door; the plant.

**What each upgrade adds:** the cot under the left window, the window seat under the front one, the loft on the bed's posts, the stove where the log holder was, the baking things on the counter, and the small decorations in places kept free for them. A guest's gift rug takes the plain rug's place.

**How:** `cabin-keeper/blender/clay_inside.py` holds the sculpts, built by `build_cabin_clay.py -- --set inside` into `clay_inside.glb`. Places are in `InnDress.PLACES`.

**Added the same day (Kevin):** nothing of the old look stays. Coziness first, as in the reference: warm light with no dark corners. The room's own wood (dark joints, narrow red-brown boards, a boarded ceiling), a fireplace of round fieldstone, new window frames and curtains, and wooden sashes for the window upgrade, never white. The beds, window seat, loft and curtains are in `clay_beds.glb` (`--set beds`).
