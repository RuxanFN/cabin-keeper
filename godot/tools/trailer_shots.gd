extends Node
## Films the Steam trailer's shots as numbered 1080p JPGs, 60 to the second:
## `TR_ONLY=makeover,skillet godot --path godot --audio-driver Dummy --resolution 1920x1080 --fixed-fps 60 --disable-vsync -- --inn --trailer-shots <existing dir> --gfx 2`
## One copy of the game at a time (two fill the graphics memory). TR_STILL=1 saves three small pictures a shot instead, to choose angles.
## The pads are played by check_treats.gd's hand; guests and Biscuit are placed. How the film is cut: docs/Notes/Steam trailer.md.

const Check := preload("res://scripts/check_treats.gd")
const UPS := ["insul", "windows", "hearth", "stove", "bigpot", "pot2", "spices", "cookies", "sugarcookie", "snickerdoodle", "gingerbread", "kettle2", "skillet", "toastfork", "bread", "pie",
	"coffee", "cot", "bench", "loft", "potty2", "nookfire", "nookquiet", "nookview", "innsign", "feeder", "telescope", "sauna", "quilts", "path", "sled", "candles", "plants", "paintings", "garland", "catbed"]
const DT := 1.0 / 60.0

var dir := ""
var inn: Node3D
var gs: Guests
var p: Node3D
var cat: Cat
var cam: Camera3D
var fill: OmniLight3D
var still := OS.get_environment("TR_STILL") != ""
var only := OS.get_environment("TR_ONLY").split(",", false)
var _jobs: Array[Thread] = []
var _guests: Array[Guest] = []


func want(keys: Array) -> bool:
	return only.is_empty() or keys.any(func(k): return k in only)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, secs := 90.0) -> void:
	var t := 0.0
	while not ok.call() and t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
	if t >= secs:
		print("SHOT gave up waiting")


func _save(key: String, k: int, n: int) -> void:
	await RenderingServer.frame_post_draw
	if still and k not in [int(n * 0.12), int(n * 0.5), int(n * 0.88)]:
		return
	var img := get_viewport().get_texture().get_image()
	if k == 0:
		print("SHOT ", key, " ", img.get_size())
	var path := dir.path_join("%s_%04d.jpg" % [key, k])
	var th := Thread.new()
	th.start(func():   # the lambda holds the image; bind() would not
		if still:
			img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
		img.save_jpg(path, 0.96))
	_jobs.append(th)
	if _jobs.size() > 12:
		_jobs.pop_front().wait_to_finish()


## The camera eases from a to b as its gaze goes from c to d, all in the inn's space. `focus` m is sharp and `blur` softens the
## rest; `warm` is a soft amber light by the camera (or at `lamp`); `tick(t)` runs every frame.
func take(key: String, secs: float, a: Vector3, b: Vector3, c: Vector3, d: Vector3, fov: float, focus: float, blur: float, light := 1.0, warm := 0.0, tick := Callable(), lamp = null) -> void:
	if not want([key]):
		return
	p.hands.set_shown(false)
	Film.photo = {"blur": blur, "focus": focus, "light": light}
	fill.light_energy = warm
	fill.position = lamp if lamp != null else a.lerp(b, 0.5) + Vector3(0, 0.5, 0)
	cam.fov = fov
	cam.make_current()
	var n := int(secs * 60)
	for k in range(-14, n):
		var s := smoothstep(-0.25, 1.25, maxf(k, 0) / n)
		if tick.is_valid():
			tick.call(maxf(k, 0) / 60.0)
		cam.look_at_from_position(inn.to_global(a.lerp(b, s)), inn.to_global(c.lerp(d, s)))
		if k >= 0:
			await _save(key, k, n)
		else:
			await RenderingServer.frame_post_draw
	fill.light_energy = 0.0
	Film.photo = {}


## The keeper's own eyes, standing at `at` and looking at `to` (the inn's space); `tick(t)` plays the pad. `lean` m closer over the shot.
func eyes(key: String, secs: float, at: Vector3, to: Vector3, tick := Callable(), warm := 0.0) -> void:
	if not want([key]):
		return
	Film.photo = {}
	stand(at, to)
	p.cam.make_current()
	fill.light_energy = warm
	fill.position = at + Vector3(0, 1.9, 0)
	var n := int(secs * 60)
	for k in range(-30, n):
		if k >= 0 and tick.is_valid():
			tick.call(k / 60.0)
		p.cam.rotation.x += 0.00035 * sin(k * 0.03)
		if k >= 0:
			await _save(key, k, n)
		else:
			await RenderingServer.frame_post_draw
	fill.light_energy = 0.0


func stand(at: Vector3, to: Vector3) -> void:
	p.global_position = inn.to_global(at)
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	var v := to - (at + Vector3(0, 1.55, 0))
	p.rotation.y = inn.global_rotation.y + atan2(-v.x, -v.z)
	p.cam.rotation.x = atan2(v.y, Vector2(v.x, v.z).length())


func pose(at: Vector3, how: String, face: float) -> void:
	cat.carried = false
	cat.path = []
	cat.hop = {}
	cat.following = false
	cat.dyn = {}
	cat.position = at
	cat.face = face
	cat.rotation.y = face
	cat.spot = "floor"
	cat.rig.p = CatRig.POSES[how].duplicate()
	hush(how, null)
	await _wait(0.8)


func hush(how: String, look) -> void:
	cat.pet_t = 0.0
	cat.act = ""
	cat.pose = how
	cat.timer = 999.0
	if look != null:
		cat.look_to = look
		cat.look_t = 30.0


func hud(on: bool) -> void:
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0 and not h.is_ancestor_of(inn.get_node("Treats").pads) and not h.is_ancestor_of(inn.get_node("Cocoa").pads) and not h is Fishing.FishPad:
			h.visible = on


