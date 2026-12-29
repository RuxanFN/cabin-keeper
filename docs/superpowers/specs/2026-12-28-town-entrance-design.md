# The way into town

Kevin, 2026-12-28: the empty early stretch before the town (old log cabins on bare snow, about 440 to 560 m along the mountain road) is
completely overhauled and livelier, with real light and shadow. Lettering on the new models is painted flat, never raised.

## What stands there
- **The gate** at 456 m: a timber gate over the road, MAPLEWOOD FALLS painted on its board, two hung lanterns.
- **Seven homes**, each its own shape and colour. Left: the red barn with its farm stand (476), the long gold house (497), the open lot with the
  fire ring (519), the tall rose house (541). Right: the cream farmhouse (490), the two-storey teal house (510), the slate house with its garage
  and hockey goal (528), the green house with its glasshouse (546).
- **Lights strung over the road** at 501, 519 and 536 m.
- **Yards**: snow fort, snowmen, sleds, a table, hay, woodpiles, birdhouses, mailboxes, split-rail fences, parked cars, drives and paths
  trodden through the snowbank.
- **People**: two at the fire, somebody minding the farm stand, the sledding hill in the lot kept for it.

## Approaches
1. Repaint and dress the old cabins: cheapest, still the old empty stretch. No.
2. Reuse the town's houses: consistent, but the way in would look like more of the same street. No.
3. **New homes in the town's clay (chosen)**: made with the same kit as the town's shops, so they take ClayLook's shader, real shadows and the
   living snow with nothing extra.

## How it is made
- `cabin-keeper/blender/build_townway.py -- <key>` writes `godot/assets/models/way_<key>.glb`.
- `cabin-keeper/blender/build_road.py` lays the lots level, opens the snowbank at the drives and sets everything down (`WAY`, `WAY_DRIVES`,
  `PropAt_tw*`). The pines, rocks and grass elsewhere on the road keep their places (`WAY_WAS`).
- `godot/scripts/town_way.gd` puts it in the game: rooms and lamps by the hour, fire, colliders, parked cars. Check: `--only way`.
