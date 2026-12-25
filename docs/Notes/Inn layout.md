# Inn layout

2026-12-25. Kevin: the inn is cluttered and it isn't clear where things are, since the cooking additions and the vinyl shelf; organize it and make it cute and cozy. The layout itself was Claude's proposal. Follows [[2026-12-25-treat-minigames-design]] and [[2026-12-25-vinyl-shelf-design]].

**The rule: each part of the room is for one thing. New things go in the zone they belong to, not where there is floor left.**

| Zone | Where | What |
|---|---|---|
| Kitchen | back wall, left of the hearth | pantry, fish pail, baker's counter (cookies, bread, pie, coffee, in that order), chopping block, spices and clock above, runner rug |
| Hearth | back wall, middle | kettle, slow pot, skillet, soup pot, Dutch oven, toasting fork; armchair and rocker round the big rug |
| Biscuit's nook | right of the hearth | wood stove, her basket |
| Records | back right corner | record shelf, gramophone, round rug |
| Your bed | right wall | washstand, bed, loft above |
| Entry | front wall, by the door | coat tree, pegs, quilt chest and spare quilts, a lantern above; bench under the window |
| Dining | front left corner | table with only the guest book, candle and mugs; rubber plant |
| Guest cot | left wall | cot, books, window |

- Places are in `InnDress.PLACES`. What you press E on has its own constant: `Cocoa.KIT_AT`, `Treats.*_AT`, `Vinyl.AT`, `Pond.BUCKET_AT`, `Cat.BASKET_AT`. Guests' ways round the furniture are `Guests.SEATS`, `Guest.SNOW_VIA` and `Potties.start`.
- Pictures from above and from standing height: `godot --path godot -- --inn --all-up --room-shots <existing dir>`. `QA_ROOM="name|from x,y,z|to x,y,z;..."` takes any other view.
