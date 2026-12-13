# Seamless world: inn, road and town with no loading screens (design, 2026-12-05)

Decided with Kevin. Owner: Kevin (driving, phase 3). The town (Christian, phase 4) builds on this.

## Goal
Drive the car from the mountain inn to the town in about one minute, with no fade and no loading screen. The drive must look
perfect: cozy, cute, low-poly, indie, with a daytime-sunset variant as well as the night one.

## Not goals
No open world, no second car, no floating origin unless the world passes about 2-3 km.

## Architecture (my call)
- One persistent world root: car, player, HUD, `NightSky`, `NightClock`, `GameState`. The sky moves out of `mountain_inn.gd`
  and `mountain_road.gd` into the root.
- `mountain_inn`, `mountain_road` and the town street stay scenes and become zones, loaded additively by distance from the car
  with `ResourceLoader.load_threaded_request`. Instancing is spread over frames (the inn has about 5,000 meshes).
- Preload the town about 60% along the road. Past the first bend the inn drops its interior and keeps a cheap shell; the interior returns on approach.
- `GameState.travel` stays for the title and sleeping only. The car keeps its position, so `trip_from` and `arrive(from)` parking go away.
- New check `-- --world --check`: an autopilot drives inn to town, asserts no scene change or fade, and that the worst frame hitch stays under a budget.
- The existing four checks (`--check`, `--inn --check`, `--road --check`, `--title --check`) must keep exiting 0.

## The road
About 600 m (now about 320 m, 35 s at 9 m/s, top speed 14 m/s). `build_road.py` makes the road and the `RoadPt_*` centreline
empties; new props are placed with empties like `TreeAt_<kind>_<n>`. One thing to look at every 10-15 s:
1. 0-10 s: pine woods, the inn's chimney smoke behind.
2. 10-20 s: lookout over a snowy valley, frozen lake, tiny far-off village.
3. 20-35 s: snowman by the guardrail, a hare crossing, a wooden bridge over a frozen creek, a roadside shrine or lantern.
4. 35-50 s: ridge with stacked layered peaks, low sun or moon, cloud banks below (the postcard shot).
5. 50-60 s: trees thin, first lit cabins and smoke, town lights.

Distant mountains: a few layered low-poly ridge silhouettes with fog bands between them, fog tinted by `NightSky`.

