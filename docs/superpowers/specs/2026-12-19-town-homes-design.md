# Town homes: people live in the houses (2.0)

Date: 2026-12-19. Kevin's idea ("the townspeople actually go into the houses in the town and they live there with their own
routine"), and his pick: see them inside, not walk-in homes. Godot 2.0 only. Builds on `2026-12-12-town-life-design.md` and
`2026-12-19-town-aware-busy-design.md`. Status: approved by Kevin, 2026-12-19.

## Intent

Today people walk to a doorstep and vanish; the house is a solid box with a painted-on door and glowing panes. Walking down a
lane at night you should see who is home and what they are doing, and come to know each house by the people in it.

## Goals

- **They go in and come out:** the front door opens, they step through, it shuts behind them.
- **You can see in:** the ground-floor front windows of a home look into a real, warm room with the person in it.
- **A home routine each:** a few activities by the hour, fitting who they are. Hazel knits by the fire, Otto eats early and is
  in bed first, Pip reads late, Mara and Dot share a late cup of tea.
- **Bedtime you can read from the street:** the room's lamp goes out, an upstairs window glows for a while, then the house is
  dark. In a one-storey house the bedroom is behind an inner door and a side window does the same.

## Everyone has a home and a whole day (Kevin, 2026-12-19: "make sure all npcs have a house and daily routine")

The game day runs 5 AM to 5 AM. Today the regulars' days start at 2 PM, the clerks only work and go home, Ray and Dell have no
home, and the crowd is picked at random each time. Kevin's rule is that nobody in town is left out. How, as Claude's proposal:

- **Regulars (6):** timetables cover all 24 hours: up, breakfast, a morning out, the afternoon and evening they have, home, bed.
  Their afternoon and evening places stay, so what players have learned still holds.
- **Clerks (7 in shops):** they get up, walk to work, take one short meal break and go home after closing. Shop hours don't
  change, and a shop stays usable while its clerk is on a break.
- **Ray and Dell Hollis:** they live in house 09 and go home to sleep in the small hours. The player is never stuck: the pumps
  always work and can be paid for, and Dell stays at the garage while the keeper's car is damaged.
- **The crowd (13 looks):** a fixed cast instead of random copies. Each has one home, the same every day, an hour to get up and to
  go to bed, and errands in between. Nobody is out twice at once. They stay nameless ("E: say hi").
- **Enough houses:** ten houses for 28 people, so the crowd's cast live as families with the people in the table below. A
  front room shows at most two or three at once; anyone else at home is upstairs, behind a lit window. No new houses are built.
- A check goes through everyone: a home that exists, all 24 hours covered, time allowed for every walk, some sleep, and nobody
  in a shut shop.

## Who lives where (named people, as the timetables already have it)

| House | People |
|---|---|
| 01 | Bram |
| 02 | Pip and Walt (both Pruitts) |
| 03 | Agnes |
| 04 | Gus |
| 06 | Rosie |
| 08 | Otto |
| 12 | Hazel and June |
| 14 | Mara and Dot |
| 15 | Elias and Theo |
| 09 | Ray and Dell (both Hollises) |

The crowd's cast are added to these houses in the routines PR.

## Non-goals

- The keeper going inside, knocking or being invited in. The rooms are real ones, so this can come later.
- Walking upstairs, bathrooms, whole floor plans. Only the front room is modelled.
- New named people, new houses, or saved changes to a home.

## Anti-goals (a failure even if it works)

- An empty lit room where the timetable says someone is home, or a person seen popping into a room.
- Hands, chairs or beds clipping through people when seen through the glass.
- Ten rooms slowing the street down.
- Feeling like spying: no undressing, and bedtime happens out of sight.

## Approaches

- **A. Real front rooms behind real glass (proposed).** Hollow out the ground-floor front of each home, put in clear panes and
  furnish it from a few shared layouts. People are the same bodies as on the street. Most work, and the only one where you see
  them really live there; it also leaves the way open for walk-in homes.
- **B. Moving silhouettes on lit curtains.** Very cheap and cosy, but you never see who it is or what they do. Kept as the
  look for upstairs windows and side windows.
- **C. A painted-room shader behind the glass.** Cheap depth, but no people in it.

## How it fits the code

- **Models:** `bld()` in `blender/town_map.py` builds every house from one solid `Core` box. Homes get a hollow front room, clear
  front panes and a hinged door in its own node, as the walk-in shops have. Colliders and the town navmesh are rebaked.
- **Rooms:** three layouts (hearth and armchairs, kitchen table, reading corner) in different colours, made in Blender from the
  inn's and shops' furniture where it fits, fitted to houses 6.5-8 m wide.
- **People:** a `home` list per person in `data/town_folk.gd` (`[hour, spot, activity]`), worked out from the clock like the rest
  of the timetable, so nothing is simulated while you are away. `TownLife` keeps a body for someone at home only while the
  keeper is near enough to see in; they count toward the same limit on bodies as everyone else.
- **Poses:** PR 2's knitting, cup and reading props are reused, plus sitting and standing at a stove.
- **Lights:** one lamp and a small fire glow per room, lit only when someone is home and the keeper is near. Farther off, the
  panes simply glow as they do now.

## Order of work (after "aware and busy" PR 2, whose props and poses it needs)

1. **One home, finished:** Hazel and June's house 12 by the square. Door, room, routine, bedtime. Kevin looks before the rest.
2. **A home and a full day for everyone:** the timetables above, after the regulars' chat PR, since both work on the timetables.
3. **All ten homes:** the other layouts, and everyone's routine seen indoors.
4. **Polish:** silhouettes upstairs, smoke from the chimney while someone is home, sharing a table.

## Checks

- The town check grows: the door opens for someone coming home, the right person is in the right room at a given hour, the lamp
  and upstairs window follow bedtime, and no body appears in a room the keeper can see into.
- Frame time on the lanes before and after, measured on its own. Close-up shots through every window, day and night.

## Builder's calls (Claude's, not Kevin's; correct any)

- House 12 goes first because it is on the square, where the player passes most.
- Curtains are open while someone is up and closed at bedtime.
- Christian owns the town, its models included, so he should agree before the house generator changes.
