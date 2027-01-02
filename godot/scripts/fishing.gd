class_name Fishing
extends Node
## Fishing (port PR 16; 1.0 `startFishing`, `fishPress`, `updateFishing`, `reelFish`, `drawFishPad`, `landFish`, `landFind`,
## `poseRod`): E at the open water with Ada's rod casts; the bobber flies out, floats, twitches; when it goes under, a left
## click or E sets the hook (too soon costs nothing; only E on a still bobber winds the line in);
## then the fight, out in the water (fish_fight.gd): the fish darts from side to side and now and then bolts, you lead the rod after it (the
## mouse, left and right; it drifts after the fish by itself too) and hold E or the left button to wind in. Rod far off the fish, or winding
## while it bolts, the line tightens, and a good while in the red snaps it; `need` seconds wound in bring it to your feet.
## The first time, and after three bad goes (HowTo "fish"), `teach` is on: every step is spelled out. Till your first catch it is `gentle` too:
## the bites come sooner and wait longer, and the fish is slower. What to do now is always written over the water (fish_fight.gd Hint).
## Bait from the fishing village (FishData.BAITS) is used up one a hooked fish. lake_pond.gd runs the same thing on the valley's lake.
## The rod and bait upgrades widen the green and speed up the bites. A catch goes in the collection (`g.fish`) and hangs on your line
## till you take it (line_catch.gd), then in the pail (`g.fishBag`); 6% of the time something else comes up (`FishData.FINDS`).
## State: `on`, `phase` (cast, wait, nibble, bite, reel), `at` (the bobber, cabin coordinates), `tension`, `prog`.
## Checks drive it with `autopilot` (the cursor follows the fish, the reel is held) and `force_reel` (0 off, 1 on).
## shortcuts: Quests.event("fish", {k}) is a TODO until quests.gd (PR 12) is on this branch; no sounds, steam or hit-stop
## (audio and particles PRs), no pop-up banners (the HUD line).

signal landed(kind: String)
signal failed(why: String)

const NEAR_IT := 18.0   ## how far off the fish the rod may be and still be over it (`cx` and `fx` run 0..112, 56 the middle)

var pond: Pond
var on := false
var phase := ""
var t := 0.0
var at := Vector3.ZERO
var tension := 0.5
var prog := 0.0
var slack := 0.0
var over := 0.0
var fish := ""
var run := 0.0
var nib := 0.0
var _twitch := 0.0
var bite_at := 5.0
var sag := 0.3
var cx := 56.0
var fx := 56.0
var fy := 36.0
var tx := 56.0
var ty := 36.0
var ft := 0.0
var vx := 1.0
var autopilot := false
var force_reel := -1
var find_chance := 0.06
var teach := false      ## this go shows its instructions
var last_catch := ""   ## kind of the last fish landed, for checks
var _use: Usable
var _line: MeshInstance3D
var _im: ImmediateMesh
var _bobber: Node3D
var fight: FishFight
var away := Vector3.FORWARD   ## from you over the water as the hook went in, and to your right: the fight is laid out by them
var _right := Vector3.RIGHT
var _wind := 0.0       ## 1..0: the line coming in after you stop
var _wind_from := Vector3.ZERO
var _thrown := false
var _posing := false   ## this water's Fishing has the rod (the inn's pond and the valley's lake each have one)
var _splash: GPUParticles3D
const LINE := Color(0.93, 0.9, 0.84, 0.8)
const TIGHT := Color(1.0, 0.32, 0.2, 1.0)   ## the line about to snap
const THROW := 0.5     ## s into a cast the rod comes forward,
const RELEASE := 0.64  ## the line lets go,
const FLY := 0.62      ## and how long the bobber flies
const WIND_IN := 0.9   ## s
const HELD := -0.42    ## rad: the rod held out over the water
const HANG := 0.2      ## m of line the bobber dangles on
const NAME_AFTER := 0.75   ## the catch leaps out of the water first; its name comes this many seconds later
var _t := 0.0


func _init(p: Pond) -> void:
	pond = p


