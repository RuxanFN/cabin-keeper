class_name BalloonField
extends Node3D
## The hot air balloon field at the end of the carnival's road: four balloons on their mats. The field's pilots take one or two of them up now
## and then, so there is always one left for the keeper, who pays at any basket and rides a set round over the woods and back down on the same mat. Each
## balloon has its own quarter of the sky (`route`), so no two ever meet. Nobody flies in a storm, in fog or after dark's last hour.

const MODEL := preload("res://assets/models/carnival_balloons.glb")
const CLOTH := preload("res://shaders/fair_envelope.gdshader")
const PRICE := 5
const MOUTH := 3.45               ## the envelope's mouth over the basket's floor (build_balloons.py)
const FLOOR := 0.10               ## the basket stands on its mat
const EYE := 1.58
const RISE := 26.0                ## s straight up off the mat, and down onto it
const ROUND := 108.0              ## s round its loop
const UP := 36.0                  ## m over the field, more where the hills need it
const CLEAR := 25.0               ## m kept over the ground on the way round
const TALL := 17.0                ## m from the basket to the crown
const FIRST := 6.0                ## sky hours of flying: from first light...
const LAST := 22.5
const EVERY := Vector2(35.0, 90.0)   ## s from one of the pilots' flights to the next
const MOST := 2                   ## of the pilots' balloons in the air at once
## kind, the way from the field's middle to its mat and on over the woods (degrees from north, clockwise), and how far out it goes (m)
const BALLOONS := [["Sunrise", -115.0, 105.0], ["Pines", -62.0, 190.0], ["Quilt", -8.0, 180.0], ["Stars", 46.0, 115.0]]
const OUT := 16.0                 ## m from the middle to each mat

static var aloft := 0.0           ## the crown of the highest route being flown, world y; 0 with none (planes.gd flies over it)
var balloons: Array = []          ## {name, craft, cloth, flame, lamp, mat, top, t (-1 on its mat), who ("npc" or "you"), burn}
var people: FairPeople
var hud: FairHud
var player: CharacterBody3D
var flown := 0                    ## the keeper's flights, for the check
var _ground: Callable
var _lamps: Array = []
var _next := 12.0
var _t := 0.0
var _hour := -99.0
var _sitter_pos := Vector2.ZERO   ## where in the basket the keeper stands
var _sock: Node3D
var _roar: AudioStreamPlayer3D
var _blast := 0.0
var _swift := 1.0


## Everything on the field, off the tree (the zone's worker thread).
func build(ground: Callable) -> void:
	name = "BalloonField"
	process_physics_priority = 10
	var o := MapSites.at("balloons")
	_ground = ground
	position = Vector3(o.x, ground.call(o.x, o.y), o.y)
	var lib := MODEL.instantiate()
	Fair.dress(lib)
	var solid := StaticBody3D.new()
	add_child(solid)
	for b in BALLOONS:
		_make(b, lib, solid)
	_put(lib, "Hut", 9.0, 4.5, -PI / 2)
	Fair.block(solid, _at(9.0, 4.5), Vector3(3.5, 3.0, 2.7), -PI / 2)
	_lamps.append(Fair.lamp(self, _at(6.6, 4.5) + Vector3.UP * 2.3, 2.6, 9.0))
	_put(lib, "WindPole", 3.0, -2.0, 0.0)
	Fair.block(solid, _at(3.0, -2.0), Vector3(0.25, 5.0, 0.25))
	_sock = _put(lib, "Sock", 3.0, -2.0, 0.0)
	_sock.position.y += 5.3
	for c in [["Crate", 12.6, 1.6, 0.3], ["Crate", 13.4, 2.6, -0.5], ["Folded", 11.6, -0.6, 0.9], ["Folded", 7.6, 9.0, 0.2]]:
		_put(lib, c[0], c[1], c[2], c[3]).position.y -= 0.09   # settled into the snow
		Fair.block(solid, _at(c[1], c[2]), Vector3(0.9, 0.7, 0.8), c[3])
	lib.free()


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, float(_ground.call(position.x + x, position.z + z)) - position.y, z)


