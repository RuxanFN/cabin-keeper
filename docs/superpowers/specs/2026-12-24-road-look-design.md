# Road look

Approved by Kevin, 2026-12-24. Kevin: "overhaul the quality of all the roads they look low quality and like a prototype road". Index: [[Home]]. The world it lies in: [[WORLD_DESIGN]].

## Why
One blotchy 8 m clay tile repeated on every road: no grain up close, the same from edge to edge, flawless flat paint, and a razor-straight line where the asphalt met the snow.

## What
One road shader for the mountain road, its side roads and the town's streets.
- **Asphalt:** cool dark grey, stones up close, broad soft variation far off, no visible repeat.
- **Wear:** darker, smoother wheel paths; a few tar-sealed cracks and repair patches.
- **Paint:** the same lines in the same places, worn through to the asphalt in patches.
- **Mountain edges:** a ragged dusting of ploughed snow melting into a damp strip. The lanes stay clear: no ice, slush or puddles (Kevin, 2026-12-10).
- **Town edges:** grit along the kerbs, no snow (Christian).
- The driveway and the village lane stay packed snow. Shape, collisions and driving do not change.

## Approaches
- **A shader on the models as they are (picked):** covers every road, no model rebuilt.
- A new texture only: quickest, but it still repeats and keeps the razor edges.
- Remodelling in Blender: real cracks and edges, but it rebuilds the town model and risks driving bugs.

## How
See "Road look" in `godot/README.md`.