func _ready() -> void:
	process_priority = 1   # after the hands, so the line starts at the tip as it is drawn
	_use = Usable.new()
	_use.position = Vector3(Pond.HOLE.x, 0.0, Pond.HOLE.y)
	_use.radius = 3.6
	_use.pick_radius = 1.6
	_use.pick_height = 0.1
	_use.label = _label
	_use.used.connect(func(_p): press_or_cast())
	pond.add_child(_use)
	_im = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.mesh = _im
	_line.material_override = line_look()
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.extra_cull_margin = 100.0
	_line.visible = false
	pond.add_child(_line)
	_bobber = pond.clone("extras", "Item_bobber")
	if _bobber == null:
		_bobber = Node3D.new()
	_bobber.visible = false
	for n: Node3D in [_bobber, _line]:   # moved every frame: smoothed between physics steps too, the bobber trailed off its line
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pond.add_child(_bobber)
	_splash = _make_splash()
	pond.add_child(_splash)
	fight = FishFight.new(self)
	pond.add_child(fight)


static func line_look() -> StandardMaterial3D:
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = LINE
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return lm


func _label() -> String:
	if on or not pond.is_open():   # the ice has its own prompt (pond_ice.gd)
		return ""
	if pond is LakePond and not (pond as LakePond).aimed:
		return ""
	if not GameState.g.get("hasRod"):
		return "Open water"
	if LineCatch.key() != "":
		return "Your catch is still on the line"
	var b := FishData.bait(GameState.g)
	return "E: cast" + (" (%s, %d left)" % [FishData.BAITS[b.kind].word, b.n] if b else "")


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


## E on the water: cast, or the hint if the rod is still on its rack.
func press_or_cast() -> void:
	if on:
		press()
		return
	if not pond.is_open():
		return
	if not GameState.g.get("hasRod"):
		_note(pond.no_rod())
		return
	if LineCatch.key() != "":
		_note("Take your catch off first (E).")
		return
	GameState.n["sel"] = "rod"
	GameState.n["handsFree"] = false   # casting puts the rod in your mittens whatever you held (or if your hands were free)
	start()


func start() -> void:
	if on:
		return
	on = true
	_thrown = false
	_wind = 0.0
	phase = "cast"
	Sfx.play("fish_rod")
	t = 0.0
	nib = 0.0
	_twitch = -9.0
	tension = 0.5
	prog = 0.0
	slack = 0.0
	fish = ""
	run = 0.0
	var a := randf() * TAU
	var r := randf() * 0.45
	at = Vector3(Pond.HOLE.x + cos(a) * r, -0.01, Pond.HOLE.y + sin(a) * r - 0.15)
	_line.visible = true
	_bobber.visible = true
	_bobber.position = _tip() + Vector3(0, -HANG, 0)
	if not FishData.bait(GameState.g).is_empty():
		Sfx.play("fish_bait")
	teach = HowTo.wanted("fish")


## `wind`: the line is reeled in, not lost or on a fish.
func stop(msg := "", wind := true) -> void:
	_wind = 1.0 if wind and on and phase != "cast" else 0.0
	_wind_from = _bobber.position
	on = false
	phase = ""
	_line.visible = _wind > 0.0
	_bobber.visible = _wind > 0.0
	fight.step(0.0, false)
	if msg != "":
		_note(msg)


func busy() -> bool:
	return on or _wind > 0.0


func bite_delay() -> float:
	var b := FishData.bait(GameState.g)
	return (2.5 + randf() * (1.5 if gentle() else 4.5)) * (float(FishData.BAITS[b.kind].bite) if b else 1.0) * (0.62 if GameState.has_up("bait") else 1.0) * (1.35 if Fire.storm() > 0.75 else 1.0)