func _put(lib: Node, part: String, x: float, z: float, yaw: float) -> Node3D:
	var n := Fair.piece(lib, part)
	n.position = _at(x, z)
	n.rotation.y = yaw
	Fair.cast(n)
	add_child(n)
	return n


## A balloon by itself, basket, cloth and flame, out of a dressed `lib`: {craft, cloth, mat, flame}. The opening's sky has some too (intro_sky.gd).
static func craft_of(lib: Node, kind: String) -> Dictionary:
	var craft := Node3D.new()
	craft.name = kind
	craft.add_child(Fair.piece(lib, "Basket"))
	var cloth := Fair.piece(lib, "Envelope_" + kind)
	cloth.position.y = MOUTH
	craft.add_child(cloth)
	var mis := cloth.find_children("*", "MeshInstance3D", true, false)
	if cloth is MeshInstance3D:
		mis.append(cloth)
	var src: ShaderMaterial = mis[0].get_active_material(0)
	var sm := ShaderMaterial.new()
	sm.shader = CLOTH
	sm.render_priority = Fair.PRIORITY
	for k in ["albedo_tex", "normal_tex"]:
		sm.set_shader_parameter(k, src.get_shader_parameter(k))
	for mi: MeshInstance3D in mis:
		mi.set_surface_override_material(0, sm)
	Fair.cast(craft)   # before the flame: light has no shadow
	var flame := Fair.piece(lib, "Flame")
	flame.visible = false
	craft.add_child(flame)
	return {"craft": craft, "cloth": mis, "mat": sm, "flame": flame}


func _make(spec: Array, lib: Node, solid: StaticBody3D) -> void:
	var a := deg_to_rad(spec[1])
	var way := Vector2(sin(a), -cos(a))
	var m := way * OUT
	var mat := _put(lib, "Mat", m.x, m.y, 0.0)
	mat.position.y -= 0.05
	var made := craft_of(lib, spec[0])
	var craft: Node3D = made.craft
	add_child(craft)
	craft.position = mat.position + Vector3.UP * FLOOR
	craft.rotation.y = atan2(way.x, way.y)
	var lamp := OmniLight3D.new()
	lamp.position.y = 2.9
	lamp.light_color = Color(1.0, 0.66, 0.34)
	lamp.omni_range = 11.0
	lamp.shadow_enabled = false
	lamp.light_energy = 0.0
	lamp.visible = false
	craft.add_child(lamp)
	var body := StaticBody3D.new()   # the basket's own: it goes up with it
	craft.add_child(body)
	Fair.block(body, Vector3.ZERO, Vector3(1.75, 1.15, 1.45))
	var ropes: Array = []
	for i in 4:   # the lines that hold it down, only while it is on its mat
		var c := i * TAU / 4.0 + PI / 4.0 + craft.rotation.y
		var st := _put(lib, "Stake", m.x + sin(c) * 3.1, m.y + cos(c) * 3.1, c)
		var rim := craft.transform * Vector3(0.80 * signf(sin(c - craft.rotation.y)), 1.06, 0.66 * signf(cos(c - craft.rotation.y)))
		var rope := Fair.piece(lib, "Guy")
		add_child(rope)
		rope.look_at_from_position(st.position + Vector3.UP * 0.33, rim)
		rope.scale.z = rope.position.distance_to(rim) / 2.3
		ropes.append(rope)
	var step := _put(lib, "Step", m.x - way.x * 1.35, m.y - way.y * 1.35, craft.rotation.y)
	step.position.y += FLOOR * 0.5 - 0.05
	var b := {"name": spec[0], "craft": craft, "cloth": made.cloth, "mat": made.mat, "flame": made.flame, "lamp": lamp, "body": body, "way": way, "far": float(spec[2]),
		"home": craft.position, "yaw": craft.rotation.y, "top": UP, "t": -1.0, "who": "", "burn": 0.0, "wait": 0.0, "use": null, "crew": [], "ropes": ropes}
	for i in 60:   # over whatever stands highest under its round
		var q := _round(b, i / 60.0)
		var g: float = ground_at(q)
		b.top = maxf(b.top, g + CLEAR)
	balloons.append(b)