func all_up() -> void:
	var up := {}
	for u in UPS:
		up[u] = 1
	GameState.g.up = up
	GameState.g.gifts["record"] = true
	GameState.g.gifts["rug"] = true
	inn.dress.refresh()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _wait(6.0)
	if "--road" in OS.get_cmdline_user_args():
		await _drive()
		_finish()
		return
	inn = get_parent().get_node("Inn")
	gs = get_tree().get_first_node_in_group("guests_mgr")
	p = get_tree().get_first_node_in_group("player")
	cat = inn.get_children().filter(func(c): return c is Cat)[0]
	cam = Camera3D.new()
	cam.near = 0.025
	cam.far = p.cam.far
	add_child(cam)
	fill = OmniLight3D.new()
	fill.omni_range = 5.0
	fill.light_color = Color(1.0, 0.84, 0.68)
	fill.light_energy = 0.0
	inn.add_child(fill)
	GameState.g["tutDone"] = true
	GameState.g.night = 9
	GameState.n = GameState.fresh_night()
	GameState.n.event = "clear"
	GameState.n.fire = 96.0
	GameState.n.handsFree = true
	NightClock.hold = 18.2
	gs.clear_guests()
	hud(false)
	for t in get_tree().get_nodes_in_group("tutorial"):
		t.set_process(false)
	var body := p.find_children("*", "KeeperBody", true, false)
	for b in body:
		b.visible = false
	p.hands.set_shown(false)
	all_up()
	stand(Vector3(2.0, 0.1, 2.4), Vector3(0, 1, 0))
	await _wait(1.5)
	for part in [_makeover, _room, _pads, _records, _biscuit, _people, _pond, _outside, _train, _town, _sled]:
		await part.call()
	_finish()


func _finish() -> void:
	for j in _jobs:
		j.wait_to_finish()
	print("TRAILER DONE")
	get_tree().quit()


# ---------------------------------------------------------------- the inn, bare to full

## [upgrades (or [finish category, id]) that go up together], one entry a beat (0.625 s): the pieces bounce in where they stand.
const YARD := [["innsign", "path"], ["telescope", "feeder"], ["sled", "potty2"]]
const BUILDS := [   # name, steps, eye a, eye b, gaze, fov
	["b_kitchen", [["cookies", "bread", "pie", "coffee", "kettle2"], ["spices", "skillet", "plants"], ["garland"]], Vector3(-0.75, 1.5, -0.75), Vector3(-0.9, 1.48, -0.9), Vector3(-2.35, 1.05, -2.75), 62.0],
	["b_hearth", [["bigpot", "gift_rug"], ["garland", "candles"], ["stove", "catbed"]], Vector3(0.75, 1.35, 0.35), Vector3(0.75, 1.32, 0.2), Vector3(0.7, 0.85, -2.5), 64.0],
	["b_corner", [["stove"], ["catbed"], ["nookfire", "gift_record"], ["nookquiet"]], Vector3(1.0, 1.65, 0.1), Vector3(1.1, 1.6, 0.0), Vector3(2.75, 0.85, -2.5), 62.0],
	["b_bed", [["quilts"], ["loft", "paintings"], ["windows"]], Vector3(0.75, 1.55, 1.35), Vector3(0.85, 1.55, 1.3), Vector3(3.4, 1.15, 0.1), 64.0]]
## finishes on the beat, the same view: walls, floor, cushions, curtains
const PAINT := [{}, {"walls": "white", "floor": "birch", "fabric": "lake", "curt": "lake", "soft": "lake"}, {"walls": "cedar", "floor": "walnut", "fabric": "forest", "curt": "pine", "soft": "pine"}, {"walls": "drift", "floor": "check", "fabric": "mustard", "curt": "saffron", "soft": "saffron"}, {}]


func _grow(key: String, steps: Array, secs: float, a: Vector3, b: Vector3, c: Vector3, d: Vector3, fov: float, light: float, warm: float, lamp = null) -> void:
	if not want([key]):
		return
	GameState.g.up = {}
	GameState.g.gifts = {}
	inn.dress.refresh()
	cat.visible = false
	var full := {}
	for g in inn.dress._gated:
		full[g.node] = g.node.scale
	var born := {}
	var done := [0]
	await _wait(1.0)
	await take(key, secs, a, b, c, d, fov, 4.0, 0.0, light, warm, func(t):
		if done[0] < steps.size() and t >= 0.625 * (done[0] + 1):
			var was := {}
			for g in inn.dress._gated:
				was[g.node] = g.node.visible
			for u in steps[done[0]]:
				if u.begins_with("gift_"):
					GameState.g.gifts[u.trim_prefix("gift_")] = true
				else:
					GameState.g.up[u] = 1
			inn.dress.refresh()
			for g in inn.dress._gated:
				if g.node.visible and not was[g.node]:
					born[g.node] = t
			done[0] += 1
		for n in born:
			var u: float = clampf((t - born[n]) / 0.34, 0.0, 1.0)
			n.scale = full[n] * maxf(0.02, 1.0 - pow(1.0 - u, 3.0) * (1.0 - 2.6 * u)), lamp)
	for n in full:
		n.scale = full[n]
	cat.visible = true
	all_up()


func _makeover() -> void:
	stand(Vector3(3.3, 0.1, 3.0), Vector3(3, 1, 6))
	for b in BUILDS:
		await _grow(b[0], b[1], 3.6, b[2], b[3], b[4], b[4], b[5], 1.4, 0.9)
	if want(["paint"]):
		var dec := inn.get_children().filter(func(c): return c is Decor)[0] as Decor
		await pose(Vector3(0.1, 0, -1.2), "loaf", 0.5)
		var now := [-1]
		await take("paint", 4.0, Vector3(1.95, 1.7, 1.7), Vector3(1.8, 1.66, 1.6), Vector3(-1.2, 0.85, -1.6), Vector3(-1.2, 0.85, -1.6), 66, 4.0, 0.0, 1.4, 0.9, func(t):
			var i := mini(int(t / 0.625), PAINT.size() - 1)
			if i != now[0]:
				now[0] = i
				dec.state().sel.clear()
				dec.state().sel.merge(PAINT[i])
				dec.apply())
		dec.state().sel.clear()
		dec.apply()
	if want(["yardgrow"]):
		get_tree().root.find_children("*", "Birds", true, false)[0].visible = false
		NightClock.hold = 17.6
		stand(Vector3(-9, 0.3, 14), Vector3(0, 1, 0))
		await _wait(1.0)
		await _grow("yardgrow", YARD, 5.0, Vector3(1.55, 1.6, 14.7), Vector3(1.55, 1.6, 14.4), Vector3(1.5, 1.95, 5.5), Vector3(1.5, 1.95, 5.5), 54.0, 1.6, 0.0)
		NightClock.hold = 18.2


