# Ski hill, part 3: life and money

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Skiers use the hill, a lift keeper sells tickets, ticket money comes in each morning, skiers stay at the inn, and slope lamps open the hill at night.

**Architecture:** The rules about money, hours and guests are small static functions on `SkiHill`, so the check can call them without a scene. The people are a new `SkiPeople` (extends `FairPeople`, which already builds bodies on a thread, brings them in near the player and lets you talk to them). The lamps are built with the hill and shown once bought.

**Tech stack:** Godot 4.7.2 (GDScript), Blender 5.3 scripts (`cabin-keeper/blender/build_skihill.py`, `sculpt_guests.py`).

**Spec:** [[2026-12-28-ski-hill-design]]. Before this: [[2026-12-28-ski-hill-1-lift]], [[2026-12-29-ski-hill-2-skiing]].

## Global constraints
- The inn stays the main living. Nothing is lost by staying away.
- Tickets: 4 to 6 coins each morning once the run has been skied, 6 to 8 once lit, none after a blizzard. Shown as a line in the morning's news.
- Lamps: 80 coins, once.
- Hours: 7 AM to 8 PM, to midnight once lit. Closed in a blizzard.
- Four to six skiers by day, two or three on lit nights. They keep out of the player's way.
- Skier guest: about one evening in three. Tips 20% more if you got three stars that day.
- Trophy: three stars on a run skied in the dark, once.
- Clay look, lettering painted flat, no modern signs, no Christmas look. New sounds only from Codex's Sound generator.
- Older saves (no `lamps` key, or no `ski` entry at all) must load and play.

## Review focus
1. The lift closes while a skier is riding or halfway down: they finish, then go; nobody hangs in the air or vanishes in view.
2. The player takes a chair a skier wants, or stands or skis in a skier's path: the skier takes another chair, or goes round.
3. A blizzard, a new winter or a loaded save while people are out: no error, nobody left behind.
4. Buying the lamps with too few coins, or twice.
5. A run that starts before dark and ends after it: night counts from the start of the run.

## Tasks

### Task 1: Money, hours and guests (rules only)
**Files:** modify `ski_hill.gd`, `ski_run.gd`, `morning_tally.gd`, `guests.gd` and where a night's guests are picked; test in `check_ski.gd`.

**Produces:**
- `SkiHill.lit() -> bool`, `SkiHill.opened() -> bool` (the run was skied once)
- `SkiHill.open_at(hour: float, event: String) -> bool` (now also until 24 when lit)
- `SkiHill.tickets(event: String) -> int`: pays and returns the morning's coins
- `SkiHill.buy_lamps() -> bool`
- `Guests.skier_guest() -> Dictionary`: `generic_guest()` with role, look, hello lines, `skier = true`
- `SkiRun.win(n, t, dark := false)`: adds the prize `trophy`

- [ ] Write `_life_rules` in `check_ski.gd`: shut at 21:00 unlit and open lit, shut at 0:30 either way, shut in a blizzard either way; `tickets` is 0 before opening, 4..6 opened, 6..8 lit, 0 after a blizzard, over 200 draws; lamps refused at 79 coins, bought at 80, refused the second time with no coins taken; trophy only with three stars in the dark, once; a skier guest's tip is 1.2 times (rounded) with three stars today and the plain tip otherwise; between 25% and 42% of 600 evenings bring a skier once opened, none before.
- [ ] Run `ski.sh rules ski 30`. Expected: fails on the missing functions.
- [ ] Implement, run again. Expected: `CHECK OK (only ski)`.
- [ ] Commit.

### Task 2: Models
**Files:** `build_skihill.py` (new part `lamps`: `SlopeLamp`, `Trophy`), `sculpt_guests.py` (the lift keeper), `road_models.gd`, `inn_dress.gd` (the trophy, group `ski_poster`), `tripo_faces.gd`.

- [ ] Slope lamp: a weathered timber post with a tin shade, in the style of the lot's lamp posts. Trophy: a small old silver cup on a wood base.
- [ ] The lift keeper: a new body by the mine folk's method, one mesh, about 7k triangles.
- [ ] Bake, import, and look at each from close up before going on.
- [ ] Commit.

### Task 3: Slope lamps
**Files:** `ski_hill.gd`, `check_ski.gd`.

- [ ] Test `_lamps`: hidden and dark before buying; after, one on each side by turns about every 22 m along `SkiRun.along`, all outside `SkiRun.reach`, feet on the snow within 0.1 m, lit at 21:00 and dark at noon.
- [ ] Build them in `_top`'s manner. At most four real lights near the camera; the rest only glow.
- [ ] Run, commit.

### Task 4: The people
**Files:** create `ski_people.gd`; modify `ski_hill.gd` (owns it), `ski_lift.gd`; test in `check_ski.gd`.

**Produces:**
- `SkiPeople.wanted(hour, event) -> int`: skiers that should be out (5 by day, 3 on lit nights, 0 shut)
- `SkiLift.free_chair(at_s: float) -> int`, `SkiLift.take(i: int, on: bool)`; the player's own chair and a taken one are never free
- each skier is `{state: "wait" | "ride" | "ski" | "rest", ...}`

- [ ] Test `_people`: with the hill open, all come; stepping 6 minutes, each goes wait, ride, ski, rest at least once; feet or skis are never over 0.12 m off the snow except on a chair or a jump; no two bodies within 0.6 m; nobody outside the fences; a player standing on the run is never closer than 1.2 m to a moving skier; the lift shutting mid-ride empties the hill with nobody left on a chair; `reset()` mid-ride leaves no body behind.
- [ ] Build: riding sits the body on the chair as `FairPeople._sit` does, skis hanging; skiing follows `SkiRun.along(l, off)` in wide turns beside the jumps, with knees, lean and poles; resting is by the fire, skis in the rack.
- [ ] The lift keeper stands in the booth's window. Talking gives lines, then the lamps offer (E, 80 coins) once the hill is opened.
- [ ] Run, commit.

### Task 5: Look, wording, notes
**Files:** `tools/qa_ski.gd`, `godot/README.md`, `docs/Notes/Wish list.md`, the design's status.

- [ ] Film each skier move frame by frame from the side and front; pictures at eye level by day, at night and in fog: booth, fire, chair, slope with lamps, trophy in the inn.
- [ ] Frame cost on the slope with everyone out, compared with the hill empty.
- [ ] Fix what the pictures show. Update the notes; take the item off the wish list.
- [ ] Full checks (ski, plain, inn, road, title, wardrobe, photo, audio), one fresh review, pull request.