## The ground under a point of the field's space; where there is none, the field's own.
func ground_at(q: Vector2) -> float:
	var h: float = _ground.call(position.x + q.x, position.z + q.y)
	return 0.0 if is_nan(h) else h - position.y


## Its round over the woods, `u` 0..1: out on one side of its quarter and home on the other.
static func _round(b: Dictionary, u: float) -> Vector2:
	var r := sin(PI * u)
	var way: Vector2 = b.way
	return Vector2(b.home.x, b.home.z) + way * b.far * r * r + Vector2(-way.y, way.x) * b.far * 0.27 * sin(TAU * u) * r


static func whole() -> float:
	return RISE * 2.0 + ROUND


## Where a balloon is `t` s into its flight, in the field's space.
func at(b: Dictionary, t: float) -> Vector3:
	var u := clampf((t - RISE * 0.6) / (whole() - RISE * 1.2), 0.0, 1.0)   # it drifts off while still climbing
	u = lerpf(u, smoothstep(0.0, 1.0, u), 0.8)
	var q := _round(b, u)
	var k := smoothstep(0.0, 1.0, clampf(t / (RISE * 1.25), 0.0, 1.0)) * smoothstep(0.0, 1.0, clampf((whole() - t) / (RISE * 1.25), 0.0, 1.0))
	return Vector3(q.x, lerpf(b.home.y, b.top + 2.0 * sin(t * 0.09) * k, k), q.y)


# ---------------------------------------------------------------- in the tree

func open() -> void:
	hud = FairHud.new()
	add_child(hud)
	_roar = AudioStreamPlayer3D.new()
	_roar.stream = load("res://assets/sfx/pads/fair_burner_0.wav")
	_roar.bus = "SFX"
	_roar.unit_size = 9.0
	_roar.max_distance = 160.0
	add_child(_roar)
	for b in balloons:
		var u := Usable.new()
		u.radius = 2.4
		u.pick_radius = 0.95
		u.pick_height = 0.85
		u.label = _label.bind(b)
		u.used.connect(func(p): board(b, p))
		b.craft.add_child(u)
		b.use = u
	people = FairPeople.new()
	people.name = "FieldPeople"
	people.road = get_parent()
	people.place = self
	people.staff = [
		{"look": FairPeople.look("amelie"), "name": "Captain Amelie Voss", "role": "Balloon captain", "at": _at(5.4, 2.2), "yaw": -PI / 2, "say": [
			["Four balloons, one breeze, and it always brings them home. Pick any basket that's standing.", "Five coins, and the valley's yours for a while."],
			["If one of mine is up there already, take another. That's why I sewed four.", "Took me three winters. The Quilt is my grandmother's curtains."],
			["You'll go over the woods and round again. Look down for the carnival.", "And keep your mittens in the basket."]]},
		{"look": FairPeople.look("rufus"), "name": "Rufus Gale", "role": "Balloon pilot", "at": _at(-5.6, 5.0), "yaw": 0.6, "pilot": true, "say": [
			["I'm next up, as soon as the sock stops flapping.", "Wave when you see me go over the inn road!"],
			["You don't steer a balloon. You ask nicely, and you bring sandwiches."]]},
		{"look": FairPeople.look("tamsin"), "name": "Tamsin Breeze", "role": "Balloon pilot", "at": _at(0.6, -6.6), "yaw": 2.4, "pilot": true, "say": [
			["Hear that roar? That's the burner. Warm feet, best job in the hills."],
			["I saw a fox from up there this morning. It looked up at me as if I owed it rent."]]}]
	add_child(people)
	people.visible = true


static func fine() -> bool:
	var h := NightClock.sky_hour()
	return Planes.weather() and h >= FIRST and h < LAST


func _label(b: Dictionary) -> String:
	if b.t >= 0.0 or player:
		return ""
	if not Planes.weather():
		return "No flying in this weather"
	if not fine():
		return "The balloons fly again at first light"
	return "E: take the %s up (%d coins)" % [b.name, PRICE]


