class_name GoldenGuest
extends Node3D
## The golden guest (Kevin, 2027-01-02; docs/superpowers/specs/2027-01-02-golden-guest-design.md): about one plain night in eight a knock sounds different
## and gold light comes in round the door. In comes somebody famous, with supper to eat like anyone and one odd wish besides. Grant it and they toss you a
## purse of `PRIZE` coins. They are ordinary guests (guests.gd) with one need of their own (`data.wish`); this lays the gold over them and pays.
## `g.gold`: {last: the night one came, seen: who has been}. A child of Guests, in the cabin's own space. Check: check_golden_guest.gd.

const FROM := 5            ## the first night one may come, ...
const LATEST := 12         ## ... and by when the first has come
const APART := 6           ## nights between two of them
const ODDS := 0.125
const PRIZE := 100
const QUIET := 20.0        ## s beside the Maestro without a word
const NEAR := 3.2
const GOLD := Color(1.0, 0.76, 0.30)
const DOOR := Vector3(2.0, 0.0, 3.02)   ## the middle of the door's foot, just inside it
const WISHES := ["snowball", "hush", "plain"]

const WHO := [
	{"key": "gold_odalys", "name": "Duchess Odalys", "role": "Owns nine castles", "wish": "snowball", "vo": "gf2", "voice": 240, "likes": "stew", "pref": "warm",
		"trait": "shy", "carry": "suitcase",
		"look": {"tripo": "crowd11", "coat": 0x4A4A52, "trim": 0xE8D8C0, "pants": 0x2E2E38, "boots": 0x3A2A20, "skin": 0xD8A882, "hair": 0xC8C8C4, "hairStyle": "bun", "scarf": 0x5A7A4A, "glasses": true, "scale": 0.96},
		"hello": ["Good evening. I am the Duchess Odalys. Please, nobody bow. Everybody always bows."],
		"thanks": "Oh! Right on the coat! Forty years I have waited for that. Here, catch!"},
	{"key": "gold_bellamy", "name": "Maestro Bellamy", "role": "Plays to full halls", "wish": "hush", "vo": "gm2", "voice": 150, "likes": "soup", "pref": "warm",
		"trait": "sleepy", "carry": "suitcase",
		"look": {"tripo": "gentleman", "coat": 0x3A3A46, "trim": 0xE8D8C0, "pants": 0x2E2E38, "boots": 0x3A2A20, "skin": 0xE8B894, "hair": 0xC8C8C4, "hairStyle": "short", "scale": 1.0},
		"hello": ["Maestro Bellamy. Yes, that one. Every night a thousand people want a word with me."],
		"thanks": "That was the finest silence I have ever heard. Here. Catch."},
	{"key": "gold_fontaine", "name": "Chef Fontaine", "role": "Cooks for kings", "wish": "plain", "vo": "gm3", "voice": 170, "likes": "soup", "pref": "view",
		"trait": "chatty", "carry": "duffel",
		"look": {"tripo": "crowd9", "coat": 0xD9A53A, "trim": 0xE8D8C0, "pants": 0x2A2A30, "boots": 0x3A2A20, "skin": 0x9A6A4A, "hair": 0x1E1612, "hairStyle": "short", "scale": 1.02},
		"hello": ["Fontaine, chef to three kings. I have eaten gold leaf in nine countries, and it tastes of nothing."],
		"thanks": "Plain. Perfectly plain. Just like my mother's! Here, catch!"},
]

static var inst: GoldenGuest

var mgr: Guests
var _door: Node3D
var _door_light: OmniLight3D
var _porch: OmniLight3D
var _strips: Array = []
var _shine := 0.0
var _aura := {}        ## guest -> [light, sparkles]
var _going := {}       ## guests whose purse is on its way
var _t := 0.0
var _mat := ShaderMaterial.new()


# ---------------------------------------------------------------- who comes, and when

static func _g() -> Dictionary:
	if not GameState.g.get("gold") is Dictionary:
		GameState.g["gold"] = {"last": -99, "seen": []}
	return GameState.g.gold


## Is it tonight? `roll` 0..1.
static func due(night: int, roll: float) -> bool:
	if night < FROM or night - int(_g().last) < APART or GameState.n.get("event", "") in ["blizzard", "solstice"]:
		return false
	return roll < ODDS or (_g().seen as Array).is_empty() and night >= LATEST


## Tonight's: whoever has not been yet, and never the one who came last.
static func come(night: int) -> Dictionary:
	var seen: Array = _g().seen
	if seen.size() >= WHO.size():
		seen = [seen.back()]
	var d: Dictionary = WHO.filter(func(w): return not w.key in seen).pick_random().duplicate(true)
	_g().last = night
	_g().seen = seen + [d.key]
	d.gold = true
	d.character = true   # kept out of the regulars, who come back at random
	d.isStory = false
	d.catLover = false
	d.visits = 0
	return d


# ---------------------------------------------------------------- the one odd wish

static func wish_of(g: Guest) -> String:
	return String(g.data.get("wish", ""))