func pick_fish() -> String:
	var n := GameState.n
	var late: bool = float(n.get("time", 0.0)) > GameState.NIGHT_LEN * 0.55
	var W := FishData.weights(Fire.storm(), late, n.get("event", ""), int(GameState.g.get("fish", {}).get("total", 0)), GameState.has_up("bait"))
	var b := FishData.bait(GameState.g)
	for k in W:
		W[k] *= float(FishData.BAITS[b.kind].up.get(k, 1.0)) if b else 1.0
		if FishData.TYPES[k].rarity != "common":
			W[k] *= 1.0 + 1.6 * pond.luck()
	var tot := 0.0
	for k in W:
		tot += W[k]
	var r := randf() * tot
	for k in W:
		r -= W[k]
		if r <= 0.0:
			return k
	return "perch"


## E while the line is out (1.0 fishPress): strike a bite, or reel in an idle line (`wind_in`; not within a second of a twitch: that was a
## strike too soon, and costs nothing).
func press(wind_in := true) -> void:
	if phase == "wait" and wind_in and t - _twitch > 1.0:
		stop()
	elif phase == "bite":
		_use_bait()
		phase = "reel"
		t = 0.0
		tension = 0.35
		prog = 0.08
		slack = 0.0
		over = 0.0
		_face()
		fx = clampf(56.0 + (at - _middle()).dot(_right) / 0.78 * 44.0, 20.0, 92.0)
		fy = clampf(38.0 - (at - _middle()).dot(away) / 0.5 * 30.0, 10.0, 66.0)
		cx = fx
		tx = fx
		ty = fy
		fight.start()
		ft = 0.0
		vx = 1.0
		Sfx.play("fish_rod")


## The fish has it: one less in the tin.
func _use_bait() -> void:
	var b := FishData.bait(GameState.g)
	if b:
		GameState.g.bait[b.kind] = b.n - 1


func reeling() -> bool:
	if force_reel >= 0:
		return force_reel == 1
	return autopilot or Keys.hold_or_tap("tap_reel", Input.is_action_pressed("interact") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))


## While the line is out E strikes and winds (so the player's own E handler never sees it); in the reel the mouse moves
## the rod, not your view (1.0 MG.grab).
func _input(e: InputEvent) -> void:
	if not on or GameState.ui_open:
		return
	if e.is_action_pressed("interact") and not e.is_echo() \
			or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		get_viewport().set_input_as_handled()
		press(not e is InputEventMouseButton)
	elif phase == "reel" and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.1 * float(GameState.settings.get("sens", 1.0)) * 2.0
		cx = clampf(cx + e.relative.x * k, 6.0, 106.0)
		get_viewport().set_input_as_handled()


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


func _tip() -> Vector3:
	var h := _hands()
	var tip: Node3D = h.find_child("RodTip", true, false) as Node3D if h else null
	var cam := get_viewport().get_camera_3d()
	if tip and cam:   # the hands have a viewport of their own, its camera at the origin (hands.gd), so this is in view space
		return pond.to_local(cam.global_transform * tip.global_position)
	return pond.to_local(cam.global_position + cam.global_basis * Vector3(0.2, -0.3, -0.5)) if cam else at + Vector3.UP


