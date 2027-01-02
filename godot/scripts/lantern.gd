class_name LanternDown
extends Node3D
## Ada's lantern set down (Christian, 2027-01-01): G puts the one in your hand on level ground before you, where it goes on burning, and E takes
## it up again. A child of the inn, so positions are in the cabin's coordinates. `n.lanternAt` is where it stands; `n.lantern` is true only while
## it is in your hand. When the search it was lit for is over it is back by the door, as if you had carried it home (StoryNights.out_there).

const FAR := 2.3       ## m from your eyes

static var inst: LanternDown

var _node: Node3D
var _light: OmniLight3D
var _from := Vector3.INF   ## where its light was as you let it down: it goes down with it
var _k := 1.0
var _up := false         ## in your hand on its way up: its light comes along
var _out := false
var _t := 0.0


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null


static func _player() -> Node3D:
	return (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as Node3D


## Where it would stand now (world), null when it is not in your hand or there is no level spot near by before you.
static func spot() -> Variant:
	var p := _player()
	if inst == null or p == null or p.seated or GameState.ui_open or HandMove.running > 0 or p.hands.held_key != "lantern":
		return null
	var at = Decor.level_spot(p, FAR)
	return at if at != null and (at as Vector3).distance_to(p.global_position) > 0.45 else null   # not in your own boots


func put_down() -> bool:
	var at = spot()
	if at == null:
		return false
	var p := _player()
	var h: Hands = p.hands
	var start := (h.held.get_node("LanternRing").get_child(0) as Node3D).global_transform
	var arm := h._held_arms()[0] as Node3D
	var along := (start.basis.inverse() * arm.global_basis.x).normalized()
	var cam := get_viewport().get_camera_3d()
	var look := cam.global_basis * start.basis.orthonormalized()
	var yaw := atan2(look.z.x, look.z.z) - global_rotation.y   # it goes straight down: nothing turns in the hand
	_from = h._carry_light.global_position if h._carry_light else at
	GameState.n["lantern"] = false
	GameState.n["lanternAt"] = [to_local(at), yaw]
	GameState.g.learned["lanternDown"] = true
	_show()
	_node.visible = false
	_k = 0.0
	HandMove.go(h, _model(), func(): return start, HandMove.world(func(): return _node.global_transform if is_instance_valid(_node) else Transform3D(Basis(), at)),
		{"at": Vector3(0, Hands.BAIL, 0), "along": along, "r": 0.0095, "in_hand": true, "out_t": 0.02, "move_t": 0.6, "arc": 0.0, "was": h.hand_off(),
		"put": func():
			if is_instance_valid(_node):
				_node.visible = true
				Sfx.play("thud", _node.global_position, 0.5)})
	return true


func take() -> void:
	if HandMove.running > 0 or not is_instance_valid(_node) or not _node.visible or Hands.arms_full():
		return
	var h: Hands = _player().hands
	var n := GameState.n
	var lies := _node.global_transform
	lift(h, func(): return lies,
		func():
			if is_instance_valid(_node):
				_node.visible = false
				_up = true,
		func(was: Transform3D):
			if not is_same(n, GameState.n) or not n.has("lanternAt"):   # the night, or the search, ended meanwhile
				return
			n.erase("lanternAt")
			n["lantern"] = true
			h._last_inv = h.inv_items()
			h.hand_over("lantern", was))


## The one way a lantern comes up off the ground: the fist closes on its bail and it hangs from it, here and when Ada's is taken by the door
## (StoryNights._take_up). `lies` is where it stands (world), `taken` runs as the fist has it, `put` (given how the arm was drawn last) hands it over.
## `how` changes the reach (HandMove's options), never the hold.
static func lift(h: Hands, lies: Callable, taken: Callable, put: Callable, how := {}) -> void:
	var o := {"at": Vector3(0, Hands.BAIL, 0), "r": 0.0095, "keep": true, "clear": true, "move_t": 0.5, "put": put,
		"taken": func():
			taken.call()
			Sfx.play("pick_metal")}
	o.merge(how)
	HandMove.go(h, _model(), HandMove.world(lies), func(): return h.hand_at() * Hands.LANTERN_HELD, o)


static func _model() -> Node3D:
	var o := Node3D.new()
	var l := Hands.clone_item("Item_lantern")
	Hands.glow_lantern(l, 1.2)
	o.add_child(l)
	return o


func _show() -> void:
	_up = false
	_node = _model()
	var at: Array = GameState.n.lanternAt
	_node.transform = Transform3D(Basis(Vector3.UP, at[1]).scaled(Vector3.ONE * 0.85), Vector3(at[0].x, _top(at[0]), at[0].z))
	add_child(_node)
	var own := OmniLight3D.new()   # its own light skips its metal (Hands.LAMP_LAYER), which left it black out in the dark
	own.light_color = Color("FFB15A")
	own.omni_range = 1.6
	own.light_energy = 0.5
	own.light_cull_mask = Hands.LAMP_LAYER
	own.position = Vector3(0.5, 0.7, 0.5)
	_node.add_child(own)
	_light = OmniLight3D.new()
	_light.light_color = Color("FFB15A")
	_light.omni_range = 9.0
	_light.omni_attenuation = 0.9   # softer close by than the one in your hand: so near the snow it burned it white
	_light.shadow_enabled = true
	_light.shadow_bias = 0.06
	_light.shadow_caster_mask &= ~(KeeperBody.LAYER | Guest.FACE_LAYER)   # as the one you carry
	_light.top_level = true
	Hands.lamp_light(_light)
	add_child(_light)
	var u := Usable.new()
	u.position = Vector3(0, 0.15, 0)
	u.radius = 1.9
	u.pick_radius = 0.35
	u.priority = 2
	u.label = func(): return "E: take lantern" if is_instance_valid(_node) and _node.visible and HandMove.running == 0 else ""
	u.used.connect(func(_p): take())
	_node.add_child(u)


## The height it stands at: on the loose snow of the porch and the path, where there is some (they have no collider).
func _top(at: Vector3) -> float:
	var s := get_tree().get_first_node_in_group("snow") as PorchSnow
	var c: Variant = s.cell_at(at.x, at.z) if s else null
	return at.y if c == null else maxf(at.y, c.mi.position.y + PorchSnow.vis_h(c, s._index(c, at.x, at.z)) - 0.02)


func _process(dt: float) -> void:
	var out := StoryNights.out_there()
	if _out and not out:
		GameState.n.erase("lanternAt")
	_out = out
	if not GameState.n.has("lanternAt"):
		if _node:
			_node.queue_free()
			_light.queue_free()
			_node = null
		return
	if _node == null:
		_show()
	_node.position.y = _top(GameState.n.lanternAt[0])   # it goes down as its snow is shovelled away
	_t += dt
	_k = minf(1.0, _k + dt / 0.6)
	var at := _node.global_position + Vector3.UP * 0.5
	if _up:   # to where the carried one hangs (Hands)
		var cam := get_viewport().get_camera_3d()
		_light.global_position = _light.global_position.lerp(cam.global_position + cam.global_basis.x * 0.22 + Vector3.DOWN * 0.3, 1.0 - exp(-dt * 7.0))
	else:
		_light.global_position = at if _from == Vector3.INF else _from.lerp(at, smoothstep(0.0, 1.0, _k))
	_light.light_energy = (2.2 if Fire.outside_at(_node.position.x, _node.position.z) else 1.6) * (0.92 + sin(_t * 9.0) * 0.05) * NightSky.I2E


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_G and put_down():
		get_viewport().set_input_as_handled()
