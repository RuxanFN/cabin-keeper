# Cabin Keeper 2.0: Godot spike

A 1–2 week test of the Godot move (see the Roadmap in the root `CLAUDE.md`): a snowy street, a car that parks, a guest
who gets out and walks into the inn, and one shop you can buy from. Throwaway-quality code; the point is to learn.

## Setup
1. Install **Godot 4.7.2** exactly (both of us on the same build): `winget install GodotEngine.GodotEngine --version 4.7.2`
2. Copy the 1.0 models in (they are gitignored here): `node godot/tools/sync_assets.mjs`
3. Open `godot/project.godot` in Godot, or run it: `godot --path godot`

## Controls
Click to look around, WASD walk, E use (the shop counter), Esc frees the mouse.

## Checks
- `godot_console --headless --path godot -- --check` exits 0 when the guest reaches the inside of the inn, the keeper
  can walk up the porch and through the door, and a purchase takes coins and saves (to a scratch file). Exit 1 otherwise.
- `godot_console --path godot -- --shots <dir>` saves four preview screenshots and `sheet.png` (all four), then quits.

## Where things are
- `scenes/`: one small scene per thing (`main`, `street`, `lamp`, `inn`, `shop`, `car`, `person`, `player`, `hud`).
- `scripts/`: `game_state.gd` (autoload: coins, purchases, key bindings, save in `user://save.json`), `npc.gd`
  (dresses `people.gltf` like `makePersonGLB` and walks it on the navmesh), `car.gd`, `inn.gd`, `shop.gd`,
  `door_swing.gd`, `player.gd`, `hud.gd` (1.0 look: Silkscreen, cream text, dark glow, no boxes), `static_collision.gd`.
- `assets/models/town_*.glb`: built by `cabin-keeper/blender/build_town.py`
  (`blender.exe -b --factory-startup --python cabin-keeper/blender/build_town.py -- godot/assets/models`).
- `assets/models/cabin.gltf`, `people.gltf`: copies of `cabin-keeper/assets/*.json` (glTF JSON imports as is).
- `assets/fonts/`: Silkscreen (OFL, licence beside it).

## What the spike showed so far
- The 1.0 models import straight into Godot, node names intact, so outfits and hinge pivots carry over.
- A navmesh baked at load from the colliders is enough for a guest to find the inn's door and walk in.
- `CharacterBody3D` does not climb steps by itself; `player.gd` has a small step-up.
- Not tried yet: audio, the sky/snow/ice shaders, car doors, several guests at once, a shopkeeper, colliders made at
  import time instead of at load (`static_collision.gd` is the shortcut).
