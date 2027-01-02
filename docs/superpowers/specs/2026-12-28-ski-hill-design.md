# The old ski hill

Kevin, 2026-12-28. **Status:** approved by Kevin, 2026-12-28. All three parts are built, except the groomer at work at night (moved to the restoring). Plans: [[2026-12-28-ski-hill-1-lift]], [[2026-12-29-ski-hill-2-skiing]], [[2026-12-29-ski-hill-3-life]]. On the [[Wish list]] as "Old ski lift". See [[WORLD_DESIGN]], [[PERF]].

## Why
The map feels empty: side roads end at benches, and some places give nothing to take home. Kevin wants landmarks and activities that are worth
going to and feel rewarding, and ways for the player to **earn from more than the inn**. The ski hill is the first of these.

## What it is
A small family ski hill that closed years ago: one double chairlift, a boarded-up lodge, a faded sign, all half buried in snow. The keeper gets
it running again, and it stays alive from then on.

**Goals:** a place you find by yourself; one big moment when the lift starts; a ski run worth repeating; steady side income; new guests at the inn.

**Not goals:** more lifts, a hotel, a ski school, ticket prices to set, staff to manage, tricks or a trick score.

**It has failed if:** it becomes a chore to look after, it pays so well that the inn stops mattering, it can be missed for good, or it looks like a modern resort.

