class_name Sauna
extends Node3D
## The sauna out back and the cold plunge (port PR 17; 1.0 "The sauna out back": SAUNA, updateSauna, saunaPrompt, saunaUse,
## takeSauna, coldPlunge, wantsSauna). Upgrade `sauna` (Prop_barrelsauna, a cedar barrel sauna, placed by inn_dress.gd at the pond's west shore). Light its
## stove with a piece of firewood (`n.sauna`, for the night): smoke from the stovepipe, a warm window, the lantern by the door.
## E at the door takes a sauna: a fade, then `n.body` 100 and `n.saunaHot` 75 (fire.gd keeps you warm outside while it runs
## down). While you are steaming the pond's hole offers the cold plunge (`g.plunges`, `n.cozy` 150). Guests go out for a steam
## while it is lit: the porta-potty walk with the sauna as the booth (potties.gd), and they rate the inn higher (`g.sauna`).
## shortcut: no hiss of steam; the fade is a plain dark overlay, not the 1.0 #fade element.

const AT := Vector3(-6.5, 0, -6.0)
const RY := PI / 2   ## the model faces +z; turned, its door faces the pond (+x)
const HOT := 75.0

static var inst: Sauna

var inn: Node3D
var node: Node3D
var booth := {}
var _glass: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _lamp: Node3D
var _smoke: GPUParticles3D
var _steam: GPUParticles3D
var _fade: ColorRect

var _in := false   ## the keeper is inside (a fade is running)


## model (x, z) to the yard, for RY = pi/2
static func world(x: float, z: float) -> Vector3:
	return Vector3(AT.x + z, 0, AT.z - x)


func _ready() -> void:
	inst = self
	name = "Sauna"
	inn = get_parent()
	node = inn.get_node("Model").get_node_or_null("Prop_barrelsauna")
	booth = {"i": -1, "sauna": true, "open": 0.0, "want": 0.0, "who": null, "swing": 1.5, "flies": [], "door": null,
		"A": {"front": world(0.0, 2.0), "inside": world(0.0, 0.2), "via": [Vector3(-6.6, 0, 2.2), Vector3(-6.6, 0, -4.2), Vector3(-4.9, 0, -4.3)]}}
	if node:
		booth.door = node.find_child("SaunaDoor*", true, false)   # the *: Blender numbers the barrel's markers .001, the old hut in the same file has the plain names
		_dress()
	var u := Usable.new()
	u.position = booth.A.front
	u.radius = 1.7
	u.pick_height = 1.0
	u.pick_radius = 1.0
	u.label = _prompt
	u.used.connect(func(p):
		if not GameState.n.get("sauna", false) and GameState.has_up("sauna") and int(GameState.n.get("wood", 0)) > 0:   # in at the open door, onto the stove
			booth.want = 1.0
			LogToss.throw(p.hands, func(): return node.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), func():
				use()
				booth.want = 0.0)
		else:
			use())
	add_child(u)
	var c := Usable.new()   # the hole in the ice, while you are steaming
	c.position = Vector3(Pond.HOLE.x, 0, Pond.HOLE.y)
	c.radius = 3.4
	c.pick_radius = 1.4
	c.label = func(): return "E: cold plunge" if float(GameState.n.get("saunaHot", 0.0)) > 0.0 and not _in else ""
	c.used.connect(func(_p): cold_plunge())
	add_child(c)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.03, 0.05, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.add_child(_fade)
	add_child(layer)


func _dress() -> void:
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and mat.resource_name.begins_with("SaunaWindow"):
				var w := mat.duplicate() as StandardMaterial3D
				w.emission_enabled = true
				w.emission = Color("FFA24A")
				w.emission_energy_multiplier = 0.0
				mi.set_surface_override_material(i, w)
				_glass.append(w)
	var hook := node.find_child("SaunaLamp*", true, false)
	if hook:
		_lamp = Hands.clone_item("Item_lantern")
		if _lamp:
			_lamp.transform = Transform3D(Basis.IDENTITY, Vector3(0, -0.3, 0))
			hook.add_child(_lamp)
			Pond.glow(_lamp, 1.6)
		_light = OmniLight3D.new()
		_light.light_color = Color("FFB15A")
		_light.omni_range = 6.0
		_light.omni_attenuation = 2.0
		_light.light_energy = 0.0
		_light.position.y = -0.2
		Hands.lamp_light(_light)
		hook.add_child(_light)
		Swing.hang(hook, {"length": 0.18, "damp": 0.5, "air": 0.25, "free": 0.3})
	var sm := node.find_child("SaunaSmoke*", true, false) as Node3D
	if sm:
		_smoke = ChimneySmoke.make_puffs(5.0, 5.0, 0.6, 0.5, 0.55)
		(_smoke as ChimneySmoke).windy = true
		_smoke.emitting = false
		sm.add_child(_smoke)
	var st := node.find_child("SaunaSteam*", true, false) as Node3D
	if st:
		_steam = Fx.steam(26, 2.0, 0.4, 0.35, 0.4)
		(_steam.process_material as ParticleProcessMaterial).spread = 40.0
		_steam.emitting = false
		st.add_child(_steam)


func lit() -> bool:
	return bool(GameState.n.get("sauna", false)) and GameState.has_up("sauna")


