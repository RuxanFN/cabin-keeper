# Living snow 3: snow builds up on things

Status: **built, 2026-12-26.** Design: [[2026-12-26-living-snow-design]], part 3. Before it: [[2026-12-26-living-snow-2-melt]].

Branch `claude/living-snow-3-buildup`, cut from `claude/living-snow-2-melt` (pull request 439), which is cut from `claude/snow-overhaul-ideas-c69e0c` (pull request 437). If those are merged by then, merge `main` into this branch first.

## What is there now

- The inn has **no porch rail**, so that cap from the design falls away.
- The woodpile's rack already carries snow: `Inn/Model/Item_woodrack/RackSnow`, a mesh of its own. It can grow like the roof does and needs no new model.
- The bonfire's three seats (`PitSeat0..2` in `Prop_firepit`, props.gltf) are bare but for one small patch each (`PitSeatSnow`, top at 0.447 m). The sawn top is at 0.42 to 0.43 m, about 0.2 m in radius. Seat centres from the bonfire: (-0.75, -1.3), (-0.75, 1.3), (1.5, 0). **This is the only new Blender cap needed.** No code that sits anyone on them turned up in a quick search; look again before capping them.
- `Winter.refresh()` grows copies of the roof, porch roof, ice and fence snow, but only from night 2 (`k > 0`), and its check expects none on night 1.
- The window snow (`WinSnow*`) is scaled by `Winter.refresh()`, not grown.
- `CarBrush.map` (80 x 184 cells, 1 deep, 0 swept) goes back to 1 only on a new night. `car_snow.gdshader` cuts the snow away under about 0.42, raggedly.

## As built

- The night's snow comes straight off the clock: `Winter.fallen()` is `time / NIGHT_LEN` times the weather's rate. Nothing is stored, so there is no `set_heap`; the picture tool sets the clock.
- One material of Winter's own carries `heap`, not a shader global: other snow in the game is untouched.
- Heights by the end of a snowy night: roofs 0.10 m, woodpile 0.07, fence 0.03, windows' snow 70% taller. The first guesses hardly showed.
- The fence's snow rounds off as it grows: raised whole, the posts wore square boxes. It also has the shared snow look now.

## The plan it was built from (Claude's proposals)

- [x] **1. The night's snow.** `Winter.heap`, 0 to 1, back to 0 on a new night. It follows `GameState.n.time`, so it stops when the clock does. Rate by weather: `blizzard` 1.6, usual 1, `wind`/`drift` 0.7, `outage` 0.3, `clear`/`coldsnap`/`calm`/`fog` 0.15 (1 fills it in one night of 360 s). Add `set_heap(v)`: the picture tool calls it.
- [x] **2. Raise it in the shader.** `_grow` also stores in `CUSTOM0` how far each vertex rises by the end of the night, in metres (reuse the direction from `deeper`). New global `snow_heap`; mode 0 in `snow.gdshader` adds `CUSTOM0.xyz * snow_heap`. Grow the snow on night 1 too and change the check. Add `extra_cull_margin`. First guess: roof and porch 0.06 m, fence 0.025, rack 0.05. Sills: scale the `WinSnow*` nodes a little each second.
- [x] **3. Seat caps.** A script in `cabin-keeper/blender/`, material `OutSnow`: one soft cap, turned differently on each seat, from a dusting to about 7 cm. They should shrink as `Bonfire.melt` rises.
- [x] **4. The car.** `CarBrush` fills its map again at the same weather rate while the car is parked, a few rows a frame, uploading the texture once per pass.
- [x] **5. Check, pictures, notes.** In `--inn --check`: the heap rises in a blizzard, hardly on a clear night, and resets; a swept car whitens again. Pictures at noon and 11 PM, with a hunt for anything floating or poking through (string lights, icicles, window heads, chimney gap). `--perf-spots`: at most 0.3 ms more in the yard. README note, spec status, pull request on top of 439.

## Tools

`godot --path godot --audio-driver Dummy -- --inn --snow-heap <dir> [--night <n>]` (`tools/snow_heap_shots.gd`) saves eleven views and the half-swept car as the night starts, at 40% and at its end.
