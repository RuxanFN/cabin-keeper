# The valley train

Route B picked by Kevin, 2026-12-24. The same day he sent a reference picture for the train and corrected the model as it was made; the bridge, the tunnel mouths and the crossing itself are still to be built. Last of the seven ideas he picked to make the map livelier.

![[valley-train/route-b.png]]

## Why
The valley past the lake is empty. A small steam train that crosses it at set hours gives the inn, the lookout and the road something to look up for, and its whistle late at night makes the mountains feel lived in.

**Not in this:** riding it, a station, passengers or cargo to serve, a timetable on screen, quests.
**It fails if** it looks like a toy or a placeholder up close, floats or clips, spoils the lookout's view, or costs frame rate while no train is running.

## The route
- Out of the mountain north-east of the inn at (190, 45, -150), over the snowfield behind the fishing village's cliffs, into the far east wall at (494, 48, 441). About 690 m in the open, never steeper than 1.5%, no bend tighter than 215 m. No tree stands within 10 m of it and it never crosses the road.
- One curved stone viaduct all the way: 33 m tall at its highest in the north, about 10 m where it meets the east wall.
- At 10 m/s a crossing takes about 70 seconds. Seen for about 36 s from the inn yard, 52 s from the lookout, 16 s from the ridge road and 23 s on the road into town. Buildings hide it from the town's streets. It is not visible from the harbour, under the cliffs.
- The track runs on at least 90 m inside the mountain at both ends (the train is about 54 m), so it is wholly out of sight before it stops. The mountain covers the whole of it, but only by 4 m right at the north mouth: check that spot in the game before modelling the mouth.

## The models
All built through the Blender MCP in Kevin's Steam Blender, looked at from every side while modelling. Each is saved as a script in `cabin-keeper/blender/` so it can be rebuilt. Clay look, like the town and the village.

- **Engine:** after Kevin's reference picture. A faceted black ten-wheeler: diamond stack, brass bands, bell and dome caps, a gold maple leaf on the smokebox door, a round warm headlamp, red front beam, planked cowcatcher, three big spoked wheels a side joined by a pale rod that really turns, two amber windows a side in the cab, thick snow on its roof. No coal tender: Kevin found it looked off between the engine and the carriages and had it replaced by a carriage like the others.
- **Five carriages** (8.5 m each), the same black as the engine: brass lines, curved snowy roofs with a raised row of little windows, stovepipes, lamps on the end platforms, garlands with red bows, amber windows with curtains and a few passengers. The first is a baggage car with a sliding door and a wreath; the last has an open balcony with a maple leaf and two red lamps. Pictures: ![engine](valley-train/train-engine.png) ![whole train](valley-train/train-whole.png) ![last carriage](valley-train/train-last.png)
- **Viaduct** (`build_viaduct.py`): 42 round arches on tapering piers of rough stone blocks, every sixth pier with a buttress and a small refuge up each side. Warm string lights hang in swags along both faces, under the deck so they never cover the train (Kevin, 2026-12-24, instead of the first version's lamps up beside the track; lanterns at the arches' feet were tried and dropped). ![lit at night](valley-train/bridge-string-lights.jpg) ![close by](valley-train/bridge-string-close.jpg) Snow along the kerbs, icicles under the arches, drifts at the feet. Built whole along the curve instead of from repeating pieces: no kinks, no stone twice. Every stretch exists twice, with raised stones close by and flat ones past 190 m.
- **Two tunnel mouths:** a stone arch with a keystone, corner piers, a snowy crest, icicles, smoke-dark stones over the arch, and a bore that darkens to black before the mountain's own surface comes into it. The north hillside slants across the line, so that mouth is a tall block of masonry standing out of the slope. Pictures: ![bridge](valley-train/bridge-dusk.jpg) ![from the lookout](valley-train/bridge-lookout.jpg)
- **Separate materials** for windows, lamps and firebox, named so the game can light them by night, as the fishing village's are.

## When it runs
| Hour | What you get |
|---|---|
| 8 AM, 1 PM, 4 PM | A daytime crossing, a short whistle as it comes out |
| 10 PM, if the inn is open | Lit windows, headlamp and glowing steam |
| 1 AM, if the inn is open | The late train: one long, far-off whistle, also heard softly inside the inn |

