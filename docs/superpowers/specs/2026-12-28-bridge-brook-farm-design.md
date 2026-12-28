# The brook and the carrot farm under the train's bridge

Kevin, 2026-12-28: "add like a little river that flows in the middle of the train bridge ... and it has to make sense", then "make it like a little cute farm. And the person grows carrots there." It belongs to the ride of the intro ([[2026-12-28-daylight-design]]).

## Approaches
- **A brook that joins the wild rivers (chosen).** The land already has a dip across the bridge's line, with the river to the fishing village at its foot. A spring at the foot of the eastern mountains feeds the brook, it runs down that dip, and it ends in that river. Dug, banked and lit by what the other rivers use.
- Moving the river to the village under the bridge: it would change Christian's falls and the village's.
- Water laid in the intro only: it would vanish for anyone who looks up at the bridge from the road.

## What is built
- **Course** (`cabin-keeper/blender/falls_course.py`, `BRIDGE_RUN`): 255 m, 32.6 m high at the spring down to 18.7 m, always falling. It passes between two piers near the bridge's middle, 8 m from each.
- **Farm** (`build_village.py farm`): a red farmhouse with a carved carrot in its gable, five rows of carrots, a scarecrow, a cart heaped with carrots, crates, two cold frames, a rail fence. It stands by the river the brook joins, field and front to the train. Beside the brook itself it was too close under the bridge: the window never showed it. Here it is in the middle of the view from 34 to 42 s.
- **Farmer** (`road_life.gd`, `fvfarmer`): goes along a row and pulls carrots.

## Left out
A path to the farm, talking to the farmer, buying carrots. None was asked for.