# ---------------------------------------------------------------- the inn with everything in it

func _room() -> void:
	if not want(["wide", "kitchen", "corner", "loft", "nook", "hearth", "table"]):
		return
	stand(Vector3(3.5, 0.1, 3.4), Vector3(3, 1, 6))
	await pose(Vector3(0.1, 0, -1.2), "loaf", 0.5)
	await take("wide", 5, Vector3(2.5, 2.0, 2.6), Vector3(1.6, 1.75, 2.0), Vector3(-0.9, 0.8, -1.5), Vector3(-0.8, 0.9, -1.6), 66, 4.0, 0.0, 1.45, 1.0)
	await take("kitchen", 4, Vector3(-0.9, 1.45, -0.9), Vector3(-1.7, 1.4, -1.05), Vector3(-2.2, 1.0, -2.8), Vector3(-2.75, 1.0, -2.8), 58, 1.9, 0.12, 1.3, 0.8)
	await take("hearth", 4, Vector3(0.9, 1.05, -0.6), Vector3(0.4, 0.95, -0.75), Vector3(0.3, 0.55, -2.5), Vector3(0.25, 0.6, -2.5), 60, 1.8, 0.12, 1.15, 0.3)
	await take("corner", 4, Vector3(2.0, 1.6, -0.5), Vector3(2.25, 1.5, -0.8), Vector3(3.4, 1.2, -2.7), Vector3(3.4, 1.15, -2.7), 60, 2.2, 0.12, 1.3, 0.8)
	await take("loft", 4, Vector3(0.6, 1.5, 1.4), Vector3(0.9, 1.85, 1.3), Vector3(3.4, 1.4, 0.3), Vector3(3.4, 1.8, 0.2), 62, 2.8, 0.1, 1.3, 0.9)
	await pose(Cat.BASKET_AT + Vector3(-0.02, 0.222, 0.14).rotated(Vector3.UP, Cat.BASKET_YAW), "sleep", Cat.BASKET_YAW)
	await take("nook", 4, Vector3(2.15, 0.95, -1.15), Vector3(2.2, 0.8, -1.35), Vector3(2.4, 0.35, -2.5), Vector3(2.45, 0.32, -2.5), 50, 1.4, 0.3, 0.85, 0.12, func(_t): hush("sleep", null))


# ---------------------------------------------------------------- the mini-games, from the keeper's eyes

func _pad(key: String, pad: CozyTreat, at: Vector3, skip: float, secs: float) -> void:
	if not want([key]):
		return
	var t: Treats = inn.get_node("Treats")
	pad.rng.seed = 5
	stand(Vector3(at.x, 0.1, at.z + 1.0), at)
	t.pads.open(pad, at, func(_p): pass)
	t.pads.set_process(false)
	var s := 0.0
	while s < skip:   # to the good part
		Check.hand(pad, s)
		pad.step(DT)
		if s > skip - 1.0:
			pad.draw(DT)
		s += DT
	await eyes(key, secs, Vector3(at.x, 0.1, at.z + 1.0), at, func(k):
		Check.hand(pad, skip + k)
		if not pad.done:
			pad.step(DT)
		t.pads.queue_redraw(), 0.5)
	t.pads.set_process(true)
	t.pads.close()
	t.pads.queue_redraw()   # or the closed pad stays as a white box


func _pads() -> void:
	await pose(Vector3(-3.4, 0, 2.4), "sleep", 0.0)
	await _pad("skillet", CozySkillet.new("pancakes"), Treats.SKILLET_AT, 15.7, 5.0)
	await _pad("panfish", CozySkillet.new("fish"), Treats.SKILLET_AT, 9.6, 5.0)
	await _pad("bread", CozyBread.new(), Treats.BREAD_AT, 1.0, 5.0)
	await _pad("score", CozyBread.new(true), Treats.BREAD_AT, 0.2, 4.0)
	await _pad("mallow", CozyToast.new("mallow"), Treats.FORK_AT, 3.0, 5.0)
	await _pad("cheesetoast", CozyToast.new("cheesetoast"), Treats.FORK_AT, 3.0, 5.0)
	await _pad("pie", CozyPie.new(), Treats.PIE_AT, 5.0, 8.0)
	await _pad("piecrimp", CozyPie.new(), Treats.PIE_AT, 12.0, 6.0)
	await _pad("grind", CozyCoffee.new(), Treats.COFFEE_AT, 1.0, 4.0)
	await _pad("drip", CozyCoffee.new(), Treats.COFFEE_AT, 12.4, 6.0)
	if want(["cocoa"]):
		var co: Cocoa = inn.get_node("Cocoa")
		stand(Vector3(Cocoa.KETTLE_AT.x, 0.1, Cocoa.KETTLE_AT.z + 1.0), Cocoa.KETTLE_AT)
		co.pads.start_pour(false)
		co.pads.pour.g = Vector2(0.7, 0.9)
		co.pads.pour.p = Vector2(0.77, 0.83)
		co.pads.pour.hold = false
		PadFrame.mid = true
		await eyes("cocoa", 6.0, Vector3(Cocoa.KETTLE_AT.x, 0.1, Cocoa.KETTLE_AT.z + 1.0), Cocoa.KETTLE_AT, func(_t):
			if not co.pads.pour.is_empty():
				co.pads.pour.hold = co.pads.pour.fill < 0.74, 0.4)
		PadFrame.mid = false
		co.pads.pour_hold = 0.0
		co.pads.drop = {}
		GameState.n["cup"] = false
		GameState.n["handsFree"] = true
	if want(["soup"]):
		var cook: Cooking = inn.get_node("Cooking")
		GameState.n.merge({"pot": "cooking", "potDish": "soup", "potCount": 3, "cook": 0.3}, true)
		stand(Vector3(0.38, 0.1, -1.0), Cooking.POT_AT)
		await _wait(0.6)
		cook.stir.grab(true)
		await eyes("soup", 5.0, Vector3(0.38, 0.1, -1.0), Cooking.POT_AT, func(t):
			if not cook.stir.stir.is_empty():
				cook.stir.stir.cx = 22.0 * cos(t * TAU * 0.55)
				cook.stir.stir.cy = 22.0 * sin(t * TAU * 0.55))
		cook.stir.release()


