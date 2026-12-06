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

## Pass 3: the renderer made to do 1.0's maths (sheets: `pair_gfx_before` = main, `pair_gfx` = after)
The light values are no longer tuned by eye. `tools/render_calib.gd` renders known inputs and measures what Godot outputs, and these rules came out of it:
- **Tonemap.** three r160 ACESFilmic at exposure 0.9 equals Godot ACES at exposure 1.5/1.8 with white 16 (`NightSky.three_look`). The old Godot setting (0.9, white 1) was about 25% brighter, which was the root cause of the washed-out look.
- **Light units.** Godot energy = three intensity / pi (`NightSky.I2E`) for directional, omni and ambient light. Omni falloff matches three when `omni_range` = distance and `omni_attenuation` = decay. Every light in the port now uses 1.0's intensity, distance and decay with that conversion.
- **Ambient.** three's HemisphereLight is the sky shader's radiance pass (sky colour above, ground colour below, `uHemiTop`/`uHemiGround`), measured within 3%. Lambert diffuse is forced (`force_lambert_over_burley`), reflected light is off (1.0 has no envMap), and lights give the full specular (three's GGX).
- **Fire colour** is 1.0's `setHSL` taken in linear space, as r160 does it.
- **Fog** is 1.0's FogExp2, drawn by `shaders/fog.gdshader` on a full-screen quad (global `ck_fog`); the water shader fogs itself the same way. The sky stays clear like 1.0's dome.
- **Snow** gets 1.0's crust texture (mean about 0.85) and its own emissive, so it is no longer brighter than 1.0's.
- **Bloom** is UnrealBloomPass(.34, .55, .9), approximated with glow levels 2-6, intensity .34*.6, threshold .9.
- The rug is a story gift in 1.0 (`G.gifts.rug`), shown only once given; 2.0 now gates it the same way.
- The title screen now shows the real yard (chopping block, fence, forest, props, drifts, porch snow, snowfall, chimney smoke) at 9:30 PM.

Mean colour over the frame (1.0 / before / after): porch 46,34,43 / 58,50,67 / 47,36,46; pines 14,19,34 / 19,27,50 / 14,18,33; yard dusk 37,37,61 / 67,57,91 / 41,35,65; midnight 17,19,33 / 23,29,52 / 19,19,33; pond 43,40,54 / 69,66,90 / 43,43,58; hearth 86,46,16 / 146,70,36 / 100,54,18; loft 58,23,9 / 96,30,14 / 68,27,9; bed 74,35,14 / 85,32,16 / 79,36,13. The fire flickers, so indoor frames vary by up to 20% from shot to shot.

Still open: the candle flame has no halo like 1.0's; string and tree bulbs do not pulse; chimney smoke is a little whiter; the dock lantern's glint on the ice is a little weaker. Layout differences (the road car in the yard, the big foreground pine in the yard views) are scene content, not lighting.
## UI pass (`claude/godot-ui-parity-33aed4`): every 2.0 screen next to 1.0
Pairs are in `screenshots/parity/ui/pairs/` (JPEGs; `ref/` and `new/` are not committed, make them with the commands below) (1.0 on the left, 2.0 on the right, 1280x720). Make them again with `node tools/ui_ref.mjs screenshots/parity/ui/ref` (1.0 in headless Chrome, scratch profile, muted), `godot_console --path . --resolution 1280x720 --audio-driver Dummy -- --inn --ui-shots screenshots/parity/ui/new` (and `res://scenes/title.tscn -- --ui-shots ...new` for the title), then `python tools/ui_pair.py screenshots/parity/ui --all`. `ui_ref.mjs` also writes the 1.0 DOM metrics (`ref/*.json`) that the numbers were copied from.

Changed to match 1.0 (numbers from its CSS, shared ones in `UiStyle`):
- Title: the wash, column position, logo size, `MenuBtn` sizes and flame/underline, the primary button's halo and lip, and a real Settings view.
- Pause menu: `.gm` wash, kicker, title, primary Resume and quiet buttons; settings is now the tabbed `SettingsPanel` (Audio, Graphics, Controls with the key list and "Replay the tutorial") shared with the title.
- Morning ledger: rows with hairlines, stars and tips, the blue-edged forecast, the purse, "Visit the shop" (opens the store over the ledger).
- Shop: `.gm .shop` layout, centred amber headings with fading rules, item rows, `BuyBtn` (the `.gm .buy` lozenge), thin scrollbar. The decorate row and the supply crate use the same pieces. Decorate hides the HUD behind it and uses the primary Done button.
- Cheats: kicker, title, the two-column grid, Visitor and Night rows.
- HUD: bar fill highlight, hotbar ring and glow drawn outside the tile, hotbar spacing, key-cap letters; the E prompt is now 1.0's mouse icon with the action in pixel caps and a small line (dim line when you cannot use it).
- Tutorial card: the key caps (`KbdLine`) have the cream hairline and thick bottom edge instead of a flat fill.
- Fonts: Silkscreen gets a small embolden and no hinting so it weighs like Chrome's; button and `.gkick`/`.gtitle` heights use the CSS line height, not Godot's taller font box.

Still different (open):
- Pause menu has no Journal or Reviews buttons: those screens do not exist in 2.0.
- Notebook (J): the 1.0 reference shot could not be captured (the store stayed open over it in the headless run) and the Godot book did not open in the shot harness, so it is not compared here. Compare it by hand in game.
- Godot cannot blur text shadows or draw fractional letter-spacing or borders (it rounds them), so the glow round text is an outline plus a soft shadow and a 1.5px border is 2px. Text reads a hair lighter than Chrome's.
- Buy buttons and the primary button's halo are close, not exact (a StyleBox shadow is denser than a CSS blur, so the halo alpha is scaled down).
- The scene behind the panels is not UI: the 2.0 room is lit a little differently, the title backdrop is PR #112's, the title has a Quit button the browser build has not.
- Tutorial: the first card in 2.0 appears with the car prompt behind it because the keeper starts beside the wagon.
- Mouse-icon bob and the `promptIn` pop of the E prompt are not animated.