## A snowball hit somebody (Snowballs). True when it was the Duchess's.
static func hit(p: Node3D) -> bool:
	return p is Guest and p.state in ["sitting", "fed"] and wish_of(p) == "snowball" and p.need_done("snowball", true)


## A bowl was given (Guest.receive): the plainer the better.
static func tasted(g: Guest) -> void:
	if wish_of(g) != "plain" or not g.pending().has("plain"):
		return
	if g.tier == "plain" and not g.allergic:
		g.need_done("plain", true)
	else:
		g.needs.plain.failed = true
		g.mgr.toast("%s wanted it plainer than that." % g.data.name)


func _quiet(g: Guest, dt: float) -> void:
	if not g.pending().has("hush") or not g.talked or not g.state in ["sitting", "fed"]:
		return
	if mgr.convo.on or g.speech != null:
		g.comp_t = 0.0 if mgr.convo.on else g.comp_t
		return
	var pl := mgr.player_local()
	if not (mgr.player_seated() and mgr.player_inside() and Vector2(pl.x - g.position.x, pl.z - g.position.z).length() < NEAR):
		return
	if g.comp_t == 0.0:
		mgr.toast("You sit down by %s. Not a word now." % g.data.name)
		g.face.emote("content", 4.0)
	g.comp_t += dt
	if g.comp_t >= QUIET:
		g.need_done("hush", true)


static func how(g: Guest) -> Dictionary:
	match wish_of(g):
		"snowball":
			return {"title": "Wants a snowball thrown", "how": "Bring snow in, throw it at her"}
		"hush":
			return {"title": "Wants some quiet", "how": "Sit near him, say nothing (%d%%)" % mini(100, floori(g.comp_t / QUIET * 100.0))}
		"plain":
			return {"title": "Wants it plain", "how": "Cook with no stirring and no spices"}
	return {}


# ---------------------------------------------------------------- the gold

func _init(m: Guests = null) -> void:
	mgr = m
	name = "GoldenGuest"


func _ready() -> void:
	inst = self
	_mat.shader = load("res://shaders/gold_leak.gdshader")
	_door = Node3D.new()
	_door.position = DOOR
	add_child(_door)
	# on the floor in front of the door, and up its two sides: [size, place, turned]
	_strip(Vector2(1.5, 1.0), Vector3(0, 0.022, -0.46), Basis(Vector3.RIGHT, -PI / 2), 0.0)
	for s in [-1.0, 1.0]:
		_strip(Vector2(0.20, 2.02), Vector3(0.545 * s, 1.01, -0.05), Basis(Vector3.UP, PI), 1.0)
	_strip(Vector2(1.28, 0.16), Vector3(0, 2.03, -0.05), Basis(Vector3.UP, PI), 2.0)
	_door_light = _light(Vector3(0, 0.22, -0.30), 2.0)
	_porch = _light(Vector3(0, 1.5, 0.75), 2.6)
	_door.visible = false


func _exit_tree() -> void:
	if inst == self:
		inst = null


func _strip(size: Vector2, at: Vector3, b: Basis, kind: float) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.transform = Transform3D(b, at)
	m.material_override = _mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_instance_shader_parameter("kind", kind)
	_door.add_child(m)
	_strips.append(m)