# ---------------------------------------------------------------- the record player

func _records() -> void:
	if not want(["vinyl", "shelf"]):
		return
	var v: Vinyl = inn.get_node("Vinyl")
	stand(Vector3(2.9, 0.1, -1.3), Vector3(3.3, 1.4, -2.8))
	p.cam.make_current()
	Film.photo = {}
	fill.position = Vector3(2.3, 1.9, -0.9)
	fill.light_energy = 0.7
	if want(["shelf"]):
		v.use_shelf(p)
		await _wait(1.5)
		for k in 210:
			if k in [30, 68, 106, 144]:
				v.flip(1)
			hud(false)
			await _save("shelf", k, 210)
		v._close()
		await _until(func(): return v._view == 0.0)
	if want(["vinyl"]):
		GameState.g["platter"] = ""
		GameState.n["vinyl"] = "Red Sled"
		v.use_player(p)
		await _until(func(): return v._view >= 1.0)
		for k in 480:
			if v.deck.t == v.deck.goal and v.deck.t in [1.0, 2.0, 3.0] and v.deck.open:
				v.deck.press()
			hud(false)
			await _save("vinyl", k, 480)
		v._close()
		GameState.n["vinyl"] = ""
		await _until(func(): return v._view == 0.0)
	fill.light_energy = 0.0
	GameState.ui_open = false


# ---------------------------------------------------------------- Biscuit

func _biscuit() -> void:
	if not want(["petclose", "kittens", "window"]):
		return
	stand(Vector3(3.3, 0.1, 3.2), Vector3(3, 1, 6))
	if want(["window"]):
		await pose(Vector3(-3.87, 1.01, 0.35), "sit", 1.0)
		await take("window", 4, Vector3(-2.65, 1.5, 1.15), Vector3(-2.85, 1.42, 0.95), Vector3(-3.85, 1.24, 0.35), Vector3(-3.85, 1.25, 0.35), 42, 1.4, 0.4, 1.2, 0.5, func(t):
			hush("sit", Vector3(-8, 1.6, 0.2) if t < 1.3 else Vector3(-2.7, 1.5, 1.1)))
	if want(["petclose"]):
		await pose(Vector3(-0.2, 0, -1.0), "sit", -0.95)
		get_tree().create_timer(0.5).timeout.connect(func(): cat.pet())
		await take("petclose", 5, Vector3(0.72, 0.66, 0.0), Vector3(0.5, 0.55, -0.2), Vector3(-0.2, 0.27, -1.0), Vector3(-0.2, 0.28, -1.0), 40, 1.3, 0.35, 1.0, 0.18, func(_t):
			cat.face = -0.95
			cat.rotation.y = -0.95
			cat.pose = "sit"
			cat.act = "")
	if want(["kittens"]):
		GameState.g.kittens = 2
		await pose(Vector3(-0.2, 0, -1.25), "loaf", 0.6)
		cat.sync_kittens()
		for i in 2:
			cat.kittens.list[i].o.position = [Vector3(-0.52, 0, -0.72), Vector3(0.33, 0, -1.27)][i]
			cat.kittens.list[i].face = [-0.75, -1.3][i]
		await take("kittens", 4, Vector3(0.72, 0.52, 0.0), Vector3(0.55, 0.42, -0.2), Vector3(-0.17, 0.17, -1.08), Vector3(-0.17, 0.18, -1.1), 40, 1.25, 0.3, 1.0, 0.18, func(_t):
			hush("loaf", Vector3(0.75, 0.6, 0))
			for k in cat.kittens.list:
				k.goal = null
				k.wait = 99.0
				k.mode = "potter")
		GameState.g.kittens = 0
		cat.sync_kittens()


# ---------------------------------------------------------------- guests

