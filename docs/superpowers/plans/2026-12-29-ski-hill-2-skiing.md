# Ski hill, part 2: skiing

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Status:** Kevin said "start part 2" on 2026-12-29. **Spec:** [[2026-12-28-ski-hill-design]], "Skiing", "What you earn" and "Saving". Part 1: [[2026-12-28-ski-hill-1-lift]]. Part 3 (life and money) gets its own plan.

**Goal:** you get off the lift, put on skis at the gate and ski down to the lodge, for stars, coins, best times and three prizes.

**Architecture:** `SkiRun` (`ski_run.gd`), a child of `SkiHill`, owns the gates, the jumps, the ride and what it pays. `HudSled` keeps the board, the paper map, the splits and the result card for both runs; `HudSki` only overrides what differs. Prizes live in `book()`, and the places that show them (inn wall, wardrobe, gate) read it.

**Tech stack:** Godot 4.7.2, GDScript; Steam Blender 5.3 scripts on `fair_kit.py`'s `Kit`; the keeper's hats by `godot/tools/tripo/conv.sh`.

## Global constraints
- One run along `SkiLine.run`, about 175 m, about 30 s. Eight pairs of gates, three small jumps. Never a crash, a fall or a fail.
- Left and right steer, back brakes, forward tucks for speed. Works with a controller, since all of it reads the walk actions.
- Stars: one for getting down, one for the par time, one for every gate. 3 coins for each star the first time it is earned that day, 9 a day at most.
- Prizes, once each: first run, a poster in the inn; three stars, your own painted skis; par beaten by 3 s, a ski hat in the wardrobe. The night trophy waits for part 3's lamps.
- Saved in `g.ski`; saves from part 1 need no migration (`.get` with a default).
- Clay look, flat painted lettering, no Christmas look, every model from Blender at final quality. UI is `PixelUi` and Silkscreen. New sounds only from Codex's Sound generator.
- Tests are muted and never touch the real save. One of our Godots at a time. Never commit to `main`.

## Review focus
1. Something else stands the keeper up mid-run (sleep, taxi, Unstuck): hands, camera and HUD come back. (Task 2)
2. The keeper stops halfway and gets off: they stand on the snow, inside the fences, and can walk on. (Task 2)
3. A new winter or another save loaded while skiing. (Task 2)
4. The day turns over between two runs, or the same three stars are earned twice in a day: paid by the day, never twice. (Task 3)
5. Steering hard into a fence, or across the hill until nearly stopped: always a way on. (Task 2)

## Files
| File | Job |
|---|---|
| `godot/scripts/ski_run.gd` (new) | `SkiRun`: gates, jumps, ride, stars, pay, prizes |
| `godot/scripts/hud_ski.gd` (new) | `HudSki extends HudSled` |
| `godot/scripts/hud_sled.gd`, `sled_run.gd` | what differs between the runs becomes methods to override; shared snow spray |
| `godot/scripts/ski_hill.gd`, `check_ski.gd`, `road_models.gd` | hooks and checks |
| `cabin-keeper/blender/build_skihill.py` | `clay_ski_run.glb` |
| `godot/tools/tripo/keeper_kit.py`, `dye_masks.py`, `wardrobe.gd` | the ski hat, for both keepers |
| `godot/scripts/inn_dress.gd` | the poster |
| `godot/tools/bake_ski_map.py` (new), `qa_ski.gd` | the HUD's map; pictures |

---

