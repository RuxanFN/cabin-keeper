# Town people: aware and busy (2.0)

Date: 2026-12-19. Asked for by Kevin ("we NEED to improve npc ai", town people first, direction "aware and busy").
Godot 2.0 only (`godot/`). Builds on `2026-12-12-town-life-design.md` and PR #252. Status: approved by Kevin, 2026-12-19.

## Intent

The town's people walk well (sidewalks, steering, idle routines) but lack purpose and awareness. Their activities are mostly
labels ("fishing" is sitting on a bench), they notice the keeper only on foot, and the named regulars ignore each other. The
street should feel alive within seconds of arriving.

## Goals

1. **They notice you, your car and the weather.**
   - *Horn:* people within 25 m turn their heads to the car for 2-3 s; a few within 10 m jump a little or say a word
     ("Oh!", "Easy there."). Someone who has met you waves instead. Honking again within 20 s gets a look and no words.
   - *Car:* nobody starts across the road while the car is coming (it would reach the crossing within about 4 s); they wait at
     the kerb. Anyone standing in the road near its path steps back to walkable ground. Someone already halfway over finishes.
   - *Storm (`Fire.storm()` at 0.65 or more: windy nights, blizzards and the roughest late nights):* people on foot hunch into the wind; the crowd walks about 25%
     faster, skips benches and the bridge rail, and fewer set out. Regulars keep to their timetables, hunched.
2. **They really do things, with things in their hands.**
   - Elias fishes off the dock with a rod, and now and then lifts it to check the line.
   - Hazel knits on her bench.
   - Coffee, cocoa and supper: a cup in hand, with a sip now and then.
   - Crowd walkers who went into a shop come out with a bag and carry it home.
3. **Regulars meet.** Two regulars who pass within 3 m stop for 8-12 s and swap two to four lines about each other's lives,
   at most once per pair per night. Regulars on neighbouring benches chat without getting up.

## Non-goals

- Varied days, friendships, reply choices, remembering what you said or bought (direction B, later).
- Needs-driven or free-roaming AI. The timetable still decides where a regular is.
- Getting hurt by the car, or any penalty for driving badly. New regulars, new places, voices, anything saved.
- Inn guests and road people.

## Anti-goals (a failure even if it works)

- A regular who can no longer be found where their timetable says.
- The whole street reacting in unison: each person gets their own small random delay.
- Hands through cups, rods through coats, bags through legs, props floating.
- Anyone frozen at a kerb for good because the car is parked by a crossing.
- A frame hitch on arrival, which earlier work removed.

## Approaches

- **A. A reaction layer over the current code (proposed).** `TownIdle` already poses a body each frame for both regulars and
  crowd. Reactions and activities become more of its routines, fed by one small "what just happened" check in `TownLife`. Least
  code, timetables untouched. Limit: one reaction at a time per person.
- **B. A chooser or behaviour tree per person.** More varied, but it replaces working walking and timetable code, and people
  would stop being predictable.
- **C. Scripted street scenes.** Good-looking, but they repeat, and they ignore what the player does.

## How it fits the code

- **Reactions:** `TownLife` finds the car by its `player_car` group and reads its speed, its heading and the horn
  (`CarTrip.honks`, `CarTrip.horn`). `TownIdle.tick` gets a look-at target other than the keeper, with the current glance as the
  default. Order when several apply: being talked to, then the car, then the horn, then the keeper's glance.
- **Kerbs:** `data/town_crossings.json` already lists the crossings. Waiting sits beside the existing "keeper is in the way"
  pause in `town_life.gd` and `town_crowd.gd`. A parked or very slow car (under 1 m/s) never holds anyone.
- **No collision:** townspeople have no physics body, so today the car drives straight through them. Stepping back and waiting at
  kerbs is the fix; a driver who chases someone onto a sidewalk can still pass through them. Making them solid is left out: a
  body stopping the car dead feels worse than a miss.
- **Lateness:** a regular held up by a kerb or a chat is marked `late`, so the existing 1.3x catch-up brings them back.
- **Props:** hung on the hand through the same holder idea as `Guest.attach_carry`. `Item_mug` exists and is reused, and so are
  the needles and yarn of `Carry_basket` if they hold up close. New, in Blender: an ice-fishing rod, a piece of knitting on
  needles, and a paper shopping bag. A prop is put away before its owner stands up and walks, except cups and bags.
- **Meetings:** the crowd's chat routine (talk, listen, laugh) is reused. Lines are a small table keyed by pair, shown with
  `TownIdle.say`, with a general set for pairs that have none. Talking to the keeper ends a meeting at once.

## Order of work (one PR each, playable after each)

1. **Reactions:** horn, car and kerbs, storm. No new models.
2. **Activities and props:** rod, knitting, cups, shopping bags. Blender work and close-up shots.
3. **Meetings:** regulars stopping for each other, and neighbouring benches.

## Checks

- Each PR extends `check_town_life.gd`, written to fail first. PR 1: heads turn after a honk, nobody steps off the kerb ahead
  of a moving car, a parked car holds nobody, storm pace. PR 2: the right prop for each activity, and none left behind. PR 3: a
  meeting starts, ends and is not repeated that night, and both regulars are level with their timetables again.
- Two runs per change: `-- --inn --check` and `-- --check`. Close-up screenshots of every new pose and prop from two sides.

## Builder's calls (Claude's, not Kevin's; correct any)

- The distances, times and the storm threshold above are starting values, to be tuned by playing.
- One or two timetable hours may shift slightly so regulars cross paths more often.
- Christian owns the town, so he reviews the PRs unless Kevin says otherwise.
