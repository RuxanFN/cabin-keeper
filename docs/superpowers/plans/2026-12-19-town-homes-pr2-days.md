# Town homes PR 2: a home and a full day for everyone

Spec: `docs/superpowers/specs/2026-12-19-town-homes-design.md`, "Everyone has a home and a whole day".

1. **Check first:** `CheckTownLife.homes`: home, a day from 5 AM with "up", "breakfast" and "bed", one break per shop clerk, a cast
   home and hours for every crowd look, Dell at the garage while the car is damaged. Plus: a shop sells during a break, and
   no crowd member out twice.
2. **Data** (`town_folk.gd`): whole days for regulars and clerks, `CAST` for the crowd, Dell's damage override.
3. **Walks** (`town_life.gd`): walk hours use the departure hour (100 s a game hour by day, 38 at night); walks to and from a
   clerk's spot go to the shop door.
4. **Clerks** (`town_clerk.gd`): at the counter only when the timetable says so.
5. **Crowd** (`town_crowd.gd`): cast members, from and to their own home; a mate is a housemate.
6. **Homes for the rooms PR:** `TownLife.at_home(hour)`; windows lit while someone there is awake.
