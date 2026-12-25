# The mountain highway

Kevin's idea, 2026-12-25: a highway the player can only see, like the train, with cars driving on it, in the game's own style, everything modeled in Blender through the MCP. **Route picked by Kevin the same day: option 2, beyond the town (green). The rest of the design waits for Kevin's go-ahead.** Companion to [[2026-12-24-valley-train-design]].

## Why
The train is an event a few times a day. The highway is the opposite: always there, always quietly moving, and at night a string of small headlights along the mountain. It makes the world feel bigger than the inn and the town. (My reading of the idea: Kevin to correct.)

**Not in this:** driving on it, exits, a junction with our road, stops, crashes, quests, sound (nearly always 270 m away or more).
**It fails if** it looks like a modern motorway, a flat ribbon stuck on the mountain, or toy cars on a loop; if it floats or clips; if it spoils the lookout's view or is seen behind the train's bridge; or if it costs noticeable frame rate, since unlike the train it never goes away.

## The look
An old scenic mountain highway: one lane each way on a ledge cut into the rock.

You always look **up** at it, so its surface is hardly ever seen. What shows is the outer edge, so the work goes there:
- a rough stone retaining wall with snow on its ledges, in the same stone as the viaduct
- a low, open timber guardrail, so it does not hide the cars
- stone arches over the gullies, a tunnel mouth at each end
- a few warm lamps at the tunnel mouths only: the cars are the lights

**Traffic:** seven small low-poly vehicles in rounded old shapes and the town cars' muted colours: sedan, wagon with skis on the roof, pickup with a tree in the bed, camper van, coach with lit windows, log truck, snow plow with an amber beacon. All new models: the near cars (`npc_*.glb`) are far more detailed than this distance needs.

## The route
Kevin, 2026-12-25: more options, because a highway behind the train would be bad. The first draft's route (118 m up the east mountains) and its lower versions are therefore out: from the inn and the lookout they lie behind the train's bridge.

These were tried in the game the same day, with plain strips for the road and boxes for cars:

| Option | From the inn yard | On the drive | Train | Verdict |
|---|---|---|---|---|
| **1. Behind the inn** (orange), north range, 50 m up | Clear over the trees, 185-330 m away; a car is about 15 pixels long at true size | Seen from the lookout, looking back toward the inn | Ends left of the train's tunnel; nothing behind the bridge | Good; not picked |
| **2. Beyond the town** (green), south range, 90 m up | Too far (about 900 m) | Ahead of you on the ridge and on the way into town | Other side of the map | **Picked by Kevin** |
| **3. Both**, one highway that passes out of sight between them | As 1 | Both ways: 2 going, 1 coming home | Clear | Not picked; about twice the road to model |
| 4. South-east wall, by the great falls (pink) | About 700 m away, trees not tested | Small pieces between trees, and it crowds the falls | Starts right beside the train's tunnel | No |
| 5. West range (blue) | Hidden by trees in the view tried | Only a scrap at the lookout; mostly hidden by the high pass | Clear | No |

![options](highway/options.jpg)