func _process(dt: float) -> void:
	_t += dt
	_pose_rod()
	if not on:
		_line_in(dt)
		return
	t += dt
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and Vector2(pond.to_local(p.global_position).x - Pond.HOLE.x, pond.to_local(p.global_position).z - Pond.HOLE.y).length() > 3.5:
		stop()
		return
	match phase:
		"cast":
			if t > THROW and not _thrown:
				_thrown = true
				Sfx.play("fish_cast")
			var k := clampf((t - RELEASE) / FLY, 0.0, 1.0)
			if k <= 0.0:
				_dangle(dt)
				_wind_from = _bobber.position
			else:
				_bobber.position = _wind_from.lerp(at, k) + Vector3(0, sin(k * PI) * 0.6, 0)
			if k >= 1.0:
				phase = "wait"
				t = 0.0
				bite_at = bite_delay()
				Sfx.play("fish_plop")
				pond.ring(at.x, at.z, 0.8)
		"wait":
			if t > bite_at:
				phase = "bite"
				Sfx.play("fish_plop")
				Sfx.play("fish_nibble")
				t = 0.0
				fish = pick_fish()
				splash_at(at)
				pond.ring(at.x, at.z, 1.4)
			elif randf() < dt * 0.15:
				Sfx.play("lap", pond.to_global(at), 0.7)
			elif t > 1.5 and randf() < dt * 0.45 and t < bite_at - 0.8:
				phase = "nibble"
				_twitch = t
				Sfx.play("fish_nibble")
				pond.ring(at.x, at.z, 0.35)
				nib = 0.0
		"nibble":
			nib += dt
			if nib > 0.35:
				phase = "wait"
		"bite":
			if autopilot:
				press()
			elif t > bite_time():
				phase = "wait"
				t = 0.0
				_twitch = 0.0   # a click just too late must not wind it in
				bite_at = bite_delay()
				_note("It let go. Wait, it will be back.")
			elif fmod(t, 0.8) < dt:   # it tugs on
				pond.ring(at.x, at.z, 1.2)
				Sfx.play("fish_nibble")
		"reel":
			_reel(dt)
			if not on:
				return
	if on and phase != "cast":
		var dip := 0.0
		if phase == "nibble":
			dip = sin(nib / 0.35 * PI) * 0.012
		elif phase == "bite":
			dip = 0.11 * smoothstep(0.0, 0.12, t) + sin(_t * 30.0) * 0.008   # right under
		elif phase == "reel":
			dip = 0.03 + tension * 0.02
		_bobber.position = Vector3(at.x, -0.005 + sin(_t * 2.2) * 0.006 - dip, at.z)
	sag = (1.0 - minf(1.0, tension * 1.3)) * 0.35 if phase == "reel" else 0.3 * clampf((t - RELEASE) / FLY, 0.0, 1.0) if phase == "cast" else 0.3
	_draw_line(_bobber.position)
	fight.step(dt, on and phase == "reel")
	fight.hint.show_it(phase != "cast")


## How long a bite waits for you, s.
func bite_time() -> float:
	return 6.0 if gentle() else 3.2 if GameState.has_up("rod") else 2.4


## Nothing caught yet, or the last three got away.
func gentle() -> bool:
	return teach or int((GameState.g.get("fish", {}) as Dictionary).get("total", 0)) == 0


func _middle() -> Vector3:
	return Vector3(Pond.HOLE.x, -0.01, Pond.HOLE.y)


## Which way you stand to the water, so that left and right are yours wherever you fish from.
func _face() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var d := _middle() - pond.to_local(p.global_position) if p else Vector3.FORWARD
	d.y = 0.0
	away = d.normalized() if d.length() > 0.1 else Vector3.FORWARD
	_right = away.cross(Vector3.UP)


## How far the rod is off the fish, to either side.
func lead() -> float:
	return absf(cx - fx)