func _light(at: Vector3, far: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = GOLD
	l.omni_range = far
	l.light_specular = 0.2
	l.position = at
	_door.add_child(l)
	return l


func _process(dt: float) -> void:
	_t += dt
	var out := false
	for g: Guest in mgr.guests:
		if not g.data.get("gold", false):
			continue
		if g.state == "knocking":
			out = true
		elif g.state == "arriving" and _shine == 1.0:   # the door opens on them
			Sfx.play(Sfx.either("gold_enter", "chime_soft"), g.global_position)
		_wear(g, dt)
		if g.state in ["sitting", "fed"]:
			_quiet(g, dt)
		var w := wish_of(g)
		if g.needs.has(w) and g.needs[w].done and int(g.get_meta("purse", 0)) == 0 and not _going.has(g):
			_going[g] = true
			_thank(g)
	for g in _aura.keys():
		if not is_instance_valid(g):
			_aura.erase(g)
	_shine = move_toward(_shine, 1.0 if out else 0.0, dt / (0.9 if out else 0.5))
	_door.visible = _shine > 0.0
	if _door.visible:
		var b := _shine * (0.86 + 0.10 * sin(_t * 2.1) + 0.04 * sin(_t * 5.3))
		_mat.set_shader_parameter("power", b)
		_door_light.light_energy = 1.1 * b
		_porch.light_energy = 1.5 * b


## The gold about them: a soft light of their own and a few slow sparks, till they are asleep.
func _wear(g: Guest, dt: float) -> void:
	if not _aura.has(g):
		var l := OmniLight3D.new()
		l.light_color = GOLD
		l.omni_range = 2.1
		l.light_energy = 0.0
		l.position = Vector3(0, 1.95, -0.12)   # over them, so it edges hat and shoulders and leaves the face alone
		g.add_child(l)
		var s := Fx.sparks(12, 2.6, Vector2(0.34, 0.30), 0.28)
		s.position = Vector3(0, 0.5, 0)
		g.add_child(s)
		_aura[g] = [l, s]
	var on: bool = g.visible and g.state in ["knocking", "arriving", "sitting", "fed"]
	var a: Array = _aura[g]
	a[0].light_energy = move_toward(a[0].light_energy, 0.55 + 0.07 * sin(_t * 1.7) if on else 0.0, dt * 0.8)
	a[0].visible = a[0].light_energy > 0.0
	a[1].emitting = on


# ---------------------------------------------------------------- the purse

func _thank(g: Guest) -> void:
	g.face.emote("excited", 5.0)
	mgr.hearts(g, 10)
	Sfx.person("laugh", g.data, g.global_position + Vector3.UP * 1.1)
	await get_tree().create_timer(1.3).timeout
	if not is_instance_valid(g):
		return _pay(null)
	g.say(String(g.data.thanks))
	var t := 0.0
	while is_instance_valid(g) and g.speech != null and g.speech.shown < g.speech.text.length() and t < 8.0:   # "Here, catch!" comes last
		t += get_process_delta_time()
		await get_tree().process_frame
	while is_instance_valid(g) and (GameState.ui_open or HandMove.running > 0 or _hands() == null or _hands().job != "" or g.loo != null or mgr.player_local().distance_to(g.position) > 9.0 or not mgr.player_inside() and g.visible and mgr.player_local().distance_to(g.position) > 6.0):
		await get_tree().create_timer(0.3).timeout
	if not is_instance_valid(g):
		return _pay(null)
	toss(g)


func _hands() -> Hands:
	var p := mgr.player()
	return p.hands if p else null


## It flies over in an arc; your mitten is there to meet it, catches it and holds it up, and it is yours.
func toss(g: Guest) -> void:
	var purse := (load(TipJar.MODEL) as PackedScene).instantiate()
	var m: Node3D = purse.get_node("Payoff_purse").duplicate()
	m.transform = Transform3D.IDENTITY
	purse.free()
	var began := Time.get_ticks_msec()
	var from: Vector3 = g.global_position + Vector3.UP * 1.15 * g.scale.y + g.global_basis.z.normalized() * 0.35
	var h := _hands()
	var show := Transform3D(Basis(Vector3.UP, -0.25), Vector3(0.05, -0.20, -0.50))
	var catch := Transform3D(Basis(Vector3.UP, -0.25), Vector3(0.09, -0.23, -0.56))
	var fly := func() -> Transform3D:
		var q := minf(1.0, (Time.get_ticks_msec() - began) / 900.0)
		var cam := get_viewport().get_camera_3d().get_global_transform_interpolated()
		var to: Transform3D = cam * catch
		var at := from.lerp(to.origin, q) + Vector3.UP * (0.55 * 4.0 * q * (1.0 - q))
		return Transform3D(cam.basis.orthonormalized() * Basis(Vector3.RIGHT, (1.0 - q) * TAU), at)
	Sfx.play("whoosh", from, 0.6, 1.1)
	# the purse is seen on its way: it is not in your hand yet
	var way := MeshInstance3D.new()
	way.add_child(m.duplicate())
	way.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().create_tween().tween_method(func(_k: float):
		if is_instance_valid(way):
			way.global_transform = fly.call(), 0.0, 1.0, 0.9)
	add_child(way)
	way.global_transform = fly.call()
	var held := func() -> Transform3D:
		var t := (Time.get_ticks_msec() - began) / 1000.0 - 1.25
		return show.translated(Vector3(0, 0.006 * sin(t * 22.0) * exp(-maxf(t, 0.0) * 3.0), 0))
	HandMove.go(h, m, func(): return catch, held, {"out_t": 0.9, "move_t": 0.32, "arc": 0.0, "at": Vector3(0, -0.005, 0), "pose": "cradle", "palm_up": true, "keep": true, "clear": true,
		"taken": func():
			way.queue_free()
			Sfx.play(Sfx.either("gold_pay", "gift"), null, 1.0),
		"put": func(was: Transform3D):
			_pay(g)
			var gone := func() -> Transform3D: return show.translated(Vector3(0.16, -0.62, 0.18))
			var n: Node3D = m.duplicate()
			HandMove.go(h, n, held, gone, {"in_hand": true, "out_t": 1.25, "move_t": 0.5, "back_t": 0.1, "arc": 0.0, "at": Vector3(0, -0.005, 0), "pose": "cradle", "palm_up": true, "clear": true, "was": was})})


func _pay(g) -> void:
	if g != null and is_instance_valid(g):
		if int(g.get_meta("purse", 0)) == 1:
			return
		g.set_meta("purse", 1)   # kept in the night's save: quit before, and it is tossed again
	GameState.g.coins = int(GameState.g.coins) + PRIZE
	GameState.g.earned = int(GameState.g.get("earned", 0)) + PRIZE
	get_tree().call_group("hud", "coin_fly", PRIZE)
	mgr.toast("A purse of %d coins!" % PRIZE)