func _people() -> void:
	if not want(["porch", "enter", "full", "eatcake", "eattoast", "eatpie", "mug", "lap", "sleepers"]):
		return
	await pose(Vector3(0.1, 0, -1.15), "loaf", 0.6)
	stand(Vector3(3.5, 0.1, 3.4), Vector3(3, 1, 6))
	GameState.n["open"] = true
	for i in 4:
		var d := gs.generic_guest()
		d.look.tripo = ["librarian", "lumberjack", "traveler", "countrygirl"][i]
		d.look.scale = 1.0
		d.look.h = 1.0
		d.erase("kid")
		d.erase("odd")
		d.carry = ["suitcase", "duffel", "basket", null][i]
		var g := gs.add_guest(d, i)
		g.avoid = null
		g.knock_at = gs.now + 2.0 * i
		_guests.append(g)
	get_tree().process_frame.connect(func():
		for g in _guests:
			if is_instance_valid(g) and is_instance_valid(g.bubble):
				g.bubble.visible = false)
	await _wait(3.0)
	Engine.time_scale = 4.0
	await _until(func(): return _guests.all(func(g): return g.state == "knocking"), 160.0)
	Engine.time_scale = 1.0
	await take("porch", 5, Vector3(4.3, 1.6, 7.6), Vector3(3.7, 1.5, 6.9), Vector3(2.0, 1.25, 4.4), Vector3(1.95, 1.25, 4.3), 56, 3.0, 0.15, 1.25, 1.0)
	await pose(Vector3(-0.3, 0, -0.75), "sit", 0.6)   # well away from the door and its swing
	var fire := get_tree().get_first_node_in_group("fire")
	GameState.n["doorOpen"] = true
	fire._door_swing.keeper_open = true
	await _until(func(): return fire._door_swing.hinge.rotation.y >= DoorSwing.OPEN)   # wide open before anyone steps in
	print("SHOT porch ", _guests.map(func(g): return g.position))
	for g in _guests.slice(1):   # the others wait clear of the doorway
		g.position += Vector3(-0.75, 0, 0.35)
	_guests[0].arrive_knocking(0)
	_clear_door(_guests[0])
	await take("enter", 5, Vector3(1.85, 1.5, -0.55), Vector3(1.9, 1.45, -0.3), Vector3(2.0, 1.2, 3.1), Vector3(2.0, 1.2, 3.0), 56, 3.0, 0.1, 1.4, 1.0, func(_t): _door_gap())
	print("SHOT closest to the door leaf %.2f, the post %.2f, another guest %.2f" % [gap, jamb, near])
	Engine.time_scale = 4.0
	for g in _guests:
		if g.state == "knocking":
			g.arrive_knocking(_guests.find(g))
			_clear_door(g)
	await _until(func(): return _guests.all(func(g): return g.state == "sitting"), 90.0)
	Engine.time_scale = 1.0
	fire.set_door(false)
	await _until(func(): return fire._door_swing.hinge.rotation.y == 0.0)
	print("SHOT guests seated ", _guests.map(func(g): return g.state))
	await pose(Vector3(-0.1, 0, -1.2), "loaf", 0.4)
	await take("full", 5, Vector3(2.4, 1.95, 2.5), Vector3(1.4, 1.65, 1.8), Vector3(-0.9, 0.85, -1.2), Vector3(-0.75, 0.85, -1.3), 70, 3.6, 0.06, 1.45, 1.0)
	for d in [["eatcake", 0, "pancakes", Vector3(-0.05, 1.45, -2.0), Vector3(0.15, 1.4, -1.9), Vector3(1.37, 1.22, -0.93)], ["eattoast", 2, "pancakes", Vector3(-0.35, 1.3, 1.0), Vector3(-0.6, 1.25, 1.1), Vector3(-1.4, 1.05, 2.45)], ["eatpie", 1, "panfish", Vector3(-1.85, 1.3, 0.75), Vector3(-2.05, 1.25, 0.6), Vector3(-3.42, 1.0, -0.1)]]:
		if want([d[0], "mug", "lap", "sleepers"]):
			GameState.n["treat"] = {"k": d[2], "left": 1, "q": "perfect"}
			print("SHOT gave ", d[2], " ", inn.get_node("Treats").give(_guests[d[1]]))
			GameState.n["treat"] = {}
			await _wait(1.2)
			await take(d[0], 4, d[3], d[4], d[5], d[5], 50, 1.75, 0.25, 1.15, 0.5, Callable(), d[5].lerp(d[4], 0.55) - Vector3(0, 0.45, 0))
	if not want(["lap", "sleepers"]):
		return
	for g in _guests:
		if g.state == "sitting":
			g.receive("soup", {"dish": "soup", "tier": "good", "ings": []})
		for k in g.needs:
			g.need_done(k, true)
	Engine.time_scale = 4.0
	await _until(func(): return _guests[1].lying, 120.0)
	NightClock.hold = 22.0
	Engine.time_scale = 1.0
	await _wait(5.0)
	var st: Dictionary = gs.seat(0)
	var fw := Vector3(sin(st.ry), 0, cos(st.ry))
	await pose(Vector3(st.p.x, 0, st.p.z) + fw * 0.32 + Vector3(0, 0.62, 0), "sleep", atan2(-fw.x, -fw.z))
	await take("lap", 5, Vector3(-0.05, 1.45, -2.0), Vector3(0.12, 1.4, -1.9), Vector3(1.3, 1.1, -0.97), Vector3(1.3, 1.08, -0.97), 50, 1.75, 0.3, 1.0, 0.3, func(_t): hush("sleep", null))
	gs.clear_guests()
	_guests.clear()


## The way in cuts across the end of the open door (Guests.SEATS' first `via`): walk past it first, then turn.
const DOOR_X := 2.02   # the middle of the doorway, which is 1.1 m wide
var jamb := 9.0
var near := 9.0


## In through the middle: past the open leaf on one side and the post on the other.
func _clear_door(g: Guest) -> void:
	g.path = [g.path[0], Vector3(DOOR_X, 0, 3.8), Vector3(DOOR_X, 0, 3.0), Vector3(2.14, 0, 2.6), Vector3(2.14, 0, 1.2)] + g.path.slice(2)


var gap := 9.0
## How near anyone's middle comes to the open leaf (1.1 m wide), in m: a guest is about 0.3 m to the shoulder.
func _door_gap() -> void:
	var h: Node3D = get_tree().get_first_node_in_group("fire")._door_swing.hinge
	for o in _guests + [cat]:
		var at := h.to_local(o.global_position)
		gap = minf(gap, Vector2(at.x - clampf(at.x, 0.0, 1.1), at.z).length())
	var p := _guests[0].position
	if absf(p.z - 3.15) < 0.35:
		jamb = minf(jamb, minf(p.x - 1.45, 2.55 - p.x))
	for o in _guests.slice(1):
		near = minf(near, p.distance_to(o.position))


# ---------------------------------------------------------------- the pond

func _pond() -> void:
	if not want(["cast", "reel", "catch"]):
		return
	var pond: Pond = inn.get_node("Pond")
	var f: Fishing = pond.fishing
	NightClock.hold = 16.6
	GameState.g["hasRod"] = true
	GameState.g["fishTold"] = true
	GameState.n["sel"] = "rod"
	GameState.n["handsFree"] = false
	f.find_chance = 0.0
	p.hands.set_shown(true)
	p.global_position = pond.to_global(Vector3(Pond.DOCK_X, 0.3, Pond.DOCK1 + 0.4))
	p.rotation.y = pond.global_rotation.y
	p.cam.rotation.x = -0.16
	p.cam.make_current()
	await _wait(1.5)
	f.press_or_cast()
	for k in 110:
		await _save("cast", k, 110)
	await _until(func(): return f.phase == "wait")
	f.t = 0.0
	f.bite_at = 0.0
	await _until(func(): return f.phase == "bite")
	f.fish = "golden"
	f.press()
	f.autopilot = true
	for k in 200:
		await _save("reel", k, 200)
	f.prog = maxf(f.prog, 0.93)
	for k in 260:
		f.tension = minf(f.tension, 0.6)
		await _save("catch", k, 260)
	f.autopilot = false
	p.hands.set_shown(false)
	GameState.n["handsFree"] = true


