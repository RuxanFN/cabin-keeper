# Parity playtest: 1.0 next to 2.0 (port PR 23)

## How the shots are made
- 1.0: a scratch Electron build that keeps `window.__CK` (`build-app.js` strips it; copy the desktop folder, delete the `__CK` strip lines, run it,
  launch `electron <desktop> --remote-debugging-port=9333 --user-data-dir=<fresh dir> ` so the real save is never touched), then
  `node godot/tools/parity_ref.mjs <dir>` renders `tools/parity_views.json` at 1280x720 (free camera, fov 68, night 1, fire 70, hour held, tutorial off).
- 2.0: `tools/parity.sh <tag> [views]` renders the same views (`-- --inn --parity`, scratch save, mittens hidden) and builds side-by-side sheets
  (1.0 left, 2.0 right) in `screenshots/parity/pair_<tag>/`. `pair10` = first run, `pair_b` = after the film pass, `pair_d` = after the lighting pass.

## Views and differences (most visible first)
| # | View | Difference | State |
|---|------|-----------|-------|
| 1 | every view | No film pass: 2.0 flat, bright, clean. 1.0 has grain, vignette, amber shadows, cold tint, black lift | fixed: `film.gd` + `film.gdshader` |
| 2 | every view | Tonemap: 2.0 was Filmic at exposure 1; 1.0 is ACES at 0.9 | fixed: both scenes ACES 0.9 |
| 3 | yard, porch, pines (night) | Moonlit snow far brighter than 1.0, hard blue shadows | mostly fixed: `MOON_K` 1.5 to 0.5, `AMBIENT_K` .9 to .6. 2.0 is still a touch brighter on the open yard |
| 4 | table, loft, door | Windows frozen white at 10 PM (1.0 starts clear, frosts only on cold nights) | fixed: `sky.gd` `_frost_step` follows 1.0's `frostTarget`/`updateFrost` |
| 5 | yard dusk and midnight | Fence round the yard missing | fixed: `yard_fence.gd` (no colliders; gate leaf stands open) |
| 6 | all | HUD is the spike HUD (key hints, coins). 1.0: Night/clock/weather/coins, Fire/Cabin/You bars, hotbar tile, J/B/H keys | open, HUD session (BUGS.md B) |
| 7 | table | Candle on the table is not lit (1.0 has a lit candle with a light pool) | open, log for owner (candle mechanic) |
| 8 | porch | Snowman by the path missing (1.0 `Item_snowman`, (3.85, 7.5)) | open |
| 9 | porch | Warm light pool from windows/porch lamp on the snow weaker than 1.0 | open |
| 10 | yard | Stars a bit larger and more numerous than 1.0; dusk sky more purple | open, small |
| 11 | loft, bed | Bed quilt was stiff separate blocks; 1.0 hides them and drapes a flat-shaded quilt with puffed pillows | fixed: `bed_quilt.gd` |
| 12 | table | Curtain on the left window sticks far out (BUGS.md A) | open |
| 13 | yard | 2.0 has a driveway and the car in the yard (the 2.0 story), 1.0 has neither | by design |
| 14 | hearth | Fire/pot/kettle/basket match; 2.0 shows extra decor (candles, garland) only on a save that bought it | by design |
| - | snow indoors | `snowfall.gdshader` uses 1.0's cabin box exactly (x +-4.5, z -3.7..3.5, y<4.6); no flakes seen indoors in any view | could not reproduce; recheck with the door open |
| - | wall clock | Hands use 1.0's formula; the clock reads right at 10 PM and midnight in the shots | could not reproduce; verify at other hours |

## Rule differences for the owner
- Candle on the dining table starts unlit in 2.0.
- Gate leaf does not swing and the fence has no colliders (1.0 blocks the keeper at the fence).

## More differences found later
- Bed view: Christmas tree lights now glow (static, 1.0 pulses them); a pale slab lies on the floor by the tree (not in 1.0). Interior firelight and lamp pooling is weaker than 1.0 (flatter). Open.

## Pass 2 (after the stack-7 merge, sheets in `screenshots/parity/pair_r`), worst first
1. Hearth fire drawn as soft blobs, no logs or coals: **fixed** (`flame.gdshader`, nine teardrop shells like 1.0's `tongues`; three charred logs and the coal bed; `pair_t/hearth.png`).
2. Night outdoors and indoors too bright and flat next to 1.0: **fixed** (moon 0.36, ambient 0.45, room fill 0.2; `pair_u`, `pair_v`). The dusk sky is still lighter and more purple than 1.0, and 1.0 has a denser fog haze at dusk.
3. Yard snowman missing: **fixed** (`Item_snowman` at 3.85, 7.5, yaw -2.75; `pair_w/porch.png`).
4. Table candle is not lit in 2.0 (1.0 lights `tableFlame` when the table is set): rule difference, owner's call. Candle light pool on the table goes with it.
5. Still open: porch and window light pooling on the snow is weaker; porch string lights do not pulse like 1.0's (`cabinBulbs`, `treeBulbs`); tree lights do not pulse; the chimney bricks are a little pinker than 1.0.
6. Parity-view only, not a game bug: "E: drive" prompt and the wagon and rug/cat appear in 2.0 frames because the 2.0 scene has them (the road car, the default rug) and 1.0 does not at those spots.
