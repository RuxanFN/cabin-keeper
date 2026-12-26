# Living snow, part 1: weather on the snow

**Spec:** [[2026-12-26-living-snow-design]]. **Goal:** the snow surface follows the night's weather, and powder veils blow over it.

**How:** `SnowLook` eases a state toward the weather and sends it as two shader globals. `snow_surface` in `snow_core.gdshaderinc` reads them, so the yard, road and town all change. Built in one session, one check at the end.

**Limits:** matte, no glints. Veils never read as fog near the player. Ripples change strength, never slide. No ground height changes. At most 0.3 ms added in the yard.

**Watch for:** a turn of the wind making veils jump; veils on roofs; a pop when a night starts; the Snowfall setting at 0; Low graphics.

- [x] **1. State** (`scripts/snow_look.gd`, `project.godot`)
  - Globals: `snow_state` vec4 (fresh, scour, crust, veil), `snow_blow` vec2 (metres the veils have travelled).
  - `static func weather(ev: String) -> Vector4`: the spec's table. `func _weather(dt: float)`: eases over `EASE` = 90 s and starts from `MIDDLE` each night. `func settle()`: straight to the weather, for pictures.
  - `func check() -> String`, called from `mountain_inn.gd` `_check_dress`: every event in `NightEvents.EVENTS` reaches its state, one second does not, a new night starts at `MIDDLE`, no veils on clear, cold, calm, foggy or freezing nights or with Snowfall at 0.
- [x] **2. Shader** (`shaders/snow_core.gdshaderinc`, `snow.gdshader`, `clay_snow.gdshaderinc`)
  - Ripple strength, scoured area, grain and print edges from the state. Veils on ground snow only, stronger where it faces the wind, skipped when `snow_cheap`.
- [x] **3. Pictures** (`tools/snow_weather_shots.gd`, `--snow-weather <dir>`): all weathers in one run, noon and night, yard and road, and a series of frames of the veils. Tune.
- [x] **4. Frame time:** `--perf-spots` before and after.
- [x] **5. Finish:** `--inn --check` once, README system note, pull request with pictures for Christian.
