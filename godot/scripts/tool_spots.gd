class_name ToolSpots
extends Node3D
## The axe sunk in the chopping block and the snow shovel leaning by the door (1.0: `axe`, `shovelProp`), with the E prompts
## that take them (case 'axe' / 'shovel' in 1.0 "Interaction") and put them back (`putToolBack`). Add as a child of the
## inn: every position is in the cabin's own 1.0 coordinates. Picking one up sets `g.hasAxe` / `g.hasShovel`; the player's
## Hands do the rest.

const BLOCK := Vector3(0.9, 0.0, 6.6)
const AXE_AT := BLOCK + Vector3(0.58, 0.99, -0.3)     ## where `axe` sits, bitten into the block
const SHOVEL_AT := Vector3(2.95, 0.075, 3.66)

var _axe: Node3D
var _shovel: Node3D


func _ready() -> void:
	_axe = Node3D.new()
	_axe.position = AXE_AT
	_axe.basis = Basis.from_euler(Vector3(0, 0.5, 2.18), EULER_ORDER_XYZ)
	var am := Hands.clone_item("Item_axe")
	if am:
		am.rotation.y = PI
		_axe.add_child(am)
	add_child(_axe)
	_shovel = Node3D.new()
	_shovel.position = SHOVEL_AT
	_shovel.basis = Basis.from_euler(Vector3(-0.2, 0.15, 0), EULER_ORDER_XYZ)
	var sm := Hands.clone_item("Item_shovel")
	if sm:
		_shovel.add_child(sm)
	add_child(_shovel)
	add_child(PutBack.new(_shovel, func(): return PutBack.in_hand("shovel"), func(): return Wake.inst == null or Wake.inst.snow_left() == ""))
	_spot(BLOCK, "hasAxe", "axe", "E: take axe", "E: put axe back",
		"You take the axe. Scroll, press Q or a number key to switch what you hold.", "You sink the axe back into the block.")
	_spot(SHOVEL_AT, "hasShovel", "shovel", "E: take shovel", "E: put shovel back",
		"You take the snow shovel. Look down at the snow and hold E or left click to dig.", "You lean the shovel back against the wall.")


## A new morning: whatever you left in your hands or in the car's bed is back where it lives, the axe in its block, the shovel
## by the door and the rod on its rack (or back at the bait shop, if it was lent).
static func tidy() -> void:
	for t in CarTrunk.TOOLS:
		GameState.g[CarTrunk.TOOLS[t]] = false
		CarTrunk.items().erase(t)
	GameState.g["rodLoan"] = false


func _process(_dt: float) -> void:
	_axe.visible = not GameState.g.get("hasAxe", false) and not CarTrunk.away("axe")       # the one in your hands (or the car's trunk) is the one that left the block
	_shovel.visible = not GameState.g.get("hasShovel", false) and not CarTrunk.away("shovel")


func _spot(at: Vector3, flag: String, tool: String, take: String, put: String, took: String, back: String) -> void:
	var u := Usable.new()
	u.position = at
	u.radius = 1.8
	u.pick_height = 1.0
	u.pick_radius = 1.0
	u.label = func():
		if not GameState.g.get(flag, false):
			return "" if CarTrunk.away(tool) else take
		if tool == "axe" and (GameState.n.get("log", false) or GameState.n.get("blockLog", false) or get_viewport().get_camera_3d() is Camera3D and get_viewport().get_camera_3d().get_parent() is SplitView):
			return ""   # a log is waiting: the block is for chopping (chopping.gd)
		return put if GameState.n.get("sel") == tool and not GameState.n.get("handsFree", false) else ""   # only the one in your hands goes back
	u.used.connect(func(_p):
		if not GameState.g.get(flag, false) and CarTrunk.away(tool):
			return
		if GameState.g.get(flag, false):
			GameState.g[flag] = false
			if GameState.n.get("sel") == tool:
				GameState.n["sel"] = null
				GameState.n["handsFree"] = true
			Sfx.play("thud")
			get_tree().call_group("hud", "note", back)
		else:
			GameState.g[flag] = true
			Sfx.play("pick_metal")
			get_tree().call_group("hud", "note", took)
		GameState.save_game())
	add_child(u)