# ---------------------------------------------------------------- outside

var aurora := 0.0
var sky_at := 0.0   # the moment of the northern lights: they come and go


func _outside() -> void:
	if not want(["arrive", "yard", "sauna", "pit", "plane", "aurora", "endcard", "night2day"]):
		return
	stand(Vector3(-12, 0.3, 14), Vector3(0, 1, 0))
	GameState.n.wood = 2
	for b in inn.find_children("*", "", true, false):
		if b is Bonfire:
			b.light_it()
	NightClock.hold = 17.7
	await _wait(2.0)
	await take("arrive", 6, Vector3(3.6, 3.4, 26.0), Vector3(2.2, 2.1, 17.5), Vector3(0.6, 2.4, 3.0), Vector3(0.4, 2.0, 3.0), 52, 14.0, 0.0, 1.45)
	await take("yard", 5, Vector3(1.0, 1.7, 14.0), Vector3(1.6, 1.6, 12.4), Vector3(2.2, 1.9, 5.0), Vector3(2.0, 1.9, 5.0), 62, 6.0, 0.0, 1.5)
	await take("sauna", 5, Vector3(-1.6, 1.8, -10.6), Vector3(-2.2, 1.6, -9.8), Vector3(-6.3, 1.1, -6.2), Vector3(-6.3, 1.1, -6.2), 52, 6.0, 0.05, 1.8, 0.8, Callable(), Vector3(-4.0, 1.6, -7.6))
	NightClock.hold = 25.0
	await _wait(1.5)
	await pose(Vector3(5.0, 0.05, -6.9), "sit", 0.9)
	await take("pit", 5, Vector3(8.0, 1.05, -8.2), Vector3(7.6, 0.95, -7.8), Vector3(5.6, 0.6, -5.9), Vector3(5.6, 0.65, -5.9), 46, 3.0, 0.2, 1.15)
	if want(["plane"]):
		NightClock.hold = 16.4
		await _wait(1.5)
		var planes := get_parent().get_node("Planes") as Planes
		var eye := inn.to_global(Vector3(3, 1.7, 13.0))
		planes.send(eye, Planes.ADS[0], Planes.KINDS[0])
		planes.flying.at = Planes.REACH - 45.0
		planes._fly(0.0)
		cam.fov = 48
		cam.make_current()
		for k in range(-10, 330):
			if planes.flying.is_empty():
				break
			var l: Array = planes.flying.letters
			var mid: Vector3 = l[l.size() / 2][0].global_position if l.size() > 0 else planes.flying.plane.global_position
			cam.look_at_from_position(eye, mid.lerp(planes.flying.plane.global_position, 0.6))
			if k >= 0:
				await _save("plane", k, 330)
			else:
				await RenderingServer.frame_post_draw
	var sky: NightSky = get_tree().root.find_children("*", "NightSky", true, false)[0]
	RenderingServer.frame_pre_draw.connect(func():
		if aurora > 0.0:
			sky._mat.set_shader_parameter("uAurora", 2.6 * aurora)
			sky._mat.set_shader_parameter("uTimeS", sky_at))
	await take("night2day", 5, Vector3(1.6, 1.6, 14.5), Vector3(1.25, 2.0, 16.0), Vector3(1.0, 3.6, 3.0), Vector3(1.0, 4.0, 3.0), 62, 14.0, 0.0, 1.2, 0.0, func(t): NightClock.hold = 26.6 + 4.6 * smoothstep(0.0, 1.0, t / 4.4))
	get_tree().root.find_children("*", "Birds", true, false)[0].visible = false   # one on the gatepost would look as big as the door
	if OS.has_environment("TR_SKY"):   # look for a good moment
		NightClock.hold = 25.0
		aurora = 1.0
		await _wait(1.5)
		for i in 16:
			var i_at := i * 45.0
			await take("sky%03d" % i_at, 0.1, Vector3(0.9, 2.3, 17.0), Vector3(0.9, 2.3, 17.0), Vector3(1.0, 6.0, 3.0), Vector3(1.0, 6.0, 3.0), 64, 14.0, 0.0, 1.45, 0.0, func(_t): sky_at = i_at)
		return
	sky_at = float(OS.get_environment("TR_SKY_AT"))
	NightClock.hold = 16.7
	await _wait(1.5)
	await take("endcard", 11.5, Vector3(1.6, 1.6, 12.6), Vector3(0.9, 2.3, 17.0), Vector3(1.0, 5.0, 3.0), Vector3(1.0, 6.0, 3.0), 64, 14.0, 0.0, 1.45, 0.0, func(t):   # the sun goes down, the aurora comes up
		NightClock.hold = 16.7 + 8.3 * smoothstep(0.0, 1.0, t / 2.6)
		sky_at += 1.0 / 60.0
		aurora = smoothstep(1.7, 3.2, t))
	aurora = 0.0
	NightClock.hold = 18.2


# ---------------------------------------------------------------- the valley train

