# Performance (gameplay session)

Measured with `godot_console --path godot -- --inn --perf-spots` (windowed, vsync off, 240 frames per fixed viewpoint, RX 6800 XT,
Forward+). Other tools in `tools/perf_walk.gd`: `--perf-bisect` (switch each scene child's per-frame scripts off in turn and print the
frame-time drop, `--perf-all` also splits the inn), and a census of meshes per owner printed at the start of `--perf-spots`.
Not compared with 1.0 in the browser: not measured.

## Mean frame time (ms), draw calls

| Spot | Before | After | Draw calls before | After |
|---|---|---|---|---|
| indoors hearth | 29.7 | 8.5 | 1699 | 1175 |
| indoors table (windows in view) | 42.8 | 11.5 | 13410 | 2261 |
| porch | 37.8 | 13.3 | 5454 | 2937 |
| yard | 50.5 | 14.2 | 14061 | 2641 |
| yard, looking at the woods | 44.5 | 17.4 | 7703 | 3774 |
| night, snow, indoors | 25.7 | 9.1 | 1616 | 1180 |
| night, snow, yard | 37.2 | 11.7 | 4813 | 2179 |

## What cost what, and the fix

1. `snow_look.gd` rebuilt its list of snow materials every frame by walking every mesh in the scene (about 5,000): about 20 ms a frame.
   Now cached for 3 s. Found by `--perf-bisect` (switching that node off dropped the frame from 29 to 10 ms).
2. The sun's shadow map drew every caster out to 120 m in 4 cascades, and the inn has about 5,000 meshes (4,600 casting shadows).
   Now 2 cascades to 45 m (`scenes/mountain_inn.tscn`), and meshes under 0.3 m stop casting (`scripts/perf_tune.gd`): draw calls
   outdoors fell from 11-14k to about 2.7k.
3. Orphan model libraries (`Hands._roots`, `Cooking._kitchen`) were never freed, leaking about 4,000 meshes at exit (116 left).

## Still expensive (not done)

- About 2,700 `MeshInstance3D` in the cabin model, 730 in the pantry, 700 each in the outside props and the pond, 1,100 in the
  guests: merging static meshes by material (or MultiMesh for repeats) would cut draw calls again, but decor recolouring and the
  game's by-name lookups depend on the individual meshes, so it needs its own careful pass.
- The film/tonemap pass was not profiled.

## QA pass, 2026-12-05 (port-stack-10 plus fixes)
Same tool (`-- --inn --perf-spots`, 1280x720 windowed, RX 6800 XT). Mean frame ms, before/after the `sky.gd` fix:
hearth 13.7/7.4, table 15.8/10.2, porch 20.0/13.5, yard 16.8/11.3, yard looking at the woods 22.6/20.8, night snow indoors 14.2/11.4,
night snow yard 17.3/16.8. The cause was `_frost_step` walking the whole inn tree with `find_children` every frame (4 ms, found with
`--perf-bisect`); it is cached for 3 s now. Draw calls did not change. The title screen went from 8,044 to 3,747 draw calls (2 shadow
cascades to 45 m and `PerfTune`). After the fix `--perf-bisect --perf-all` shows no single script above about 1.5 ms: `hud.gd` (1.5),
`porch_snow.gd` (1.3), `keeper_prints.gd` (1.1) are the largest, within about 1 ms of the run-to-run noise.
`tools/qa_soak.gd` (`-- --inn --qa-soak N`, or `0` to idle) prints node, orphan, memory and draw counts per Main menu/Continue trip.

## Quality setting, 2026-12-09 (RTX 4080 SUPER, Ryzen, 1440p 240 Hz)
Graphics tab, Quality: High (default, the full look), Med, Low (`scripts/quality.gd`; `-- --gfx 0|1|2` for one run). Lamps past
45 m now fade out (`PerfTune`). `--perf-spots`, mean frame ms High/Med/Low, fullscreen 1440p: hearth 8.2/8.0/7.8, table 7.8/6.3/6.4,
porch 7.4/7.1/7.0, yard 6.9/6.8/6.4, woods 8.3/8.1/8.0, night snow indoors 8.2/8.0/7.8, night snow yard 6.4/6.4/6.2.
On this GPU the effects cost about 1 ms in all: the frame is CPU-side (4,000-5,200 draw calls, up from 1,200-3,800 above, 7,000
objects). `--perf-bisect --perf-all`: no script above the 1 ms noise. `--print-fps`: road 146, inn 157, title 177 fps. The presets
are for weaker GPUs. Still to do: the draw calls (mesh merge, see above), and a 135 ms hitch the drive check reports 460 m along the
road from the inn to town.
