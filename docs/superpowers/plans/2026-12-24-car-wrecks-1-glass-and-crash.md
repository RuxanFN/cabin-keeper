# Car wrecks 1: windshield and crash moment, implementation plan

**Goal:** a believable windshield break in three stages, a crash with weight, and no freeze.
**Spec:** [[2026-12-24-car-wrecks-design]], delivery 1. Built in one session; the body (delivery 2) gets its own plan.
**Architecture:** `tools/bake_windshield.py` draws one crack picture per stage; `car_glass.gdshader` samples it. `car_dents.gd` keeps detection and state; a new `crash_fx.gd` (`CrashFx`) owns the particles, sounds and camera jolt.

## Constraints
- Zones, thresholds (6 and 11 m/s), prices, saves and handling do not change.
- No download without Kevin's OK: the sounds use recordings already in the game until he agrees.
- The driver's side of the glass stays clear at every stage.

## Tasks
- [x] **1. Windshield.** Create `godot/tools/bake_windshield.py` -> `godot/assets/car/windshield_crack_{1,2,3}.png` (R crack line, G crushed glass, BA slope). `CarParts.crack(level: int)`, 0 clear. `_show` passes the front level. Check: the pane holds the level's picture at front 1, 2, 3 and none once mended. Pictures from the seat and from outside, day and night.
- [x] **2. Crash moment.** `CrashFx.burst(at: Vector3, away: Vector3, speed: float, glass: bool)`, `at` and `away` in the car's space. Glass, paint flakes in the current colour, snow; camera jolt; light, medium and hard sound. A knock of 3 to 6 m/s: light sound and snow only, no level. Check: a 4.5 m/s knock leaves `levels()` empty but bursts; the jolt is back to zero within a second.
- [x] **3. No freeze.** Warm every particle once behind the loading screen. `QA_DENT_TIME` gains a real driven crash. Target: no frame over 25 ms in the second after it.
- [x] **4. Finish.** Close-ups for clipping, README section, `-- --check` once, pull request.

## Review focus
- A second crash during the first one's effects: they add up, nothing is cut off or left behind.
- A crash in first person and in the chase view both jolt the right camera.
- Repair or load while effects run: glass whole, no error.
- Snow or frost on the pane covers the crack as it covers the glass.
- An already wrecked zone hit again still gets its sound and effects.