func board(b: Dictionary, p: CharacterBody3D) -> bool:
	if b.t >= 0.0 or player or p.seated or hud.blinking() or not fine():
		return false
	if int(GameState.g.coins) < PRICE:
		get_tree().call_group("hud", "note", "A balloon ride is %d coins." % PRICE)
		Sfx.play("thud")
		return false
	GameState.g.coins = int(GameState.g.coins) - PRICE
	Sfx.play("coins")
	b.t = 0.0   # taken: no pilot has it now
	b.who = "you"
	b.wait = 2.2
	hud.blink(_step_in.bind(b, p))
	return true


func _step_in(b: Dictionary, p: CharacterBody3D) -> void:
	player = p
	flown += 1
	GameState.g["ballRides"] = int(GameState.g.get("ballRides", 0)) + 1
	GameState.save_game()
	_sitter_pos = Vector2.ZERO
	var way: Vector2 = b.way
	p.sit(b.craft.global_position + Vector3.UP * 0.06, atan2(-way.x, -way.y), EYE)   # looking out the way it goes
	p.cam.rotation.x = -0.08
	p.hands.set_shown(false)
	Fair.see_town(self, true)
	hud.open([["W A S D", "lean out"], ["Click", "burner"], ["E", "land now"]])


## Down on its mat again: over the side and onto the snow.
func _step_out(b: Dictionary) -> void:
	var p := player
	player = null
	b.t = -1.0
	b.who = ""
	hud.close()
	Fair.see_town(self, false)
	if is_instance_valid(p):
		p.hands.set_shown(true)
		if p.seated:
			var way: Vector2 = b.way
			p.stand(to_global(b.home + Vector3(-way.x, 0, -way.y) * 2.0 + Vector3.UP * 0.1))


## One of the pilots' flights. Which balloon it took, or {} when it may not go.
func send() -> Dictionary:
	if up("npc").size() >= MOST or not fine():
		return {}
	var idle := balloons.filter(func(b): return b.t < 0.0)
	if idle.size() < 2:   # one is always left standing for the keeper
		return {}
	var b: Dictionary = idle.pick_random()
	b.t = 0.0
	b.who = "npc"
	b.wait = 1.5
	return b


func up(who := "") -> Array:
	return balloons.filter(func(b): return b.t >= 0.0 and (who == "" or b.who == who))


func _physics_process(dt: float) -> void:
	step(dt)


func step(dt: float) -> void:
	_t += dt
	var h := NightClock.sky_hour()
	if absf(h - _hour) > 0.02:
		_hour = h
		Fair.light(_lamps, h)
		for b in balloons:
			b.mat.set_shader_parameter("day", 1.0 - Fair.dusk(h))
	_next -= dt
	if _next <= 0.0:
		_next = randf_range(EVERY.x, EVERY.y)
		send()
	_swift = 1.0 if Planes.weather() else 1.8   # a storm coming in: down again, and no dawdling
	aloft = 0.0
	for b in balloons:
		_fly(b, dt)
		if b.t >= 0.0:
			aloft = maxf(aloft, global_position.y + b.top + 2.0 + TALL)
	_crew()
	_sock.rotation = Vector3(0, 2.2 + 0.25 * sin(_t * 0.4), -0.35 + 0.12 * sin(_t * 1.9))


