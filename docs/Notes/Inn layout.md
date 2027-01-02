# Inn layout

2026-12-25, new layout 2026-12-28 ([[2026-12-28-cabin-inside-design]]). Kevin: the inn is cluttered and it isn't clear where things are, since the cooking additions and the vinyl shelf; organize it and make it cute and cozy. The layout itself was Claude's proposal. Follows [[2026-12-25-treat-minigames-design]] and [[2026-12-25-vinyl-shelf-design]].

**The rule: each part of the room is for one thing. New things go in the zone they belong to, not where there is floor left.**

| Zone | Where | What |
|---|---|---|
| Kitchen | back left corner | an L of counter: chopping board by the dresser, coffee in the corner, bread, pie and cookies, then the sink; mugs, pans and spices on the walls above; a runner rug |
| Pantry | back wall, between the counter and the hearth | the dresser with the groceries, the fish pail at its foot |
| Hearth | back wall, middle | kettle, slow pot, skillet, soup pot, Dutch oven, toasting fork; armchair and rocker turned to the fire, a stump table at the rocker's elbow |
| Biscuit's nook | right of the hearth | the log holder (once the stove is bought it stands there, and the holder to the right of it), her basket, the record shelf over it, the bookshelf beside that |
| Records | back right corner | record shelf, gramophone, round rug |
| Your bed | right wall | washstand, the curtained bed, the loft on its posts; the ladder faces the hearth; on the wall over the fig, Ada's photograph, once you have found it ([[2026-12-31-cellar-tunnel-design\|the cellar's tunnel]]) |
| Entry | front wall, by the door | pegs with the coat over the boots, doormat, quilt chest with the spare quilts on its lid, a lantern above |
| The bookcase | front wall, between the quilt chest and the window seat | the book with no title; the floor before it is the hidden trapdoor to [[2026-12-31-secret-cellar-design\|the secret cellar]], so nothing may stand there |
| Dining | front left | round table and two stools, the dial phone on the wall beside it, between the window and the visitors' shelf, rubber plant; under the window a basket of wool (the window seat, once bought) |
| Guest cot | left wall | a pouf under the window (the cot, once bought) |
| Plant | front right corner | a tall fig on a round rug |

**One middle line (2026-12-28).** The fire, the rug and the space between the two chairs share x 0. If one moves, they all do.

**Coziness first (Kevin, 2026-12-28).** The room is lit warm: the hearth, amber string lights, a lamp at the rocker, one over the bed, and a soft glow over the table and by the door. No dark corners, no coloured bulbs indoors.

**The pantry holds only food (Kevin, 2026-12-28).** No plates, mugs or baskets on its shelves, and nothing at all when the last basket of food is used up (`cooking.gd` `show_shelves`).

**With and without upgrades.** A gate starting with `!` in `InnDress.PLACES` means "until that is bought": the plain rug, the log holder's first place, the pouf and the wool basket each keep a place that an upgrade or a gift later takes. Look at the room both ways after any change.

- Places are in `InnDress.PLACES`. What you press E on has its own constant: `Cocoa.KIT_AT`, `Treats.*_AT`, `Cooking.BLOCK_AT`, `InnDress.PANTRY_AT`, `Vinyl.AT`, `Pond.BUCKET_AT`, `Cat.BASKET_AT`. Guests' ways round the furniture are `Guests.SEATS`, `Guest.SNOW_VIA` and `Potties.start`.
- Pictures from above and from standing height: `godot --path godot -- --inn --all-up --room-shots <existing dir>`. `QA_ROOM="name|from x,y,z|to x,y,z;..."` takes any other view.