### Task 1: The models
**Produces** `clay_ski_run.glb`, fronts at Godot +Z, origins at the foot unless said: `SkiLent`, `SkiOwn` (one ski, origin under the boot, tip to +Z), `PoleLent`, `PoleOwn` (origin at the grip's top, shaft down), `GateRed`, `GateBlue` (one bamboo pole with a cloth flag), `Kicker` (a packed snow ramp 3.6 m wide and 3.2 m long, its lip at the downhill end), `FinishArch` (two posts 9 m apart and a painted FINISH banner), `LentRack` (a rack with the lent pairs, for the gate), `Poster` (framed, 0.62 x 0.86 m, back at z 0).

- [ ] **1.** Model each piece in Blender, look at it from several sides and at play size, fix, keep the script.
- [ ] **2.** Build, run `bash godot/tools/tripo/vram.sh`, add `run` to `RoadModels.SKI`. Commit.

### Task 2: The ride
**Interfaces:** `SkiRun.build(lib: Node, high: Callable, hill: SkiHill)`, off the tree; `open()` in it; `begin(p)`, `get_off()`, `again(p)`, `riding() -> bool`, `auto: float` (INF: the keys) and `tuck: bool` for the check, `steer() -> float`, `s`, `x`, `v`, `time`, `done`, `passed: Dictionary`, `hops`, `stars`. `static length() -> float`, `GATES: Array` of [m along, m right of the middle], `JUMPS: Array` of the same.

- [ ] **1. Failing check** `_run_line(road)`: the run is 165 to 190 m long and falls all the way to its last 25 m; 8 gates and 3 jumps lie in order, inside the lane, over 6 m apart, and no jump lies under the cable; no tower, tree or prop stands within 6.5 m of the middle.
- [ ] **2. Failing check** `_ski(road, player)`: E at the gate does nothing before the lift runs and puts the skis on after; the scripted skier gets down past all 8 gates and 3 jumps in 20 to 40 s; with nobody steering they still get down; holding one way into the fence, each side, they get down, are never over 7.6 m from the middle, and never under or over 0.1 m off the snow except in the air; braking stops them, and getting off there leaves them standing on the snow inside the fence; stood up by something else, hands, HUD and camera come back; a new `book()` mid-run ends it cleanly.
- [ ] **3. The ride:** in the plane, not on rails: a place, the way the skis point and the way you slide, which follows the skis (`GRIP`), so a hard turn skids, sprays and costs speed. Speed comes from the slope along the way you slide. Skis turn at most 75 degrees off the run. With no steering they ease back to the fall line. Past 6 m from the middle the snow is soft and slow; at the fence you slide along it. Height is the ground's plus the jumps'; off a lip you fly, as on the sled.
- [ ] **4. The view:** standing eyes, a little lower in a tuck, ski tips and poles in sight, leaning into the turn by the head-bob setting. The skis press two tracks in the snow (`SnowTrails.press_tyre`'s way, narrower and smooth).
- [ ] **5.** Run `--road --check --only ski` and the sled's `--inn --check --only inn`. Commit.

### Task 3: Stars, coins, prizes and the HUD
**Interfaces:** `SkiRun.pay(stars: int) -> int` (coins added now), `SkiHill.book()` keys `runs_down`, `best`, `splits`, `paid` ([day, stars]), `won` (of `poster`, `skis`, `hat`).

- [ ] **1. Failing check** `_pay()`: 1 star pays 3, then 3 stars the same day pays 6 more, again pays 0, the next day pays 9; the first run wins `poster` once; three stars `skis`; par less 3 s `hat`, which puts `hat:ski` in `g.wardrobe` and shows it at home but never in the shop; all of it survives a save.
- [ ] **2. HudSled opened up:** `_many()`, `_par()`, `_best()`, `_tally()`, `_hints()`, `_more()`, `_extra()`, `_draw_map()` as methods; nothing the sled shows may change. `HudSki`: flags for bells, its own map, the coins earned and any prize on the card.
- [ ] **3. Prizes:** the poster on a free stretch of the inn's wall, shown when won; `SkiOwn` and `PoleOwn` in place of the lent ones; the hat for both keepers with its dye masks.
- [ ] **4.** Sounds from Codex's generator: skis carving, a ski landing, a gate passed. Commit.

### Task 4: Look, review, ship
- [ ] **1.** `qa_ski.gd`: the gate, each jump, a turn, the finish, the card, by day, dusk and in fog; look at every one and fix.
- [ ] **2.** README's ski entry, wish list, design's status. Full `--road --check`, `--inn --check`, `-- --check`; one fresh review; fixes with a failing check first.
- [ ] **3.** Push the branch and open a pull request on top of part 1's.
