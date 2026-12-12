# Town life: regulars, a background crowd and shop clerks (2.0)

Date: 2026-12-12. Asked for by Kevin. Godot 2.0 only (`godot/`), never `cabin-keeper.html`.

## Intent

Maplewood Falls is empty today: buildings, lamps, signals, walk-in shops, and nobody in them. Kevin wants the town to feel
lived in, and wants the people in it to matter: named regulars you get to know over the days, a background crowd that makes
the streets busy, and a clerk behind every shop counter. This is a base to build onto later (more regulars, quests from
townsfolk, the town inn's guests coming from them), so v1 should be small, solid and easy to extend.

## Goals

- **Regulars:** a handful of named townsfolk, each with a daily timetable over real places in town (shop counters, benches,
  café seats, the square, their own front door). They are where their timetable says whenever the keeper arrives, so you can
  learn their habits ("Mara is at the bakery around four").
- **Getting to know them:** E near a regular starts a short talk. What they say changes as you meet them more often
  (stranger, then hello, then by name and a line about their day). How often you've met each one is saved.
- **Background crowd:** anonymous walkers on short errands, door to door, more in the afternoon, fewer at night, nearly none in
  the small hours.
- **Clerks:** one named person behind each shop's counter. They greet you, and E at the counter talks through them before the
  existing shop panel opens.
- **Opening hours (Kevin, 2026-12-12):** shops close at midnight; the diner and the gas station stay open late as the night
  spots. *My call on "late":* the diner until 2 AM, the gas station all night.
- **Cheap to run:** only people near the keeper are real bodies; the town costs nothing while you're at the inn.

## Non-goals (v1)

- A full 24-hour day. `NightClock` only runs afternoon, then 8 PM to 6 AM; timetables fit that window.
- Needs-driven AI (hunger, cold, boredom), friendship meters, gifts, quests from townsfolk.
- Townsfolk driving cars (guest cars already arrive at the inn's bays).
- Procedural guests (Kevin deferred those; the crowd draws from a fixed outfit list instead).

## Anti-goals (a failure even if it works)

- People popping in or out where the keeper can see.
- Walking through walls, standing inside each other, floating or sinking (check with close-up shots like every feature).
- A frame hitch when the town streams in (`world.gd` already feeds the town in pieces to avoid a 140 ms hitch).
- Regulars whose routine feels random: the whole point is that they're predictable.
- Breaking the cozy look: same people model, same speech UI, cream pixel font.

## Constraints

- **Ownership:** CLAUDE.md names Christian as owner of the town. This touches the town scene, so Christian reviews the PRs (or
  Kevin, as owner, says otherwise).
- The town is a streamed zone of the inn scene (`world.gd`, `TOWN`), loaded past `TOWN_LOAD` on the road and dropped behind
  `TOWN_DROP`. Shops are instanced inside `town.tscn` and are walk-in.
- The clock: `NightClock.sky_hour()`, the afternoon at `DAY_HOUR` and `DUSK_HOUR` rates, the night to 6 AM; paused while a panel
  is open; `hold` for screenshots.
- Two checks per change (the scene's plus one more), never four. Extend the `--check` harness for every feature.
- Small PRs, one per session, playable after each. Notes go in `godot/README.md` "System notes".
- New props are modelled in Blender (no placeholder shapes). v1 needs none: townsfolk are `people.gltf` dressed by colour and
  its existing parts (hats, hair, coats, costumes).

## Approaches

- **A. Timetables plus near/far detail (picked).** Each regular's day is a timetable over named spots. Near the keeper they're
  full walking bodies on a navmesh; far away, their position is just worked out from the clock. The crowd is a pool spawned
  in a ring round the keeper. Clerks are fixed bodies at the counters. Predictable routines (what makes regulars feel like
  neighbours), reuses the guest bodies, conversations and the road people's spawn ring, and stays cheap.
- **B. Everyone always a real walker.** Simpler (no near/far switch) but dozens of full bodies with navmesh, prints and breath
  all the time is heavy for Steam and older machines.
- **C. Needs-driven AI.** More surprising, but makes regulars unpredictable, which is against the point. Could later drive the
  crowd's choice of errand on top of A.

Kevin picked A, to build onto later.

## The design

### Places (`data/town_places.gd`, a table in town space)
Named spots: each shop's door (outside and just inside), the spot in front of its counter, the clerk's spot behind it, bench
seats, café and diner seats, the square, the bridge rail, each regular's front door (a house in `Town_buildings`). Each has a
position, a facing, and a pose (`stand`, `sit`, `lean`, `browse`). Shop doors can come from `town_layout.json` (`place`);
the rest are hand-placed. Every spot must be on the navmesh (checked). Each clerk spot is the shop's own `counter` (`shop.gd`, in the shop's
space) mirrored to the far side of the counter; *my call:* if a shop (the gas station, say) has no walkable room behind its
counter, the clerk stands at the end of the counter instead, with no model change in v1.

### Town navmesh
A `NavigationRegion3D` for the town: street, sidewalks, square, paths to front doors, and the shop floors through their doors.
Buildings, lamps, signals, benches and parked-car stalls are obstacles. The town already has the colliders to bake from:
`town_layout.json` box colliders for the buildings, and the shops' and props' colliders (`static_collision.gd`), so no
collider authoring is needed first. *My call:* bake it offline into a committed resource
with a dev flag (like `--inn --bake-colliders`) instead of at load, so streaming the town stays hitch-free. Rebake when the
town map changes; the check fails if a place is off the mesh, which catches a stale bake.

### Regulars (`data/town_folk.gd` plus `town_life.gd`, `TownLife`)
- Each regular: key, name, role, look (the same shape as `quests_data.gd` `look`, dressed the same way), a voice, a trait, and a
  timetable: a list of `[hour, place, activity]` in sky hours (14 to 30, 30 being 6 AM), for example
  `[[14, "bakery_counter", "buy"], [15.5, "bench_river_1", "sit"], [19, "diner_seat_2", "eat"], [21, "home_mara", "home"]]`.
- **Clock pace:** a game hour is about 40 real seconds in the afternoon and 36 at night, so a 200 m walk takes about 5 game
  hours. Each regular's timetable stays within one neighbourhood, and every entry starts at least the walk time after the
  previous one (worked out at `SECS_PER_HOUR` 38 and walking speed; checked). When the clock jumps (dusk falling fast once
  the inn opens, the dawn time-lapse, `hold` easing), near bodies are put back where the timetable says, out of view, instead of
  running to catch up.
- *My call:* v1 has 6 regulars, plus the clerks (who are regulars whose timetable is "at the counter").
- **Far (no body):** where a regular is at hour h is worked out from the timetable alone: at a spot, or partway along the
  walk between two spots (walk time from the path length at walking speed). No state is simulated while you're away, so
  nothing needs saving or ticking when the town isn't loaded. The clock keeps running on the road and in town, so the
  keeper can be in town at any hour, small hours included. "Home" means indoors and unseen; their window lights up.
  *My call:* house front doors are a place entry, not an openable door: a regular going home walks up to the door and is
  freed only when the keeper isn't looking at that spot (or is past 40 m); leaving home, they appear on the doorstep the same
  way. Openable house doors are a later polish.
- **Near (a body):** inside about 60 m of the keeper, `TownLife` spawns the body at the worked-out spot, already in the right
  pose or mid-walk, out of the keeper's view where it can (behind a corner, in a doorway, or simply far enough off); past
  about 75 m it frees it. While near, the body follows the timetable for real on the navmesh, sits, browses, enters and
  leaves shops (shop doors already swing for anyone close).
- The body reuses the guest body (`guest.gd`: gait, sit, reach, carry, as `Visitors` does for Hob and the Yeti), with
  footprints (`NpcPrints`), breath (`Breath`) and steps (`Sfx.step`). *My call:* if `guest.gd` turns out to need its
  `Guests`/`Visitors` owner or lacks a pose (`lean`, `browse`), the builder adds a thin `TownBody` on the same parts
  (`Guest.stride`, `pose_sit`, `reach_arm`) and the missing poses fall back to `stand`.

### Getting to know them
- E near a regular (prompt "E: talk to Mara") opens `Conversations.start_voice` with lines by trait and by how well you know
  them: met 0 times (stranger), 1-2 (hello again), 3+ (by name, a line about where they are and what they're doing now, from
  their current timetable entry).
- Saved: `g.townMet[key]` (count) and `g.townMetDay[key]` (one count per day) in the versioned `GameState` save, with a
  migration default of `{}`.
- They stop and face you while you talk, then pick their timetable back up (late, so they walk a bit faster).

### Background crowd (`town_crowd.gd`, `TownCrowd`)
- A pool of anonymous walkers, dressed from a fixed list of outfits (`people.gltf` parts and colours), no names, no talk
  beyond a wave and a one-word greeting if you E them.
- Spawned in a ring 25-70 m round the keeper, out of view (the road people's trick), each given an errand: walk to a place,
  linger (browse a window, sit a bench, go in a shop and come out), then walk to a door and go in (freed).
- Count by hour: about 8 in the afternoon, 5 in the evening, 2 after 10 PM, 0-1 after midnight (a dog walker). A cap on live
  bodies overall (*my call:* 20, regulars, crowd and clerks together, town only: the road people and the inn's visitors
  live in other zones and don't count). When the cap is hit, the crowd gives way first, then far regulars; clerks never.

### Clerks
- One per shop: bakery, grocery, café, diner, records, post office, hardware, and the gas station. Each named, with a look and a
  few lines, standing at the clerk spot behind the counter: idle sway, looks at the keeper when close, small reach while
  you're buying.
- E at the counter (`shop.gd` `interact`) first plays the clerk's greeting (short, and only the first visit of the day gets more
  than one line), then opens the existing shop panel. Clerks count toward `g.townMet` like other regulars.
- **Closing:** at closing time the clerk flips the door sign to Closed (the inn's `Item_opensign` model, reused), turns the
  lights down, locks up and walks home on their timetable. A closed shop's door stays shut for the keeper (prompt "Closed,
  opens in the afternoon"); regulars' and the crowd's timetables never send them into a shop after its hours. Opening time is
  the start of the afternoon (the keeper never sees a morning).
- Clerks are spawned with the shop's interior when the keeper comes near the shop, not kept alive the whole time.

### Checks and QA
- A new `check_town_life.gd` in the drive-to-town check (`-- --inn --check` or `-- --road --check`, whichever reaches the town):
  every place is on the navmesh and reachable from the square; every regular's timetable resolves to a valid spot at every
  quarter hour from 14 to 30; spawn and free happen at the right distances; the live-body cap holds; no body overlaps a
  collider or another body; every clerk stands behind its counter while open and has gone home after closing; no timetable enters a closed shop; a talk bumps `g.townMet` and survives a save round trip.
- QA shots: `-- --inn --qa-town-life <dir>`: the square in the afternoon, at dusk and at night, a regular on a bench, each
  clerk, close-ups of feet and seats for clipping.

## Order of work (one PR each, playable after each)

1. Town navmesh plus places table, with the check for places on and reachable.
2. Clerks in every shop, greeting through the counter, with opening hours and closing up.
3. Regulars: timetables, worked-out position, near/far spawn, walking and poses.
4. Talking and getting to know them (`g.townMet`, save).
5. Background crowd.

## Left to the builder

Exact spawn and free distances, walking speeds, idle animation details, which house is whose, the crowd's outfit list, how
places are authored (a Blender empty per spot in `build_town.py` or hand numbers), and the regulars' and clerks' names, roles,
traits and lines (in the 1.0 voice, cozy and short).

## Decided with Kevin

- Approach A, to build onto later.
- Regulars you get to know, a background crowd, and a clerk in every shop.
- Shops close at midnight (Kevin first said 10 PM, then moved it once the clock showed that left only 3-4.5 real minutes of shopping a day); the diner and the gas station open late.