## Approaches
1. **Lift only:** quickest, but a ride you try twice. No.
2. **A small hill that comes back in stages (Kevin's pick):** more work, built in three parts that are each worth playing.
3. **A full resort:** months of work, and it competes with the town inn. No.

## Where
- **Lodge and bottom station:** the lot west of Pine Hollow, (-110, 150), radius 40. It is kept free as `pine_hollow_west` in
  `godot/data/map_sites.json` and becomes the site `ski`. The Pine Hollow road (`hollow`) runs on about 40 m from the trailhead to it.
- **Top station:** just below the High Pass saddle, (-215, 310), near the summit hut and the lookout tower.
- **The land** (measured in `mountain_road.glb`): 191 m from lot to saddle and 40 m up, about 21% on average, steepest in the lowest third.
- **Clear of:** the sled run (it stays north of z 315) and the pass road. The rock peaks begin 18 degrees west of the lift's line, so the lift and
  run keep east of them.
- The hot springs need another lot.

## How it comes back

| Stage | What you do | What changes |
|---|---|---|
| Closed | Find it: dead chairs show over the trees from Pine Hollow | Dark lodge, snow over the sign, an old trail map on the wall |
| Parts | Find three parts. The empty places in the lift's motor show what is missing | Each part is seen going in |
| Running | Pull the lever: the motor coughs, the chairs jerk forward, the lights come on tower by tower up the mountain | The lift runs every day |
| Open | Ski the run once | Skiers on the slope, the lodge fire lit, first ticket money next morning |
| Lit | Buy the slope lamps | Night skiing, and more skiers |

**The three parts**, each from something the player already does:
- **Drive belt:** the garage has one in the back, for 15 coins.
- **Gear:** in Glimmer Hollow, frozen into the rock; break it out with the lent pick.
- **Control key:** on a hook in the fishing village's bait shop, swapped for any fish.

They can be found in any order and are never lost. The trail map in the lodge gets a pencil mark at each place.
Since 2027-01-01 (Kevin: players could not tell where to go) the notebook's Quests tab lists each part, says how to get it and leads you there on the minimap.


## The lift is broken at first (Kevin, 2026-12-29)
You have to fix the lift before anyone can ride it, and it looks broken from the first visit:
- The motor stands open with its belt, gear and key missing. The chairs hang still and crooked under snow, one tower lamp is dark, and one chair has fallen and lies in a drift by the station.
- **The repair, by hand:** find the three parts, fit each one into the motor, and hang the fallen chair back on the cable. Each step shows on the lift as you do it.
- Pulling the lever before that only gives a clunk, and a line saying what is still wrong. Nobody can sit on a chair until the lift runs.
- Once fixed it stays fixed. It never breaks down again, so it does not become a chore.

## The lot is full of life (Kevin, 2026-12-28: "really empty, fill it out")
Nowhere on the lot do you see more than about 8 m of bare snow, except the run's end and the way in for the wagon.
- **From the first visit, run-down:** an old snow groomer under a drift, a shuttered ticket booth, a ski rack with a few forgotten skis, a cold fire ring with log seats, picnic tables under snow, a heap of old sleds, a stack of firewood, dead lamp posts with strings of unlit bulbs between lodge, booth and station, a leaning signpost to the lift and the run, pines and snowbanks round the edge, and animal tracks.
- **Once the lift runs:** the bulbs and lamps come on at dusk, the fire burns, the lodge chimney smokes, the snow is trodden into paths between the doors, the fire and the lift, birds land on the rails, and a snowman stands by the booth.
- **With the skiers (part 3):** skis in the rack, people at the fire and tables, someone in the booth, the groomer at work at night.

## Restoring the resort (Kevin, 2026-12-28)

Asked for while part 1 was being built, to follow the modelling. Putting the place right by hand is meant to be the fun, not a chore list.

- **The sign is broken.** The resort's sign hangs crooked by one chain. You put it back up yourself.
- **The inside is in disorder.** The lodge has been shut for years and looks it. You set it right piece by piece, and each thing you fix stays fixed.
- Every step shows at once and is worth doing for itself, with the reward in how the place looks, sounds and fills up.

Still to be designed with Kevin before it is built: what each job is like to do, how many there are, and what each one gives.

## The lift ride
You sit in first person and can look round freely. The bar comes down by itself. At about 3 m/s the ride up takes
a bit over a minute. The view opens over the trees to the valley, the lake and the town. You can also ride down. It is free for the keeper.

**The chairs have real physics (Kevin, 2026-12-28):**
- Every chair hangs and swings with its own weight: back when the lift pulls away, forward when it stops, sideways in gusts.
- It rattles and rocks as the grip rolls over each tower, dips when you sit down, and springs up when you get off.
- You can rock it: the walk keys shift your weight. It never tips you out.
- The cable sags under a loaded chair and bounces a little. A chair passing the other way sways too.
- At the first start, the whole line jerks one chair after another and the snow slides off the seats.

This is a small swing simulation of our own for each chair, not Godot's rigid bodies and joints: those jitter on a moving cable and cost far more for 22 chairs.
A fixed animation would be cheaper, but could not answer to the wind, the stops or the player. The head-bob setting also calms how far the view tips.

## The top of the hill (Kevin, 2026-12-28)
- You get off at the top platform with two things to do: ski down, or look at the view.
- The run starts right where you get off. A gap in the fence between two flags is the only way onto it.
- A small wooden lookout deck stands to the side, off the run: a rail, a bench to sit on and a viewer to look through, facing the valley, the lake and the peaks.
- Snowy wooden fences close off the rest of the top, and both sides of the run where a skier could leave it, so nobody can leave the map. They stop the keeper on foot and on skis, and they look like part of the ski hill, never like an invisible wall.
- The deck, the fences and the start gate come in part 1, with the lift. Skiing from the gate is part 2; until then you can walk down or ride back.

## Skiing
- One run of about 230 m, winding from the saddle to the lodge, 12 to 16 m wide between the pines. About 30 seconds.
- Walk keys steer and brake; leaning into a turn carves. Three small jumps. Eight pairs of gates.
- Hitting soft snow or a tree's edge slows you down. You never crash, get hurt or fail.
- One to three stars: one for getting down, one for the par time, one for every gate. Best time and split times, like the sled run.
- Skis are lent at the lodge until you win your own.

**How it rides:** worked out along the run's line, like `sled_run.gd`, but on a much wider lane with free sideways movement. Real physics on the terrain would be
harder to make smooth, and the sled run already proves this way. What the two share moves into one place; it is not copied.

## What you earn
A guest who leaves four stars tips roughly 15 to 20 coins, so the numbers are set against that. All are starting values to tune in play.

- **Lift tickets:** each morning after opening, 4 to 6 coins, shown as a line in the morning's news. 6 to 8 once the slope is lit. None after a blizzard.
- **Stars:** 3 coins for each star the first time you earn it that day, so 9 a day at most.
- **Prizes, once each:** first run, a ski poster for the inn; three stars, your own painted skis; par beaten by 3 seconds, a ski hat for the wardrobe; night run with three stars, the hill's old trophy.
- **Guests:** about one evening in three, one made-up traveler is a skier, who arrives cold and hungry and talks about the hill. They tip 20% more if you got three stars that day.

**The rule for every side income, here and in later places:** the inn stays the main living. One place pays about as much as one guest a day, and money
that comes by itself is less than money you go and earn. Nothing is lost by staying away.

**What there is to spend on:** the slope lamps (80 coins). The rest helps towards the upgrades, and later the town inn.

## People
- One lift keeper, new, who worked here when it was open and comes back when it runs. Name, face and voice are the builder's proposal, for Kevin to approve.
- Four to six skiers by day, two or three on lit nights. They ride up, ski down and stand by the fire. They keep out of your way.
- The skier in `road_people.gd` is reused where possible. New bodies follow the new-NPC rules in `CLAUDE.md`.

## Hours and weather
The lift runs from 7 AM to 8 PM, to midnight once lit. In a blizzard the chairs stop and the lodge stays open. If it stops while you are riding, it first brings you to a station.

## Look
Clay, like the rest: weathered timber lodge, rounded steel towers, two-seat wooden chairs with faded paint in a few colours. Lettering painted flat. No modern signs,
no Christmas look. Everything is modelled in Blender, to final quality.

## Saving
One new entry, `g.ski`: parts found, stage, lamps, best time, splits, prizes won, the day stars were last paid. Older saves start at "closed".

## The three pull requests
1. **The hill and the lift:** land, road, lodge, models, parts, starting it up, the ride. Playable by itself: until skiing is in, the hill opens as soon as the lift runs.
2. **Skiing:** the run, its HUD, stars, prizes and best times.
3. **Life and money:** skiers, the lift keeper, tickets, skier guests, slope lamps.

Part 1 changes `build_road.py` and `map_sites.json`, which Christian also works in: tell him before it starts, and merge it soon.

## Checks
- A `ski` part in `--road --check`: parts in every order, start-up, a ride to the top and back, a scripted ski run to the bottom with all gates, a blizzard stop, a save from before the hill, and coins paid only once a day.
- Pictures at eye level, by day, at night and in fog: from Pine Hollow, the lodge, a chair halfway, the top, and the start-up.
- Frame rate on the slope with every skier out, compared with the carnival.

## Left to the builder
The run's exact bends, tower count, how the chairs are drawn cheaply, sounds (from Codex's Sound generator), the lodge's furniture and all wording.