func _train() -> void:
	if not want(["burst", "beside", "wheels", "bridge", "onboard", "highway"]):
		return
	var w: Node = get_parent().get_node("World")
	await _until(func(): return w.road != null)
	await _wait(3.0)
	w.road.visible = true
	NightClock.hold = 19.6
	GameState.n.event = "clear"
	var tr := get_tree().root.find_child("ValleyTrain", true, false) as ValleyTrain
	tr._hold_at = 1.0
	tr.dir = 1
	tr.start(true)
	await _wait(1.0)
	# name, seconds, the train's front at the start (m past the mouth), eye and gaze as [m along, m out, m up] at the start and end, fov
	# `along` is from the front of the train if `ride`, else from the mouth
	for s in [["burst", 5.0, -14.0, false, [47.0, 9.0, 3.2], [44.0, 8.5, 2.6], [2.0, 0.0, 2.0], [10.0, 0.0, 2.2], 44.0],
			["beside", 5.0, 210.0, true, [16.0, 13.0, 3.0], [9.0, 11.0, 2.6], [-9.0, 0.0, 2.0], [-8.0, 0.0, 2.0], 48.0],
			["wheels", 4.0, 260.0, true, [3.5, 5.2, 1.0], [1.0, 4.8, 1.1], [-7.0, 0.0, 1.6], [-8.0, 0.0, 1.7], 52.0],
			["onboard", 4.0, 300.0, true, [-34.0, 9.0, 4.0], [-24.0, 9.0, 3.4], [-6.0, 0.0, 2.0], [-6.0, 0.0, 2.0], 50.0],
			["bridge", 7.0, 230.0, false, [262.0, 62.0, -3.0], [268.0, 52.0, 1.0], [222.0, 0.0, -3.0], [255.0, 0.0, -1.0], 50.0]]:
		if not want([s[0]]):
			continue
		NightClock.hold = 17.75 if s[0] == "bridge" else 19.6
		await _wait(1.0)
		var n := int(s[1] * 60)
		cam.fov = s[8]
		cam.make_current()
		Film.photo = {"blur": 0.0, "focus": 20.0, "light": 1.3}
		for k in range(-150, n):   # the lead-in fills its trail of steam
			var u: float = tr.mouths.x + s[2] + k * DT * ValleyTrain.SPEED
			tr.u = u
			tr._place()
			var e := smoothstep(0.0, 1.0, maxf(k, 0) / n)
			var base: float = (tr.mouths.x + s[2] + maxf(k, 0) * DT * ValleyTrain.SPEED) if s[3] else tr.mouths.x
			var eye := _by(tr, base, s[4], s[5], e)
			var to := _by(tr, base, s[6], s[7], e)
			cam.look_at_from_position(eye, to)
			if k >= 0:
				await _save(s[0], k, n)
			else:
				await RenderingServer.frame_post_draw
		Film.photo = {}


func _by(tr: ValleyTrain, base: float, a: Array, b: Array, e: float) -> Vector3:
	var s := clampf(base + lerpf(a[0], b[0], e), 1.0, tr.track_s[-1] - 3.0)
	var side := (tr.point(s + 2.0) - tr.point(s - 2.0)).cross(Vector3.UP).normalized()
	return tr.to_global(tr.point(s) + side * lerpf(a[1], b[1], e) + Vector3.UP * lerpf(a[2], b[2], e))


# ---------------------------------------------------------------- the town at dusk, in each building's own space

const TOWN := [   # name, building, eye a, eye b, gaze a, gaze b, fov, hour, light
	["cinema", "Cinema", Vector3(-7.5, 1.6, 11.5), Vector3(-4.5, 1.7, 8.5), Vector3(1.0, 3.6, 0), Vector3(0.6, 3.8, 0), 58.0, 18.4, 1.3],
	["pizza", "Pizza", Vector3(5.5, 1.6, 9.5), Vector3(3.6, 1.6, 7.6), Vector3(-0.5, 2.2, 0), Vector3(-0.5, 2.2, 0), 56.0, 18.2, 1.4],
	["burger", "Burger", Vector3(-6.0, 1.6, 12.0), Vector3(-3.6, 1.6, 10.0), Vector3(0.5, 2.2, 0), Vector3(0.5, 2.2, 0), 58.0, 18.4, 1.35],
	["pets", "Pets", Vector3(-1.6, 1.6, -1.2), Vector3(-0.8, 1.55, -1.8), Vector3(0.6, 1.2, -5.0), Vector3(0.6, 1.2, -5.0), 60.0, 17.0, 1.15],
	["music", "Music", Vector3(-1.2, 1.6, -1.0), Vector3(-0.6, 1.55, -1.5), Vector3(0.6, 1.4, -5.0), Vector3(0.6, 1.4, -5.0), 60.0, 17.0, 1.15],
	["records", "Records", Vector3(0.2, 1.65, -0.5), Vector3(0.3, 1.6, -1.2), Vector3(0.4, 1.3, -4.6), Vector3(0.6, 1.3, -4.6), 60.0, 17.0, 1.15],
	["arcade", "Arcade", Vector3(3.4, 1.6, 11.0), Vector3(1.8, 1.6, 8.0), Vector3(-0.4, 2.4, 0), Vector3(-0.4, 2.4, 0), 56.0, 19.0, 1.3],
	["square", "", Vector3(53, 2.9, -6), Vector3(58, 2.2, -10), Vector3(66, 3.3, -22), Vector3(66, 3.3, -22), 54.0, 18.1, 1.4],
	["mainst", "", Vector3(-4, 2.4, -1), Vector3(3, 2.0, -1), Vector3(40, 3.2, -5), Vector3(40, 3.2, -5), 50.0, 18.1, 1.4],
	["townair", "", Vector3(20, 34, 45), Vector3(34, 27, 34), Vector3(62, 2, -16), Vector3(66, 2, -18), 58.0, 18.0, 1.4]]


