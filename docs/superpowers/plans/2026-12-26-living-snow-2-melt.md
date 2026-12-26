# Living snow, part 2: warmth melts it

**Spec:** [[2026-12-26-living-snow-design]]. **Part 1:** [[2026-12-26-living-snow-1-weather]]. **Goal:** the lit bonfire, the hearth's chimney and the lit ice lanterns melt the snow round them.

**Changes from the spec, after measuring:**
- The bonfire's bowl is worked out in the shader from one global value, not pressed into the trail map. That costs no texel writes and grows without steps. The lanterns' small hollows still use the trail map.
- The bowl is 4.5 cm deep, not 8: the fire's stones reach only 5 cm into the snow, and would float. The spare logs lie shallower still, so the snow under them melts less.
- The bonfire burns until morning once it is lit, so the bowl is gone the next night.

- [x] **1. Bonfire** (`bonfire.gd`, `snow_core.gdshaderinc`, `snow.gdshader`): global `snow_fire` (world x, z, melt, wet). `Bonfire.melt` rises to 1 over 60 s while lit, `wet` over 30 s. The bowl has a ragged edge and a dark wet floor.
- [x] **2. Chimney** (`snow_look.gd`, `snow.gdshader`): `snow_lit.z` is how warm the stack is. The roof snow draws back from it, wet at the edge.
- [x] **3. Lanterns** (`winter.gd`): a 3 cm hollow under each one that is out.
- [x] **4. Check:** unlit does nothing, lit melts within the time and the depth limit, a new night starts whole, every lantern that is out has its hollow.
- [ ] **5. Pictures** (`tools/snow_melt_shots.gd`, `--snow-melt <dir>`): nothing floats, day and night. Frame time. Full `--inn --check`.