func _process(dt: float) -> void:
	if node == null:
		return
	if booth.who != null and not is_instance_valid(booth.who):
		booth.who = null
		booth.want = 0.0
	if Potties.inst:   # hinged on the window side: out towards the pond, short of the lantern
		Potties.inst.animate(booth, dt)
	var on := lit()
	for w in _glass:
		w.emission_energy_multiplier = 1.1 if on else 0.0
	if _light:
		_light.light_energy = 1.8 * NightSky.I2E if on else 0.0
	if _lamp:
		_lamp.visible = on
	if _smoke:
		_smoke.emitting = on
	if _steam:
		_steam.emitting = on and booth.open > 0.3


func reset() -> void:
	booth.who = null
	booth.want = 0.0
	booth.open = 0.0
	_in = false
	_fade.color.a = 0.0


# ---------------------------------------------------------------- the keeper

## [text, blocked]: someone inside, or the keeper's own steam.
func _info() -> Array:
	var n: Dictionary = GameState.n
	if not n.get("sauna", false):
		return ["E: light the sauna stove", false]   # E without firewood says why
	if booth.who != null or _in:
		return ["Someone is in the sauna", true]
	return ["E: take a sauna", false]


func _prompt() -> String:
	return _info()[0] if GameState.has_up("sauna") and node != null else ""


func use() -> void:
	if not GameState.has_up("sauna") or _info()[1]:
		return
	var n: Dictionary = GameState.n
	if not n.get("sauna", false):
		if int(n.get("wood", 0)) <= 0:
			get_tree().call_group("hud", "note", "You need a piece of firewood to light the sauna stove.")
			return
		n["wood"] = int(n.wood) - 1
		n["sauna"] = true
		Sfx.play("fire_light", node.global_position, 0.8)
		var learned: Dictionary = GameState.g.get("learned", {})
		get_tree().call_group("hud", "note", "The sauna stove catches." if learned.get("sauna", false) else "The sauna stove catches, and the stones start to tick as they heat. Guests may wander out for a steam tonight.")
		return
	take_sauna()


## In, a ladle of water on the stones, out again glowing.
func take_sauna() -> void:
	_in = true
	booth.want = 1.0
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func(): booth.want = 0.0)
	tw.tween_property(_fade, "color:a", 1.0, 0.5)
	tw.tween_callback(func(): Sfx.play("sauna_steam"))
	tw.tween_callback(func(): Sfx.play("sauna_creak"))
	tw.tween_interval(1.1)
	tw.tween_callback(_come_out)
	tw.tween_interval(0.2)
	tw.tween_property(_fade, "color:a", 0.0, 0.6)
	tw.tween_callback(func(): booth.want = 0.0)


func _come_out() -> void:
	var n: Dictionary = GameState.n
	_in = false
	n["body"] = 100.0
	n["saunaHot"] = HOT
	n["warn30"] = false
	n["warn15"] = false
	booth.want = 1.0
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p:
		p.global_position = inn.to_global(booth.A.front)   # out on the step, the pond in front of you
		p.rotation.y = -(PI / 2.0 + 0.25)
	var learned: Dictionary = GameState.g.get("learned", {})
	var first: bool = not learned.get("sauna", false)
	learned["sauna"] = true
	GameState.g["learned"] = learned
	get_tree().call_group("hud", "note", "Cedar, heat, a hiss of steam on the stones. You step out glowing, warm right through. Steaming like that, you could even dare the hole in the ice..." if first else "A good long steam. You come out pink and warm right through.")
	get_tree().create_timer(1.8).timeout.connect(func(): booth.want = 0.0)


## Straight from the sauna into the ice hole and out again: no fish are harmed, a little bravery is earned.
func cold_plunge() -> void:
	var n: Dictionary = GameState.n
	if float(n.get("saunaHot", 0.0)) <= 0.0 or _in:
		return
	n["saunaHot"] = 0.0
	n["plunged"] = true
	GameState.g["plunges"] = int(GameState.g.get("plunges", 0)) + 1
	var tw := create_tween()
	Sfx.play("swim_in")
	Sfx.later(1.0, "swim_stroke")
	tw.tween_property(_fade, "color:a", 1.0, 0.25)
	tw.tween_callback(func():
		var pond := inn.get_node_or_null("Pond")
		if pond:
			pond.ring(Pond.HOLE.x, Pond.HOLE.y, 3.0)
			pond.ring(Pond.HOLE.x + 0.3, Pond.HOLE.y - 0.2, 2.0))
	tw.tween_interval(0.9)
	tw.tween_callback(_plunged)
	tw.tween_property(_fade, "color:a", 0.0, 0.5)


func _plunged() -> void:
	var n: Dictionary = GameState.n
	n["body"] = 90.0
	n["cozy"] = maxf(float(n.get("cozy", 0.0)), 150.0)   # the tingle keeps the cold off for a good while
	var k := int(GameState.g.plunges)
	get_tree().call_group("hud", "note", "Into the black water... and out again, whooping. Every inch of you tingles. The cold can't touch you for a while." if k == 1 else "Plunge number %d. It never gets easier, and it never stops being wonderful." % k)
	Sfx.play("swim_out")
	GameState.save_game()


# ---------------------------------------------------------------- the guests

func wants(g) -> bool:
	if not lit() or booth.who != null or _in:
		return false
	if g.sauna_want < 0:
		g.sauna_want = 1 if randf() < 0.45 else 0
	return g.sauna_want == 1 and not g.sauna and g.loo == null and g.state == "sitting" and not Potties.inst.busy(g) and g.mgr.now - g.seated_at > 20.0


func _exit_tree() -> void:
	if inst == self:
		inst = null
