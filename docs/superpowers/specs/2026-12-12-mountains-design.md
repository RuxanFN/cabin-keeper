# Higher-quality mountains (2.0) — short design

**Replaced 2026-12-28** by mountains traced from Kevin's drawings: godot/README.md, "The mountains".

**Why.** Kevin, 2026-12-12: the far mountains look low quality. Today (before shots, `--road --shots --mtn`): soft white blobs
with no structure, big smeared facets up close (`m_close`), the snow guessed per pixel by `vista.gdshader` so it smears, and
a tan/brown cast at golden hour. Keep the cozy low-poly indie vibe; quality over quantity; model them in Blender.

**Goals.** Mountains that read as real, carved landforms (gullies, ribs, arêtes, couloirs) in a clean faceted low-poly style;
a few distinct hero peaks where the player looks (lookout, the drive, the inn); crisp snow that follows the land; cool
blue-grey rock, white and pale-blue snow; good at noon, golden hour and night.
**Non-goals.** No new gameplay, no change to the road, terrain near the road, lake or village. 1.0 untouched.
**Anti-goals.** Photoreal noise or texture-y look; shimmering/aliasing triangle shards in the distance; glowing fog walls;
breaking PeakLife (caps, lights, switchback, avalanche) or its `--road --check`.

## Approaches
1. **Hand-placed hero meshes in front of the existing rings.** Most control per peak, but seams where heroes meet the
   coarse rings, and the rings stay as they are.
2. **Rebuild every range with one better Blender pipeline, with hero landforms inside it (picked).** Same ring layout and
   names, so the game, PeakLife and the shader keep working; quality everywhere, no seams.
3. **Shader-only (more noise in `vista.gdshader`).** Cheap, but cannot add real shape; the coarse grid stays.

## Design (approach 2)
- `cabin-keeper/blender/build_mountains.py` (exec'd by `build_road.py`, which keeps its build command): `massif()` grows into
  a pipeline: landforms (as now, plus designed hero landforms at angles aimed from the lookout, the ridge beat and the inn) on a
  ~3-4x finer grid; ridged structure; **hydraulic erosion** (vectorised droplets, numpy) and a light thermal pass, so gullies
  branch down the faces; then a **Decimate** modifier (applied on export) to a faceted low-poly mesh that keeps detail on ridges.
- **Snow baked in Blender** into the vertex colour: R concavity, G height/H (as now), B snow field (slope of the smoothed land,
  height over a jagged snow line, gullies and lee sides hold it, steep ribs bare), A deep vs wind-scoured snow.
- `vista.gdshader` massif branch: snow = crisp, pixel-antialiased threshold of the baked field (no per-pixel guessing); rock
  cooler; the warm golden-hour cast toned to keep it winter, not tan. Haze, alpenglow, toon light stay.
- `mountain_road.gd` / `peak_life.gd`: only what the new meshes need (names and heights stay).
- Proof: same `--mtn` shots at 12, 17, 21 before and after, plus close-ups; `--road --check` and `--check`.
