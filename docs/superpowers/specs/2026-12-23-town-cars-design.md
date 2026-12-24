# Cars driving in town

Approved by Kevin, 2026-12-23 ("completely remodel the npc cars ... and then do it"). Third of five pull requests that make the map livelier, after [[2026-12-23-shooting-stars-design]] and [[2026-12-23-town-smoke-birds-gusts-design]]. It drives the remodelled cars, which are their own pull request. The town is Christian's: he should look at it.

## Why
Maplewood Falls has streets, traffic lights and stop signs, and the only car that ever used them was the keeper's.

## What
- Three cars about in the afternoon, one in the evening, none from ten at night or in a blizzard. One of each of the four kinds, each its own paint, with a townsperson at the wheel.
- Each comes in off the mountain road, takes one of four ways (round the square, up Maple Lane either way round, or down round Lake Lane's island) and goes out the way it came. They appear and leave 110 m out along the road, and none sets off while the keeper is out on that road: some are already driving round when the keeper arrives.
- They keep right, stop at red lights and stop signs, and slow for bends. They stop for the keeper, the keeper's car, anyone on the road and the car ahead. Nothing is ever hit.
- Kept waiting by the keeper they toot once. Honk at one and it toots back.
- Townsfolk at a kerb wait for them as they do for the keeper's car. Pigeons go up as one passes. Headlights and tail lamps from dusk.

## Approaches
- **Fixed lanes, no car physics (chosen).** `cabin-keeper/blender/town_lanes.py` lays the lanes along the town's own street lines, as the mountain road's oncoming cars do. Predictable, cheap, and cannot leave the road.
- Real car physics with steering: cars would bump kerbs and get stuck, and each costs far more to run.
- Pathfinding on the townsfolk's walkable ground: it is made for walking, and has no lanes.

## Not in this part
- Parking, and people getting in and out.
- Church Lane: it is a dead end with no room to turn round.
- Backing up. If the keeper's car stands nose to nose with one, it waits.