## Your eyes come round to the water while the mouse has the rod.
func _watch(dt: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not p.get("cam") is Camera3D:
		return
	var d := pond.to_global(_middle()) - (p.cam as Camera3D).global_position
	var k := 1.0 - exp(-dt * 2.5)
	p.rotation.y += wrapf(atan2(-d.x, -d.z) - p.global_rotation.y, -PI, PI) * k
	p.cam.rotation.x = lerpf(p.cam.rotation.x, atan2(d.y, Vector2(d.x, d.z).length()) - 0.02, k)


## 1.0 reelFish(): the fish darts to a target and now and then bolts; the tension follows how far the rod is to the side
## of it, whether you reel, and bolts. In the green with the reel held it comes in; over the red too long the line snaps.
func _reel(dt: float) -> void:
	_watch(dt)
	if reeling():   # the ratchet clicks faster and higher as the line tightens
		Sfx.hold("reel", 0.55 + 0.4 * minf(tension, 1.0), 0.75 + 0.8 * minf(tension, 1.1))
	var P: Dictionary = FishData.TYPES[fish]
	var rl := reeling()
	var good := GameState.has_up("rod")
	var band := band()
	ft -= dt
	var room := 30.0 * (1.0 - prog * 0.55)
	if ft <= 0.0 or Vector2(tx - fx, ty - fy).length() < 2.0:
		var bolt := randf() < float(P.run) * 0.8
		var a := randf() * TAU
		var r := room * ((0.85 + randf() * 0.15) if bolt else (0.25 + randf() * 0.55))
		tx = 56.0 + cos(a) * r * 1.4
		ty = 38.0 + sin(a) * r
		run = 0.9 if bolt else 0.0
		if bolt:   # you see and hear it go
			splash_at(at)
			pond.ring(at.x, at.z, 1.4)
			Sfx.play("fish_plop")
		ft = 1.1 if bolt else (0.8 + randf() * 1.4) / float(P.tugs)
	if run > 0.0:
		run -= dt
	var sp: float = float(FishData.SPEED.get(fish, 18.0)) * (0.6 if gentle() else 0.85) * (2.0 if run > 0.0 else 1.0)
	var d2 := Vector2(tx - fx, ty - fy)
	var dd := maxf(d2.length(), 0.0001)
	var st := minf(dd, sp * dt)
	if absf(d2.x) > 0.5:
		vx = signf(d2.x)
	fx += d2.x / dd * st
	fy += d2.y / dd * st
	if autopilot:
		cx = fx
	else:   # the line draws the rod after the fish
		cx = move_toward(cx, fx, (12.0 if gentle() else 5.0) * dt)
	var d := lead()
	var target := clampf(0.16 + maxf(0.0, d - NEAR_IT) / 36.0 + (0.26 if rl else -0.08) + (0.40 if run > 0.0 else 0.0), 0.0, 1.3)
	tension = lerpf(tension, target, minf(1.0, dt * (2.2 if good else 2.8)))
	var in_band := tension >= band.x and tension <= band.y
	if rl and in_band:
		prog += dt / float(P.need)
	elif not rl:
		prog = maxf(0.0, prog - dt * 0.012)
	over = over + dt if tension > band.y else maxf(0.0, over - dt)
	slack = slack + dt if (not rl and d > 30.0) else 0.0
	if over > snap_time():
		Sfx.play("fish_snap")
		stop("The line snapped. Let go when the bar turns red.", false)
		HowTo.played("fish", false)
		failed.emit("snap")
		return
	if slack > 6.0:
		stop("It slipped off. Hold left click to reel it in.")
		HowTo.played("fish", false)
		failed.emit("slack")
		return
	if prog >= 1.0:
		land()
		return
	at = _middle() + _right * ((fx - 56.0) / 44.0 * 0.78) - away * ((fy - 38.0) / 30.0 * 0.5 * (1.0 - prog * 0.7) + prog * 0.45)   # nearer as it tires


## Seconds in the red before it snaps.
func snap_time() -> float:
	return 3.5 if gentle() else 3.0 if GameState.has_up("rod") else 2.3


func band() -> Vector2:
	return Vector2(0.18, 0.84) if GameState.has_up("rod") else Vector2(0.22, 0.76)


## 1.0 landFish(): into the collection (the notebook's fish page lists it) and up onto your line, to look at and take.
func land() -> void:
	HowTo.played("fish", true)
	if randf() < find_chance:
		land_find()
		return
	var k := fish
	var F: Dictionary = FishData.TYPES[k]
	var g := GameState.g
	if not g.has("fish"):
		g["fish"] = {"total": 0, "caught": {}, "golden": 0, "sold": 0}
	g.fish["total"] = int(g.fish.total) + 1
	g.fish.caught[k] = int(g.fish.caught.get(k, 0)) + 1
	if k == "golden":
		g.fish["golden"] = int(g.fish.get("golden", 0)) + 1
	(GameState.n.get("fishTonight", []) as Array).append(k) if GameState.n.has("fishTonight") else GameState.n.set("fishTonight", [k])
	# TODO(PR 12): Quests.event("fish", {"k": k}) once scripts/quests.gd is on this branch.
	var first: bool = g.fish.caught[k] == 1
	_haul(k)
	var rl: String = FishData.RARITY[F.rarity].label
	var what := ""
	if k == "golden":
		what = ("Golden trout! " + ("Legendary! New notebook page." if first else "Another one!"))
	elif k == "sturgeon":
		what = ("Old Whiskers! " + ("Legendary! New notebook page." if first else "He's back."))
	else:
		what = ("%s! %s" % [String(F.name), (rl + ". New notebook page.") if first else (rl + ".")])
	_announce(what)
	if g.fish.total == 1:
		get_tree().create_timer(NAME_AFTER + 1.6).timeout.connect(func(): _note("Your first fish! Look at it and press E to take it."))
	if g.fish.total == 10 and not pond is LakePond:
		get_tree().create_timer(NAME_AFTER + 1.8).timeout.connect(func(): _note("Ten fish from Ada's pond."))
	last_catch = k
	GameState.save_game()
	stop("", false)
	landed.emit(k)


func land_find() -> void:
	var g := GameState.g
	if not g.has("fish"):
		g["fish"] = {"total": 0, "caught": {}, "golden": 0, "sold": 0}
	if not g.fish.has("finds"):
		g.fish["finds"] = []
	var left: Array = FishData.FINDS.keys().filter(func(k): return k == "boot" or not (g.fish.finds as Array).has(k))
	var k: String = left.pick_random()
	var F: Dictionary = FishData.FINDS[k]
	(g.fish.finds as Array).append(k)
	_haul("find:" + k)
	_announce(String(F.name).to_upper() + "! Not a fish. Better, maybe.")
	get_tree().create_timer(NAME_AFTER + 1.2).timeout.connect(func(): _note(String(F.text) + ((" %s is very interested." % g.get("catName", "Biscuit")) if k == "boot" else "")))
	if k == "watch":   # TODO(keepsakes PR): the watch becomes a keepsake on the mantel (1.0 buildKeepsakes)
		var ks: Array = g.get("keepsakes", [])
		if ks.size() < 9:
			ks.append({"kind": "watch", "from": "the pond", "night": g.get("night", 1)})
		g["keepsakes"] = ks
	last_catch = "find:" + k
	GameState.save_game()
	stop("", false)
	landed.emit("find:" + k)


## The name and the fanfare, once you have seen what it is.
func _announce(text: String) -> void:
	get_tree().create_timer(NAME_AFTER).timeout.connect(func():
		_note(text))


func splash_at(where: Vector3) -> void:
	_splash.position = where
	_splash.restart()


func _make_splash() -> GPUParticles3D:
	var p := Fx.crumbs(60, 0.95, 0.014, Fx.water_drop(), 2.2)
	var pm := p.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.1
	pm.spread = 32.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 3.6
	pm.gravity = Vector3(0, -8.5, 0)
	return p


## Out of the water with a splash and up onto the line, where it stays till you take it (line_catch.gd).
func _haul(what: String) -> void:
	splash_at(at)
	Sfx.play("fish_splash")
	if not what.begins_with("find:"):
		Sfx.later(0.7, "fish_flap")
		Sfx.later(1.8, "fish_drip")
	pond.ring(at.x, at.z, 1.8)
	_hands().line.haul(what, pond.to_global(at))


## The bobber on its short end of line under the tip, swinging a little behind it.
func _dangle(dt: float) -> void:
	var tip := _tip()
	var to := _bobber.position.lerp(tip + Vector3(0, -HANG, 0), 1.0 - exp(-dt * 14.0)) - tip
	_bobber.position = tip + (to.normalized() if to.length() > 0.001 else Vector3.DOWN) * HANG


## After you stop: the bobber skims home and up to the tip.
func _line_in(dt: float) -> void:
	var h := _hands()
	if h == null or h.held_key != "rod":
		_wind = 0.0
	_wind = maxf(0.0, _wind - dt / WIND_IN)
	_bobber.visible = _wind > 0.0
	_line.visible = _wind > 0.0
	if not _line.visible:
		return
	sag = 0.05
	var k := 1.0 - _wind
	var home := _tip() + Vector3(0, -HANG, 0)
	_bobber.position = _wind_from.lerp(home, k)
	_bobber.position.y = lerpf(_wind_from.y, home.y, k * k * k)
	_draw_line(_bobber.position)


## What the rod does (RodAnim moves it): back over the shoulder and thrown on a cast, held out over the water, dipping on a nibble,
## dragged on a bite, struck, then bent to the fish as you wind it in, the left hand on the crank.
func _pose_rod() -> void:
	var h := _hands()
	if h == null or h.rod == null:
		return
	if not busy():
		if _posing:
			h.rod_pose = {}
		_posing = false
		return
	_posing = true
	var p := {"rx": HELD + sin(_t * 1.3) * 0.02, "rz": 0.04, "rate": 6.0, "low": true}   # low in the picture, so you see the water over your hands
	match phase:
		"cast":
			p.merge(cast_pose(t), true)
		"nibble":
			p["load"] = 0.12 + 0.12 * absf(sin(_t * 22.0))
			p["rate"] = 14.0
		"bite":
			p["rx"] = HELD - 0.14 + sin(_t * 16.0) * 0.03
			p["load"] = 0.5 + 0.15 * sin(_t * 26.0)
			p["rate"] = 14.0
		"reel":
			var rl := reeling()
			var bolts := run > 0.0
			p["rx"] = HELD + 0.1 + 0.2 * tension - (0.12 if bolts else 0.0) + (sin(_t * 2.6) * 0.05 if rl else 0.0) + (0.4 * sin(t / 0.35 * PI) if t < 0.35 else 0.0)
			p["ry"] = -(cx - 56.0) / 56.0 * 0.5
			p["rz"] = 0.04 - (cx - 56.0) / 56.0 * 0.3 + sin(_t * 12.0) * 0.03 * tension   # laid over to the side you lead it
			p["load"] = 0.12 + 0.62 * minf(tension, 1.1) + sin(_t * 19.0) * 0.05 * tension
			p["side"] = clampf((fx - cx) / 56.0, -1.0, 1.0) * 0.5
			p["wind"] = lerpf(11.0, 6.0, minf(tension, 1.0)) if rl else -14.0 if bolts else 0.0
			p["crank"] = rl or not bolts   # a bolting fish strips line: let the crank run
			p["rate"] = 10.0
		"":   # stopped
			p["load"] = 0.08
			p["wind"] = 13.0
			p["crank"] = _wind > 0.15
	h.rod_pose = p


## The cast, `s` seconds in: up and back over the shoulder, a breath, thrown forward, and settled out over the water.
static func cast_pose(s: float) -> Dictionary:
	var held := Vector4(HELD, 0.0, 0.0, 0.0)   # rx, and where the hand goes
	var back := Vector4(0.85, 0.02, 0.08, 0.05)
	var out := Vector4(-0.6, -0.02, -0.02, -0.13)
	var v: Vector4
	if s < 0.46:   # the left hand is on the reel first
		v = held.lerp(back, smoothstep(0.16, 0.46, s))
	elif s < THROW:
		v = back
	elif s < 0.7:
		v = back.lerp(out, pow((s - THROW) / (0.7 - THROW), 1.6))
	else:
		v = out.lerp(held, smoothstep(0.8, 1.35, s))
	return {"rx": v.x, "at": Vector3(v.y, v.z, v.w), "rz": 0.04 - 0.1 * smoothstep(0.16, 0.46, s) * (1.0 - smoothstep(THROW, 0.7, s)), "rate": 30.0, "crank": true}   # the line runs off a still spool: both hands stay where they are


func _draw_line(end: Vector3) -> void:
	(_line.material_override as StandardMaterial3D).albedo_color = LINE.lerp(TIGHT, smoothstep(0.55, 0.95, tension) if phase == "reel" else 0.0)
	var tip := _tip()
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var n := 12
	for i in n:
		var k := float(i) / (n - 1)
		var p := tip.lerp(end, k)
		p.y -= sin(k * PI) * sag
		_im.surface_add_vertex(p)
	_im.surface_end()