Built (step 2): the road is about 580 m (`build_road.py` CTRL; with the driveway and the street the autopilot takes about 58 s).
Beats in metres along the road: woods 0-100, lookout 112-160 (pull-out, log fence, benches, the valley with its frozen lake and a
village of nine cabins), guardrail and snowman 194-234, hare at 232, bridge at 260, shrine at 300, ridge 340-450, cabins 488-556
and two town lamps. Far scenery (lake, village, ridges, fog bands) uses `shaders/vista.gdshader`, its own haze over the night fog.
Mountains: four full rings (`Vista_ridge0..3`, radius 520-1450 m round (50, 330)) plus the postcard ridge for beat 4
(`Vista_ridgeP`). Crests are midpoint displacement plus skewed massifs; each column is a seven-row face where summits push spurs out toward
the viewer and cols cut back, so every peak has a lit and a shaded flank. One row sits on the jagged snow line: snow above,
rock below. `vista.gdshader` lights ridges as toon facets (`facet` = how much light a face turned away keeps: rock .12,
snow .55), and shaded snow gets a sky-tinted glow (`sky_glow`), so the crest, not the snow line, is the silhouette even when
the range is backlit (before, grey snow melted into the haze and the jagged snow line read as rows of pyramids). Ridges
haze to at most .7, so the far rings never fade out. Near rings darker and finer, far ones paler and smoother.
The valley floor round the lake and the village is vista snow too (`Vista_shore` runs 38 m out, sunk under the walls), so
the cabins stand on snow instead of floating in the fog; valley crags stay in the fog. The road verges have grass and
branches only (1.0's holly shrub read as bare green boxes).
Terrain detail (build_road.py): wind drifts in the heightfield (`drift`, long mounds steep in the lee), granite outcrops on the
hillsides (crags along the drops, none on the lookout's view), groves and clearings (`grove`) with a fifth young trees and beat 1
denser, verge grass and shrubs, reeds on the creek banks, a shelf-ice rim and reeds round the lake. The terrain runs on under
the town street's edge, so there is no seam.

The far village (build_road.py, "the far village"): laid out by hand, not in a ring. The east shore has its own gentle shelf in
`height_at` (the bowl's wall had the back row on a 50 degree slope); the shelf fades out at the shore so it never covers the
water. Nine cabins in six kinds (`Road_cabinA..F`), each turned a little off the lake, with its yard (woodpiles and sleds from
road_props.glb as `vx<name>`, barrels, a woodshed, outhouses, a fenced plot, a sawhorse, a washing line). A lane runs behind
the shore row to a fire ring, and a path from there goes down to the fishing dock, whose shore end rests on the bank and whose
posts stand in the water. A well, a food cache on stilts, a smokehouse and a fish-drying rack are shared; a sauna stands at the
south end with a path down to the water. A rowboat lies upturned on the shore, a bench looks over the lake, more reeds and
stones grow where the shore bends, and drift logs lie on it. The lake is open water (`lake_water.gdshader`): slow ripples and
catspaw gusts, dark deep water and greyer shallows, a slush lip at the shelf ice, rings round the dock posts. It is lit, so
screen-space reflections (sky.gd) and the valley's `LakeProbe` (mountain_road.gd, re-captured when the hour moves) mirror the
shore, the sky and the moon. Vista meshes: `Vista_paths` (packed snow from every door), `Vista_drifts` (lee mounds). Groves
are `TreeAt_<kind>_g<n>` empties, planted every day without the clearing noise (road_scatter.gd). `vprop` warns
`VILLAGE OVERLAP` when two things collide. One more fog band (`Vista_fog3`, radius 470) hazes the gap between the treeline
and the first range. The village is looks only, with no colliders: nobody can reach it from the road. `-- --road --shots`
adds `v_village/dock/fire/lake/yard.png` and close-ups of the sauna, well, fish rack and cache.

The high pass (2026-12-13, Kevin: sightseeing): a side road off the right at s 280 climbs a new mountain west of the road in four
switchbacks to a saddle about 43 m up, with two pull-outs, a snow gallery dug into the slope, the treeline, a stone hut and a
summit cross, under faceted rock-and-snow peaks built like the far ranges. Details
in README.md, "System notes". Still to come in their own PRs: alpenglow on the peaks at dusk, photo postcards in the notebook and
mountain herbs, and ibex and an eagle on the mountain.

Oncoming cars (road_traffic.gd): one to three a day come down from the town in their own lane, greet you as they pass (headlight flash by night, toot by day) and stop for anything in their way. Nothing is ever hit.

People on the road (`road_people.gd`, models `blender/build_road_people.py` -> `road_people.glb`): a different few each drive
(`DriveSeed.rng("people")`), spawned 110 m ahead of the car and gone 45 m behind, no colliders. A cross-country skier kicks and
glides along the verge (6.2 m out; skis flat on the snow, pole tips planted), a resident walks a husky on a sagging leash (the dog
trots, stops to sniff, and the walker waits), each on a 35 m stretch they turn round at. Three days in four, two or three kids sled
down a snow hill between the beat-5 cabins (a code-built mound on the terrain's snow, foot 13 m off the road), towing their sled
or toboggan back up by its rope; they go in after 10 PM. Stop the car beside one (under `drive_car.EXIT_SPEED`) and they wave and
say one line through `conversations.gd` `start_voice`. `--road --check` runs them 90 s: feet on the snow, nobody near the road,
the kids round their loop, and a stop gets a wave and a line. `--road --shots` adds `p_skier/walker(_feet)/wave/hill/sled/climb.png`.

## Sunset version
A second look for the same drive (golden-hour sky, long warm light, pink-blue peaks). `NightSky` already drives colours by
`skyHour()`, so this is hour keys, fog tints and emissive windows, not a second road. Decide later whether the time of day changes the drive by itself.

## Models
Every new prop is modelled properly in Blender (real effort, no placeholder shapes): snowman, wooden bridge, shrine/lantern,
lookout rail, hare, ridge silhouettes, cabins for the town edge. Low-poly, cozy, readable at 10 m/s.
- Far mountains: `massif()` in build_road.py, ridged-fractal polar heightfields in four rings plus a near range
  (`RING`, `Vista_ridgeP`). `vista.gdshader` snows them by slope above a snow line, lit by the sun or moon, with only
  a thin haze at the feet and an aerial tint on the far rings (`far_tint`); no fog over the peaks.
- Roadside dressing (build_road.py, after the signposts): plowed snowbanks with loose chunks (`BERM`, `Look_chunks`),
  red-tipped marker poles every 15 m, wooden guardrails on the ridge and tight bends (`rail_runs`), rock cuts with
  icicles (`CUTS`), telephone poles with sagging wires (`POLES`). Everything named `Look_*` is moved out of Ground,
  so it has no collider and never narrows the road.
- Road to town: the last 40 m wears to slush with asphalt showing through (`wear(s)`).
- Town street (build_town.py): plowed winter street with a baked asphalt texture set (albedo, roughness, normal,
  2048 px, 4 m repeat), 5 cm crown, gutters, chamfered kerbs, manholes and drains, wet ruts, faded paint. Data maps
  must be Non-Color *before* their pixels are set, or the glTF exporter writes them black.
- Drive fog (Kevin: the inn's fog made the drive bland): `ck_fog_drive` (project.godot shader global, x density scale,
  y most fog) thins sky.gd's fog on the road only; mountain_road.gd sets it to `DRIVE_FOG` and back to 1, 1 on exit.
- No pop-in: `Pines.plant(..., lod)` groups the road's pines in 40 m clusters, Tree_far past `TREE_LOD`, the detailed
  pines are its visibility children (fade mode Dependencies, so they crossfade). world.gd fades each streamed zone and each
  town piece in over `FADE_IN` (`_fade_in`, `GeometryInstance3D.transparency`). `-- --road --shots <dir> --seq` saves
  chase frames through a wood and the town reveal.

## Open
- How time of day is chosen for the drive.
- Whether the town street can be driven through or is park-and-walk (the street scene exists; Christian decides).
