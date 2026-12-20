# Town people, aware and busy: PR 1 (reactions) Implementation Plan

> **For agentic workers:** built inline, task by task (superpowers:executing-plans). Steps use checkbox syntax.

**Goal:** Town people react to the keeper's horn, car and storms.

**Architecture:** `TownReact` (one per `TownLife`) reads the car each physics frame and answers two questions per body: wait at
the kerb, or step out of the car's way. Looks, words, flinches and waves are fields on the body's `TownIdle` dictionary, played
by `TownIdle.tick`. Timetables are untouched; a held regular is marked `late`, which already makes them catch up.

**Tech Stack:** Godot 4.7.2, GDScript.

**Spec:** `docs/superpowers/specs/2026-12-19-town-aware-busy-design.md`

## Global Constraints

- Horn heard within 25 m, words and flinches within 10 m, 2-3 s looks, no words if honked at again within 20 s.
- A car under 1 m/s never holds anyone. Kerb wait: the car reaches the crossing within 4 s.
- Storm: `Fire.storm()` at 0.65 or more. Crowd 1.25x pace, half as many out, no benches or bridge rail.
- Godot only; two checks per change (`-- --inn --check`, `-- --check`).

## Review Focus

- A car parked by a crossing: walkers still cross. (Task 1 check)
- Leaning on the horn: nobody repeats words. (Task 1 check)
- Someone already on the asphalt when the car comes: out of its line before it arrives. (Task 1 check)
- The town hidden or the keeper up at the inn when the horn sounds: nothing happens, no error.
- A regular held at a kerb: late, then level again (existing catch-up).

### Task 1: Reactions

**Files:** create `godot/scripts/town_react.gd`, `godot/scripts/check_town_react.gd`; modify `town_life.gd`, `town_crowd.gd`,
`town_idle.gd`, `car_trip.gd` (`honk`), `world.gd` (runs the check after the crowd's).

**Interfaces:** `TownReact.look()`, `.kerb(b, st, dt) -> bool`, `.dodge(b, st, dt) -> int` (0 no, 1 stepping aside, 2 just done),
`.car`; `TownLife.react`, `TownLife.honked(at: Vector3)`, `TownLife.stormy() -> bool`; `TownCrowd.wanted(hour) -> int`;
`CheckTownReact.run(life, player)`.

- [x] Write `CheckTownReact.run`: head turns within 1.5 s of a honk 8 m off, not for one 40 m off; ten repeat honks say nothing;
  a walker waits for an 8 m/s car and crosses after; a parked car holds nobody; someone in the car's line is at least 1.6 m off
  it as it passes; a blizzard halves the crowd and drops benches and the rail.
- [x] Run `godot_console --headless --path godot -- --inn --check`; it fails.
- [x] Build it; run both checks; they exit 0.
- [x] Notes in `godot/README.md` and `TOWN_LIFE_STATUS.md`; commit; PR.
