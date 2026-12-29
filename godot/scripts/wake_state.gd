class_name WakeState
extends Node3D
## Has the inn been brought back to life yet: what the fire, the sky and the lamps ask every frame. Wake is built on it, so `Wake.on()` and
## the rest are these. Naming Wake made the title compile the whole first night, its shop and the town (boot.gd).

const FIREBOX := Vector3(-0.12, 0.33, -2.62)
static var inst: Node3D   ## Wake, on the first night and after
var _power := 1.0


static func on() -> bool:
	return GameState.g.get("wake", {}).get("begun", false) and GameState.tut_active()


static func did(job: String) -> bool:
	return GameState.g.get("wake", {}).get(job, false)


## Before the fire was ever lit: no power, no warmth.
static func asleep() -> bool:
	return on() and not did("fire")


## 0 while the inn sleeps, 1 once it is awake, in between as the lights blink on.
static func power() -> float:
	return inst._power if inst else 1.0