func _fly(b: Dictionary, dt: float) -> void:
	var craft: Node3D = b.craft
	var hot := 0.0
	if b.t < 0.0:   # standing on its mat, the cloth nodding in the air
		craft.position = b.home
		craft.rotation = Vector3(0, b.yaw, 0)
		(b.cloth[0] as Node3D).rotation = Vector3(0.016 * sin(_t * 0.7 + b.yaw), 0, 0.016 * sin(_t * 0.53 + b.yaw * 2.0))
		hot = 1.0 if fmod(_t + b.yaw * 9.0, 23.0) < 1.4 and fine() else 0.0
	else:
		if b.wait > 0.0:
			b.wait -= dt
		else:
			b.t += dt * _swift
		var was := craft.position
		craft.position = at(b, minf(b.t, whole()))
		craft.rotation = Vector3(0.012 * sin(b.t * 0.6), b.yaw + 0.0, 0.012 * sin(b.t * 0.45))
		var climbing := craft.position.y > was.y + 0.2 * dt
		hot = 1.0 if climbing and fmod(b.t, 5.0) < 3.2 or fmod(b.t, 11.0) < 1.3 else 0.0
		if b.who == "you" and player:
			hot = _ride(b, dt, hot)
		if b.t >= whole():
			if b.who == "you":
				_step_out(b)
			else:
				b.t = -1.0
				b.who = ""
	if hot > 0.5 and b.burn < 0.05 and (b.who == "you" or not _roar.playing):
		_roar.global_position = craft.global_position + Vector3.UP * 2.5
		_roar.volume_db = -9.0 if b.who == "you" else 0.0
		_roar.pitch_scale = randf_range(0.94, 1.06)
		_roar.play()
	b.burn = move_toward(b.burn, hot, dt / (0.18 if hot > b.burn else 0.5))
	var flick: float = b.burn * (0.9 + 0.1 * sin(_t * 31.0))
	b.flame.visible = b.burn > 0.03
	b.flame.scale = Vector3(1.0, 0.35 + 0.75 * flick, 1.0)
	var night := Fair.dusk(_hour)
	b.lamp.light_energy = 2.2 * flick + 0.7 * night   # after dark a lantern hangs by the burner
	b.lamp.visible = b.lamp.light_energy > 0.03
	for r: Node3D in b.ropes:
		r.visible = b.t < 0.0
	for mi: MeshInstance3D in b.cloth:
		mi.set_instance_shader_parameter("burn", lerpf(0.25, 1.0, night) * flick + 0.16 * night)


## The keeper in the basket: a step to each side to look over the rim, the burner under a click. Returns how the burner burns.
func _ride(b: Dictionary, dt: float, hot: float) -> float:
	if not is_instance_valid(player) or not player.seated:   # something else took them out of it
		_step_out(b)
		return hot
	if hud.blinking():
		pass
	elif not GameState.ui_open:
		if Input.is_action_just_pressed("interact") and b.t > 1.0:
			hud.blink(_step_out.bind(b))
		var want := Input.get_vector("left", "right", "forward", "back")
		var lean := Vector3(want.x, 0, want.y).rotated(Vector3.UP, player.global_rotation.y - b.craft.global_rotation.y)
		_sitter_pos = _sitter_pos.move_toward((_sitter_pos + Vector2(lean.x, lean.z) * 0.5).clamp(Vector2(-0.42, -0.10), Vector2(0.42, 0.32)), dt * 0.9)
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_blast = 0.7
	_blast = maxf(_blast - dt, 0.0)
	var to: Vector3 = b.craft.global_transform * Vector3(_sitter_pos.x, 0.06, _sitter_pos.y)
	player.global_position = to
	return 1.0 if _blast > 0.0 else hot


## Whoever takes a balloon up stands in its basket, not on the snow.
func _crew() -> void:
	if people == null:
		return
	var flying := up("npc")
	var i := 0
	for e in people.staff:
		if not e.get("pilot", false) or e.get("rig") == null:
			continue
		var root: Node3D = e.rig.root
		if i < flying.size():
			var craft: Node3D = flying[i].craft
			if not e.get("away", false):
				e["away"] = true
				root.visible = true
			root.global_transform = Transform3D(Basis(Vector3.UP, craft.global_rotation.y).scaled(root.scale), craft.global_transform * Vector3(0.3, 0.07, 0.08))
			people._pose(e.rig, [0.0, 0.0], [0.0, 0.0], [-0.9, -0.2], [-0.7, -0.5])
			people._wave(e.rig, 1, _t)
		elif e.get("away", false):
			e["away"] = false
			root.global_transform = Transform3D(Basis(Vector3.UP, e.yaw).scaled(root.scale), global_transform * (e.at as Vector3))
		i += 1