**The line, fitted 2026-12-25 (Kevin approved the first line; the model's changes are his to approve):** `godot/data/highway_line.json`, a point every 2 m plus the two tunnel mouths, in metres along it. It was fitted to the mountain's surface, the great falls' mountain included.

![line](highway/line-day-night-fog.jpg)

Plain stand-ins for the road, bridges and cars, on the first line. Modelling moved that line up to 21 m sideways and 6 m up, because sampled every metre the slope stuck through the road in places. The line now:

- 596 m of open road between the two tunnel mouths, 78 to 87 m up; mostly gentle, about 9% at the steepest; no bend tighter than about 60 m. The west mouth is about 145 m further east than on the first line.
- Most of it stands on stone arches, the rest on retaining walls. Nothing covers it on the way: a gallery over the spur by the east mouth was modelled and taken out (Kevin, 2026-12-25: "a single continuous road"), so the road climbs over that spur instead. The two short tunnels and the timber sheds are out too.
- Both bores end in black before the mountain's own surface comes into them (10 m in at the west, 8 m at the east), so vehicles must go out of sight there.
- No fog or haze on it in any weather (Kevin, 2026-12-25), and its shaded side, the one the town sees, gets light thrown back by the snow (`turned` in `clay_vista.gdshader`), or it was black.

![model](highway/model.jpg)

The road in the game (dusk and clear night were taken just before the last snow at the feet of the stone was removed).

- Lower lines (61-65 m) needed fewer bridges but sank behind the pines on the ridge.
- Seen best from Main Street, which points straight at it, then from the road into town. On the ridge it shows over the pines. From the inn yard trees hid it in the view tried.

**Found while fitting it:**
- **The player can climb to it.** Measured on the terrain (slopes under 45 degrees), about 80% of it can be reached on foot. So the stone wall and the bridges are solid, and vehicles stop short for the keeper, as the train does.
- **The slope faces north and is in shade by day.** Pale stone and lighter car colours, or everything reads as one black band.
- **Headlights need a real glow.** Test lights on `far_light.gdshader` did not show at all. Solved in step 2: they must be drawn one `render_priority` after the clay, and from far off as if 10 m nearer (`over_m`), because the town looks up at the road and the guardrail hid the lamps.

**Car size:** 1.6 times real size, with the road, wall and rail scaled the same. At its nearest from the road into town a car is about 9 pixels long at true size on a 1080p screen, 14 enlarged; from Main Street about 12 and 19.

## When cars drive
| Time | Traffic |
|---|---|
| Day | About 12 vehicles, in loose groups with gaps |
| 4 PM to 10 PM | About 18: the string of headlights |
| 10 PM to 1 AM | About 7 |
| 1 AM to 5 AM | 1 or 2, sometimes a lone truck |
| Fog | Fewer; mostly glowing lights |
| Blizzard | Only the plow, beacon turning |

![the cars](highway/cars.jpg)

![in the game](highway/traffic.jpg)

String lights like the train bridge's hang along both faces (Kevin, 2026-12-25): 658 bulbs.

![string lights](highway/string-lights.jpg)

- White lights coming toward you, red going away, as the peaks' far car already does.
- About 18 m/s, so a crossing takes about 40 seconds. All vehicles in a lane share one speed, so none can drive into another; the gaps vary.
- The number changes only while a vehicle is inside a tunnel. None appears or vanishes in view, also when sleeping or opening the inn sweeps the clock.

## How it works in the game
- **One line for everything:** `godot/data/highway_line.json`, read by both the Blender script and the game, as the train does. The mountain's surface along it goes in `cabin-keeper/blender/highway_ground.json`.
- **The road:** `cabin-keeper/blender/build_highway.py` makes `mountain_highway.glb`, built whole along the curve in stretches of about 100 m, so what is out of view is not drawn. It uses `clay_vista.gdshader`, like the train and its bridge.
- **The cars:** `build_highway_cars.py` makes `highway_cars.glb`, 1,600-2,300 triangles each before Godot's LODs (300-600 was planned; the binoculars show them), one shared palette texture. Four kinds come in more than one paint.
- **The script:** `godot/scripts/mountain_highway.gd` (`MountainHighway`), added by `mountain_road.gd` beside `ValleyTrain`, and `highway_traffic.gd` (`HighwayTraffic`) for the cars. One MultiMesh per kind of vehicle, one for all lights (`far_light.gdshader`). No physics bodies, no nodes per car.
- **Frame rate:** budget from the road into town 30 draw calls, 120,000 triangles and 0.3 ms, measured with it on and off. Measured 2026-12-25 (RTX 4080 Super, 1080p, 6:24 PM): 22 draw calls, 146,000 triangles, about 0.1 ms on the graphics card and 0.1 ms of script.
- **The keeper on the road:** simple colliders for wall, deck and bridges; vehicles stop short for the keeper.

## What it touches
- `peak_life.gd`: far cabins, a far switchback and avalanches are placed on these same mountains, by chance. They must keep clear of the highway.
- The loading screen's picture looks toward the train's bridge, so it should not change: confirm in step 3.
- `check_run.gd` and `world.gd`: a new check part, `highway`.
- `godot/README.md`: a system note.
- The new models' `.import` files and palettes must be committed; the train's were forgotten (`godot/BUGS.md`).
- **Christian:** the town is theirs, and this is the skyline behind it. Show them the pictures before step 1 is merged.

## Blender
Everything is modeled live through the Blender MCP in Kevin's Steam Blender, looked at from every side, then kept as a script in `cabin-keeper/blender/` so it can be rebuilt. No generated or downloaded models, no placeholder shapes.

## Approaches
- **A real modeled road on the mountainside, light far-off cars on top (recommended).** Holds up in the binoculars, cheap to run.
- **Only moving lights at night, no road.** Nearly free and part of it exists, but there is nothing by day.
- **Real cars from the drive (`npc_*.glb`) on it.** No new car models, but far too heavy for 20 at once and not the new models Kevin asked for.

## Steps
Three small pull requests, each with pictures for Kevin by day, at night and in fog.
1. **The road.** The line is settled (above) once Kevin approves it. Then model wall, rail, bridges and tunnel mouths. Check: nothing floats, both ends are inside the mountain, wall and deck are solid, `peak_life.gd` keeps clear.
2. **The cars.** Model the seven vehicles; show Kevin a picture of all of them before they go in. Then traffic, lights and weather. Check part `highway`: every vehicle stays on the line and in its lane, none overlap, counts follow the hour, none appears outside a tunnel, only the plow runs in a blizzard.
3. **Finish.** Measure frame rate, look through the tower's binoculars, check the loading picture, write the README note.

One full `--inn --check` per pull request, plus pictures in the real game: the checks never draw shaders.