With the inn closed the clock waits at 8 PM, so there are no night trains then. A crossing takes about 0.7 game hours by day and 1.75 at night.

- It turns round out of sight, so the direction alternates.
- 5 to 8 PM is left out: once the inn opens those hours pass in seconds.
- Sleeping and opening the inn sweep the sky through the hours in seconds. No train starts then, and one already on the bridge is hidden and silenced.
- Fog: the bridge and train fade to a dim shape, with the lamps' glow and the whistle coming through. Blizzard: no train.
- The sound arrives late, at the speed of sound, like the avalanche's rumble.

## How it works in the game
- `godot/scripts/valley_train.gd` (`ValleyTrain`), added by `mountain_road.gd` beside `PeakLife`. It moves the train along the track in real seconds and turns the wheels. A train starts only when `NightClock.hold` is below 0 and the hour passes a set time in one small step; the first frame only notes the hour. Between trains the train is hidden and its script does nothing but watch the hour.
- The track's line is `godot/data/valley_track.json`; `build_viaduct.py` and the train both read it, so they can never disagree. The ground under the bridge is in `cabin-keeper/blender/viaduct_ground.json`, taken out of the game: take it again if the terrain there changes.
- Bridge and train use `clay_vista.gdshader`, as the village does, so they stay visible past the night fog's edge. On foggy nights their own haze (`haze_k`, `haze_max`) is raised, or up to half of them would still show. Lit parts use `village_glow`. That shader places snow by world position, so try it on a moving roof first: the train may need its snow painted into its texture instead.
- The bridge sets its own draw distances: the road zone hides anything past 70 times its size, so a lamp would be gone at 70 m.
- Steam is `ChimneySmoke.make_puffs` with `windy`, thicker as it leaves the tunnel and off inside it. Coal grey by day, so it stands out from the white mountains, and pale by night (Kevin, 2026-12-24). The puffs are large, to show from 230 m, and the bounds always hold the keeper, so the trail keeps going while it is out of view. ![smoke by day](valley-train/smoke-day.jpg)
- Bridge and mouths are solid through a few simple collider meshes (the collider builder skips MultiMeshes). Wing walls and parapets keep the keeper off the track. If they get onto it anyway, no train starts, and one already running stops short. Nothing is ever hit.
- **Frame rate:** budget from the lookout 60 draw calls, 250,000 triangles and 0.3 ms for bridge and train together. Measured 2026-12-24 by turns at 1280x720: 60 draw calls, 156,000 triangles, about 0.07 ms.

## Sounds
Real recordings (CC0), not generated, cut by `godot/tools/bake_train_sfx.py` (sources listed there): a distant steam whistle as it leaves the first tunnel, and a loop of a steam train rolling by. Kevin left the choice open (2026-12-24). The game's placed sounds go silent past 40 m, so the train sets its volume by distance itself, and uses the `Muffled` bus while the keeper is indoors.

## Approaches
- **A stone viaduct built by a script along the stored line the train moves on (chosen).** Close detail everywhere at a steady cost, and the route can still be nudged.
- **The whole bridge as one sculpted model.** Every stone unique, but either blurry or very heavy at 690 m, and slow to change.
- **Snow bank with one short bridge.** Cheaper, but the train would sink behind the pines from the inn and the road, which is what route B was picked for.

Routes not taken: A, a ledge behind the inn (barely seen from the road into town), and C, the foot of the far wall (the train looks tiny).

![[valley-train/routes-map.png]]

## Steps
Three small pull requests, each with close-up and in-game pictures for Kevin, day, night and fog.
1. The viaduct and the tunnel mouths, in place. Check: every pier's foot is in the ground and the deck and mouths are solid.
2. The train: models, crossings, steam and lights. New check part `train` (`CheckRun.PARTS`, called in `world.gd`): each set hour starts one crossing, sleeping and opening start none, the train stays on the track and goes away afterwards. It moves `n.day` and `n.time`, not `hold`.
3. The sounds.

## Christian
The bridge runs behind the fishing village and its falls, which he built, and changes the skyline above them in the lookout's view. It touches none of his models. He should see the picture before step 1 is merged.
