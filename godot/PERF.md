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
