# Gentle car dents (2.0, Godot): design

> Replaced by `2026-12-19-mechanic-garage-design.md` (levels, loose parts, paid repair at the garage).

## Intent
The wagon shows it when you bump into things, and you can put it right. It must stay cozy.

**Goals:** readable dents, a soft crunch, a short repair that feels like car care.
**Non-goals:** health bar, repair cost, parts falling off, damage to other cars, changes to handling.
**Anti-goals:** dents from ordinary driving (kerbs, snow drifts, bumps in the road); ever being stranded; lost trips; startling noise or violent camera shake.

## Approaches
1. **Swap in dented Blender parts (picked, Kevin).** Reads clearly, fits low-poly. Costs some modelling.
2. Feedback only (crunch, snow puff, flickering lamp). Cheapest, but nothing to repair.
3. Live mesh denting. Most dynamic, mushy on flat panels, hardest to get right.

## Behaviour
- **Zones:** front bumper, rear bumper, front left corner (wing and headlight), front right corner. A zone is whole or dented. A second hit on a dented zone only makes the sound.
- **What counts as a hit:** a sudden change of horizontal velocity above a threshold while the keeper drives (6 m/s after playtesting in one physics tick window, tune by driving). The direction of the change, in car space, picks the zone. Vertical jolts never count. A short cooldown keeps one crash to one zone. Teleports and scene changes must not count.
- **On a hit:** soft crunch (a real CC0 recording, ask before downloading), a puff of snow off the roof, a small camera nudge, one short note ("Ouch. That'll want tapping out.").
- **A dented headlight** has a cracked lens and still lights up, so night driving is unchanged.
- **Repair:** parked in the inn yard, "E: tap out the dent" at the dented spot. A third scene in `car_repair.gd` ("dent"): the dented panel side on, hold and tap the mitten on the high and low spots until flat. Esc keeps progress. Free, can't fail. One dent per session.
- **Saved:** `GameState.g` gets `"dents"`, a list of zone names, default empty. Old saves load unchanged.

## The parts
- `cabin-keeper/blender/build_car.py`: split each zone out of `Body` into its own node plus a hidden dented twin (`BumperF` / `BumperF_dent`, and so on). The whole car must look identical when undamaged. Rebuild `godot/assets/models/keeper_car.glb`. Snow on the front bumper or wings must follow the dent or not float over it.
- A new child of `drive_car`, `car_dents.gd`, like `car_lamps.gd`: detects hits, toggles the twins, saves, owns the repair spots.
- Collision shape stays as it is.

## Checks
The road `--check` gains: a forced hit dents the right zone, a gentle bump and a vertical jolt do not, the save round-trips, the repair clears it. The inn check covers the yard. A `--car-trouble dent` flag forces one for screenshots. Close-up screenshots of each dented zone to hunt clipping.

## Left to the builder
Dent shapes, repair drawing, exact threshold and cooldown, note wording.