func _town() -> void:
	if not want(TOWN.map(func(r): return r[0]) + ["arcplay", "arcstar", "arcpancake"]):
		return
	var w: World = get_parent().get_node("World")
	w.keep_town = true
	w._stream(World.TOWN)
	await _until(func(): return w.town != null)
	print("SHOT town: ", w.town.get_children().map(func(c): return String(c.name)))
	var life := w.town.get_node("Life") as TownLife
	stand(inn.to_local(life.to_world("square")) + Vector3(0, 0.3, 14), Vector3.ZERO)
	NightClock.hold = 16.6
	Engine.time_scale = 3.0
	await _wait(14.0)   # everyone goes where the hour has them
	Engine.time_scale = 1.0
	_no_lots()
	for r in TOWN:
		if not want([r[0]]):
			continue
		var at: Node3D = w.town if r[1] == "" else w.town.get_node(r[1])
		NightClock.hold = r[7]
		p.global_position = at.to_global(r[2] + (r[2] - r[4]).normalized() * 2.5 * Vector3(1, 0, 1)) + Vector3.UP * 0.2
		await _wait(1.6)
		Film.photo = {"blur": 0.0, "focus": 10.0, "light": r[8]}
		cam.fov = r[6]
		cam.make_current()
		for k in range(-12, 210):
			var s := smoothstep(-0.25, 1.25, maxf(k, 0) / 210.0)
			cam.look_at_from_position(at.to_global(r[2].lerp(r[3], s)), at.to_global(r[4].lerp(r[5], s)))
			if k >= 0:
				await _save(r[0], k, 210)
			else:
				await RenderingServer.frame_post_draw
		Film.photo = {}
	if want(["arcplay", "arcstar", "arcpancake"]):
		NightClock.hold = 19.0
		var a: Node3D = w.town.get_node("Arcade")
		p.global_position = a.to_global(Vector3(0, 0.4, -3.0))
		GameState.g.coins = 50
		await _wait(2.0)
		a.set_process(false)   # the cabinets are ticked here, the one that is played by its own bot
		Film.photo = {"blur": 0.0, "focus": 10.0, "light": 1.0}
		cam.fov = 42
		for v in [["arcplay", "cocoa", 6.0], ["arcstar", "star", 3.0], ["arcpancake", "pancake", 4.0]]:
			if not want([v[0]]):
				continue
			a.play(v[1])
			a._ui.visible = false
			var game: ArcadeGames.Game = a.cabs[v[1]].game
			game.rng.seed = 7
			var warm := 0.0
			while warm < v[2]:
				game.tick(DT, game._bot())
				warm += DT
			var scr: Node3D = a.cabs[v[1]].use.get_parent()
			cam.make_current()
			for k in range(-12, 210):
				var e := smoothstep(0.0, 1.0, maxf(k, 0) / 150.0)
				cam.look_at_from_position(scr.to_global(Vector3(0.45, 0.22, 1.35).lerp(Vector3(0.0, 0.03, 0.72), e)), scr.to_global(Vector3(0, 0.03 * (1.0 - e), 0)))
				for c in a.cabs:
					a.cabs[c].game.tick(DT, a.cabs[c].game._bot())
				if k >= 0:
					await _save(v[0], k, 210)
				else:
					await RenderingServer.frame_post_draw
			a.leave()
		a.set_process(true)
		Film.photo = {}


## The empty lots' boards say PLACEHOLDER: they and their numbers stay out of the picture.
func _no_lots() -> void:
	var none := StandardMaterial3D.new()
	none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	none.albedo_color = Color(0, 0, 0, 0)
	for m: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh:
			for i in m.mesh.get_surface_count():
				var mt := m.get_active_material(i)
				if mt and ("LotText" in mt.resource_name or "LotDark" in mt.resource_name):
					m.set_surface_override_material(i, none)


# ---------------------------------------------------------------- the sled, and the drive (`-- --road --trailer-shots <dir>`)

func _sled() -> void:
	if not want(["sled"]):
		return
	NightClock.hold = 16.2
	var run: SledRun = get_tree().get_first_node_in_group("sled_run")
	p.cam.make_current()
	Film.photo = {}
	run.sit(p)
	for k in 900:
		run.auto = run.steer()
		await _save("sled", k, 900)


func _drive() -> void:
	inn = get_parent().get_node("Inn")
	GameState.g["tutDone"] = true
	GameState.n.event = "clear"
	NightClock.hold = 17.2
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0:
			h.visible = false
	var car := get_tree().get_first_node_in_group("player_car")
	var road = get_parent().get_node("World").road
	road.traffic.process_mode = Node.PROCESS_MODE_DISABLED   # an oncoming car can block the autopilot
	road.traffic.visible = false
	road.traffic.position.y = -500.0
	get_parent().get_node("World")._start_autopilot()
	var hour := OS.get_environment("TR_HOUR")
	NightClock.hold = float(hour) if hour != "" else 16.4
	await _wait(6.0)
	if want(["front", "side", "low"]):   # from outside, riding along with it: [right, up, ahead] of the car at the start and end, what it looks at, fov
		cam = Camera3D.new()
		cam.far = 4000.0
		add_child(cam)
		for v in [["front", 12.0, Vector3(2.6, 1.15, -6.6), Vector3(1.5, 0.85, -5.6), Vector3(0, 0.85, -0.6), 46.0], ["side", 8.0, Vector3(4.4, 1.0, -3.6), Vector3(4.0, 1.1, -1.0), Vector3(0, 0.85, -0.4), 50.0]]:
			if not want([v[0]]):
				continue
			var at: Vector3 = car.global_position
			var b: Basis = car.global_basis.orthonormalized()
			var n := int(v[1] * 60)
			cam.fov = v[5]
			cam.make_current()
			Film.photo = {"blur": 0.0, "focus": 8.0, "light": 1.5}
			for k in range(-60, n):
				at = at.lerp(car.global_position, 0.5)   # its bumps, softened
				b = b.slerp(car.global_basis.orthonormalized(), 0.08)
				var e := smoothstep(0.0, 1.0, fmod(maxf(k, 0) / 60.0, 4.0) / 4.0)
				cam.look_at_from_position(at + b * (v[2] as Vector3).lerp(v[3], e), at + b * v[4])
				if k >= 0 and (not still or k % 60 == 0):
					await RenderingServer.frame_post_draw
					var img := get_viewport().get_texture().get_image()
					if still:
						img.resize(640, 360)
					img.save_jpg(dir.path_join("%s_%04d.jpg" % [v[0], k]), 0.96)
				else:
					await RenderingServer.frame_post_draw
			Film.photo = {}
	if want(["drive"]):
		car._set_view(true)
		await _wait(0.5)
		for k in 900:
			await _save("drive", k, 900)
	if want(["chase"]):
		car._set_view(false)
		await _wait(2.0)
		for k in 900:
			await _save("chase", k, 900)
