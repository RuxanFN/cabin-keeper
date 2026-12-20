# Town people aware and busy, PR 3: meetings

Spec: `docs/superpowers/specs/2026-12-19-town-aware-busy-design.md`. Built inline.

## Who can meet (probe of the real walk times, 14:00-30:00, 3 m walking, 8 m between benches)

As the timetables stand, only Mara and Pip cross: on Main Street by the grocery about 4:30 PM, and again about 9:15 PM.
One shift adds a seated pair: Elias's evening sit moves from 22:00 on `bench_square_2` to 20:30 on `bench_square_1`,
so he is beside Hazel on `bench_square_3` from about 9:40 PM until she leaves at 10:30. Hazel's and June's home
entries do not change.

## Build
1. `check_town_meet.gd`, hooked in `world.gd` after the hold check; see it fail.
2. `town_meet.gd` (new): who may meet, the lines, holding the two, ending. Short hooks in `town_life.gd`
   (`meets.tick` once a physics frame, `meets.hold` per body after `dodge`/`kerb`, `meets.stop` in `talk`).
3. Elias's entry in `data/town_folk.gd`.
4. Two checks, close-up shots of both chats, README note, status table, PR.
