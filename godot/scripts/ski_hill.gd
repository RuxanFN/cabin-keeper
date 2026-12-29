class_name SkiHill
extends Node3D
## The old ski hill west of Pine Hollow (docs/superpowers/specs/2026-12-28-ski-hill-design.md). Its motor lacks three parts, each found somewhere the
## keeper already goes: the belt at the garage (garage.gd), the gear in Glimmer Hollow (ski_gear.gd), the key at the bait shop (fishing_village.gd).

const PARTS := ["belt", "gear", "key"]
const FOUND := {
	"belt": "An old drive belt, for a ski lift. It is stiff, but it will do.",
	"gear": "A brass gear with every tooth still on it. It came off a ski lift.",
	"key": "A brass key. The tag says SKI LIFT.",
}


## What the save knows of it. `found`: parts carried, `fitted`: parts in the motor, `runs`: it has been started.
static func book() -> Dictionary:
	if not GameState.g.has("ski"):
		GameState.g["ski"] = {"found": [], "fitted": [], "runs": false}
	return GameState.g.ski


static func has(part: String) -> bool:
	return part in book().found or part in book().fitted


static func give(part: String) -> void:
	if has(part):
		return
	book().found.append(part)
	Sfx.play("pickup")
	(Engine.get_main_loop() as SceneTree).call_group("hud", "note", FOUND[part])
	GameState.save_game()
