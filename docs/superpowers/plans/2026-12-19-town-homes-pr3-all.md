# Town homes, PR 3: all ten homes — plan

Spec: `docs/superpowers/specs/2026-12-19-town-homes-design.md`, step 3. Built inline, on #275 to #279 combined.

**Goal:** every house is a home, seen through real windows, with its household's own routine from the timetables.

**Decisions**
- One source for hours: `data/town_folk.gd`. `data/town_homes.gd` holds only seats, what is held there, layouts and colours.
  Hazel's bed moved to 1:30 AM so she is still up when June gets in.
- Generator (`town_map.py`): every house is `home=True`. Windows and the inner door are placed from the width
  (`wx = min(2.4, w/2 - 1.15)`, inner door at `w/2 - 1.4`); a one-storey home has a back side window as its bedroom's.
  The layout records each home's porch.
- Layouts: `hearth`, `table`, `reading`, each with seats `left` and `right`, authored for house 12's width; anything more
  than 1.2 m off the middle keeps its distance from the side wall in a narrower house. Wall, fabric and curtain colours per house.
- Seats are data (place, facing, height). No measurement comes from the current bodies (new ones are coming).
- Curtains close while everyone at home is asleep. Upstairs (or side) window: after bedtime, and while one of the crowd's
  cast is home and awake.
- A person at the doorstep walks the town navmesh to the front of their door, then up any porch.
- Snow: each home's room is a box no flake is drawn in.

**Tasks**
1. Curtains, picture (`Decor.paint_landscape`), snow: `town_home.gd`, `snowfall.gd`, `snowfall.gdshader`.
2. Generator for all ten, rebuild with Blender, compare the other buildings, rebake.
3. Layouts and people; `check_town_home.gd` over all ten homes.
4. Checks, frame time (main, square, two lanes; day and night), shots, README, status, PR.

**Review focus:** someone appearing in a watched room; porch houses' way in and out; narrow houses' furniture against walls;
a clock jump past bedtime.
