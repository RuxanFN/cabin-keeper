class_name Fishing
extends Node
## Fishing (port PR 16; 1.0 `startFishing`, `fishPress`, `updateFishing`, `reelFish`, `drawFishPad`, `landFish`, `landFind`,
## `poseRod`): E at the open water with Ada's rod casts; the bobber flies out, floats, nibbles; when it plunges press E to set
## the hook (early only scares it off); then the reel: the fish darts round the hole and now and then bolts, you keep your
## ring over it with the mouse and hold E (or the left button) to wind in. Too far from the fish, reeling hard or while it
## bolts, the line tightens and past the red it snaps; hold the reel in the green until `need` seconds have filled the bar.
## Bait from the fishing village (FishData.BAITS) is used up one a bite. lake_pond.gd runs the same thing on the valley's lake.
## The rod and bait upgrades widen the green and speed up the bites. A catch goes in the pail (`g.fishBag`) and the
## collection (`g.fish`); 6% of the time something else comes up (`FishData.FINDS`).
## State: `on`, `phase` (cast, wait, nibble, bite, reel), `at` (the bobber, cabin coordinates), `tension`, `prog`.
## Checks drive it with `autopilot` (the cursor follows the fish, the reel is held) and `force_reel` (0 off, 1 on).
## shortcuts: Quests.event("fish", {k}) is a TODO until quests.gd (PR 12) is on this branch; no sounds, steam or hit-stop
## (audio and particles PRs), no pop-up banners (the HUD line).

signal landed(kind: String)
signal failed(why: String)

const PAD_W := 112.0
const PAD_H := 80.0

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
var bite_at := 5.0
var sag := 0.3
var cx := 56.0
var cy := 52.0
var fx := 56.0
var fy := 36.0
var tx := 56.0
var ty := 36.0
var ft := 0.0
var vx := 1.0
var autopilot := false
var force_reel := -1
var find_chance := 0.06
var last_catch := ""   ## kind of the last fish landed, for checks
var _use: Usable
var _line: MeshInstance3D
var _im: ImmediateMesh
var _bobber: Node3D
var _catch: Node3D
var _catch_t := 0.0
var _pad: FishPad
var _catch_nose := Vector3.ZERO   ## where the line holds the catch
var _wind := 0.0       ## 1..0: the line coming in after you stop
var _wind_from := Vector3.ZERO
var _thrown := false
var _posing := false   ## this water's Fishing has the rod (the inn's pond and the valley's lake each have one)
var _splash: GPUParticles3D
const THROW := 0.5     ## s into a cast the rod comes forward,
const RELEASE := 0.64  ## the line lets go,
const FLY := 0.62      ## and how long the bobber flies
const WIND_IN := 0.9   ## s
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
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.93, 0.9, 0.84, 0.8)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line.material_override = lm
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
	_pad = FishPad.new(self)
	add_child(_pad)
	var args := OS.get_cmdline_user_args()
	if "--fish-shots" in args and not pond is LakePond:
		_shots(args[args.find("--fish-shots") + 1])


## Dev: `godot --path godot -- --inn --fish-shots <existing dir>` saves the reel pad (a trout, a golden one bolting, a snapping line).
func _shots(dir: String) -> void:
	await get_tree().create_timer(3.0).timeout
	phase = "reel"
	at = Vector3(Pond.HOLE.x, -0.01, Pond.HOLE.y - 0.15)
	vx = 1.0
	cx = 64.0
	cy = 36.0
	for v in [["trout", 0.0, 0.5, 0.4, 72.0, 30.0], ["golden", 0.9, 0.9, 0.7, 40.0, 46.0]]:
		fish = v[0]
		run = v[1]
		tension = v[2]
		prog = v[3]
		fx = v[4]
		fy = v[5]
		var t0 := _t
		while _t - t0 < 0.7:   # past the pad's pop-in; the bolting one swims off for the last of it, tugging the pad
			_pad.refresh(true)   # every frame, as a real reel does
			await get_tree().process_frame
			if run > 0.0 and _t - t0 > 0.5:
				fx += get_process_delta_time() * 60.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("fish_%s.png" % v[0]))
		print("fish shot ", v[0], ", pad tug ", _pad.art.tug.round())
	_pad.refresh(false)
	phase = ""
	_show_catch(pond.make_fish("trout"))   # and the catch bursting out of the water
	var cam := Camera3D.new()
	pond.add_child(cam)
	cam.position = at + Vector3(0.0, 1.3, 2.4)
	cam.look_at(pond.to_global(at + Vector3(0, 0.45, 0)))
	cam.make_current()
	for i in 5:
		await get_tree().create_timer([0.06, 0.1, 0.14, 0.3, 0.6][i]).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("catch_%d.png" % i))


func _label() -> String:
	if on:
		return ""
	if pond is LakePond and not (pond as LakePond).aimed:
		return ""
	if not GameState.g.get("hasRod"):
		return "Open water"
	var b := FishData.bait(GameState.g)
	return "E: cast your line" + (" (%s, %d left)" % [FishData.BAITS[b.kind].word, b.n] if b else "")


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


## E on the water: cast, or the hint if the rod is still on its rack.
func press_or_cast() -> void:
	if on:
		press()
		return
	if not GameState.g.get("hasRod"):
		_note(pond.no_rod())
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
	t = 0.0
	nib = 0.0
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
	if not GameState.g.get("fishTold"):
		GameState.g["fishTold"] = true
		_note("Wait for the bobber to dip, then press E to set the hook. Pressing early scares them off.")


## `wind`: the line is reeled in, not lost or on a fish.
func stop(msg := "", wind := true) -> void:
	_wind = 1.0 if wind and on and phase != "cast" else 0.0
	_wind_from = _bobber.position
	on = false
	phase = ""
	_line.visible = _wind > 0.0
	_bobber.visible = _wind > 0.0
	_pad.refresh(false)
	if msg != "":
		_note(msg)


func busy() -> bool:
	return on or _wind > 0.0 or _catch != null


func bite_delay() -> float:
	var b := FishData.bait(GameState.g)
	return (3.5 + randf() * 6.0) * (float(FishData.BAITS[b.kind].bite) if b else 1.0) * (0.62 if GameState.has_up("bait") else 1.0) * (1.35 if Fire.storm() > 0.75 else 1.0)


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


## E while the line is out (1.0 fishPress): reel in an idle line, or strike a bite.
func press() -> void:
	if phase == "wait":
		stop("You reel the line back in.")
	elif phase == "nibble":
		phase = "wait"
		t = 0.0
		bite_at = bite_delay() + 2.5
		Sfx.play("wood")
		_note("TOO EARLY. It was only a nibble. It swam off.")
	elif phase == "bite":
		phase = "reel"
		t = 0.0
		tension = 0.35
		prog = 0.08
		slack = 0.0
		over = 0.0
		cx = 56.0
		cy = 52.0
		fx = 56.0
		fy = 36.0
		tx = 56.0
		ty = 36.0
		ft = 0.0
		vx = 1.0
		Sfx.play("thud")
		_note("HOOKED! Follow it with the mouse, hold E to reel.")


## The fish has it: one less in the tin.
func _use_bait() -> void:
	var b := FishData.bait(GameState.g)
	if b:
		GameState.g.bait[b.kind] = b.n - 1


func reeling() -> bool:
	if force_reel >= 0:
		return force_reel == 1
	return autopilot or Input.is_action_pressed("interact") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


## While the line is out E strikes and winds (so the player's own E handler never sees it); in the reel the mouse moves
## the rod tip, not your view (1.0 MG.grab).
func _input(e: InputEvent) -> void:
	if not on or GameState.ui_open:
		return
	if e.is_action_pressed("interact") and not e.is_echo():
		get_viewport().set_input_as_handled()
		press()
	elif phase == "reel" and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.1 * float(GameState.settings.get("sens", 1.0)) * 2.0
		cx = clampf(cx + e.relative.x * k, 6.0, 106.0)
		cy = clampf(cy + e.relative.y * k, 6.0, 74.0)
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
	_update_catch(dt)
	_pose_rod()
	if not on:
		_line_in(dt)
		return
	t += dt
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and Vector2(pond.to_local(p.global_position).x - Pond.HOLE.x, pond.to_local(p.global_position).z - Pond.HOLE.y).length() > 3.5:
		stop("You wander off and reel the line in.")
		return
	match phase:
		"cast":
			if t > THROW and not _thrown:
				_thrown = true
				Sfx.play("whoosh")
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
				pond.ring(at.x, at.z, 0.8)
		"wait":
			if t > bite_at:
				phase = "bite"
				Sfx.play("plop")
				Sfx.play("thud")
				t = 0.0
				fish = pick_fish()
				_note("BITE! Press E now!")
				_use_bait()
				pond.ring(at.x, at.z, 1.2)
			elif t > 1.5 and randf() < dt * 0.45 and t < bite_at - 0.8:
				phase = "nibble"
				nib = 0.0
		"nibble":
			nib += dt
			if nib > 0.35:
				phase = "wait"
		"bite":
			if autopilot:
				press()
			elif t > (1.05 if GameState.has_up("rod") else 0.8):
				phase = "wait"
				t = 0.0
				bite_at = bite_delay()
				_note("IT GOT AWAY. Too slow. It stole the bait.")
		"reel":
			_reel(dt)
			if not on:
				return
	if on and phase != "cast":
		var dip := 0.0
		if phase == "nibble":
			dip = sin(nib / 0.35 * PI) * 0.02
		elif phase == "bite":
			dip = 0.05 + sin(_t * 30.0) * 0.01
		elif phase == "reel":
			dip = 0.03 + tension * 0.02
		_bobber.position = Vector3(at.x, -0.005 + sin(_t * 2.2) * 0.006 - dip, at.z)
	sag = (1.0 - minf(1.0, tension * 1.3)) * 0.35 if phase == "reel" else 0.3 * clampf((t - RELEASE) / FLY, 0.0, 1.0) if phase == "cast" else 0.3
	_draw_line(_bobber.position)
	_pad.refresh(on and phase == "reel")


## 1.0 reelFish(): the fish darts to a target on the pad and now and then bolts; the tension follows how far your ring is
## from it, whether you reel, and bolts. In the green with the reel held the bar fills; over the red too long it snaps.
func _reel(dt: float) -> void:
	if reeling():   # the ratchet clicks faster and higher as the line tightens
		Sfx.hold("reel", 0.55 + 0.4 * minf(tension, 1.0), 0.75 + 0.8 * minf(tension, 1.1))
	var P: Dictionary = FishData.TYPES[fish]
	var rl := reeling()
	var good := GameState.has_up("rod")
	var band := Vector2(0.18, 0.84) if good else Vector2(0.22, 0.76)
	ft -= dt
	var room := 30.0 * (1.0 - prog * 0.55)
	if ft <= 0.0 or Vector2(tx - fx, ty - fy).length() < 2.0:
		var bolt := randf() < float(P.run) * 0.8
		var a := randf() * TAU
		var r := room * ((0.85 + randf() * 0.15) if bolt else (0.25 + randf() * 0.55))
		tx = 56.0 + cos(a) * r * 1.4
		ty = 38.0 + sin(a) * r
		run = 0.9 if bolt else 0.0
		ft = 1.1 if bolt else (0.8 + randf() * 1.4) / float(P.tugs)
	if run > 0.0:
		run -= dt
	var sp: float = float(FishData.SPEED.get(fish, 18.0)) * (2.3 if run > 0.0 else 1.0)
	var d2 := Vector2(tx - fx, ty - fy)
	var dd := maxf(d2.length(), 0.0001)
	var st := minf(dd, sp * dt)
	if absf(d2.x) > 0.5:
		vx = signf(d2.x)
	fx += d2.x / dd * st
	fy += d2.y / dd * st
	if autopilot:
		cx = fx
		cy = fy
	var d := Vector2(cx - fx, cy - fy).length()
	var target := clampf(0.16 + maxf(0.0, d - 6.0) / 32.0 + (0.26 if rl else -0.08) + (0.16 if run > 0.0 else 0.0), 0.0, 1.3)
	tension = lerpf(tension, target, minf(1.0, dt * (2.2 if good else 2.8)))
	var in_band := tension >= band.x and tension <= band.y
	if rl and in_band:
		prog += dt / float(P.need)
	elif not rl:
		prog = maxf(0.0, prog - dt * 0.03)
	over = over + dt if tension > band.y else maxf(0.0, over - dt)
	slack = slack + dt if (not rl and d > 24.0) else 0.0
	if over > (0.9 if good else 0.65):
		stop("SNAP! The line broke. Stay over the fish, and ease off in the red.", false)
		failed.emit("snap")
		return
	if slack > 2.2:
		stop("SLIPPED THE HOOK. Keep your rod tip over the fish.")
		failed.emit("slack")
		return
	if prog >= 1.0:
		land()
		return
	at.x = Pond.HOLE.x + (fx - 56.0) / 44.0 * 0.78
	at.z = Pond.HOLE.y + (fy - 38.0) / 30.0 * 0.62


func band() -> Vector2:
	return Vector2(0.18, 0.84) if GameState.has_up("rod") else Vector2(0.22, 0.76)


## 1.0 landFish(): into the pail and the collection, held up a moment, the notebook's fish page will list it.
func land() -> void:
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
	Pond.bag().append(k)
	(GameState.n.get("fishTonight", []) as Array).append(k) if GameState.n.has("fishTonight") else GameState.n.set("fishTonight", [k])
	pond.sync_pail()
	# TODO(PR 12): Quests.event("fish", {"k": k}) once scripts/quests.gd is on this branch.
	var first: bool = g.fish.caught[k] == 1
	_show_catch(pond.make_fish(k))
	var rl: String = FishData.RARITY[F.rarity].label
	var what := ""
	if k == "golden":
		what = ("GOLDEN TROUT! " + ("Legendary. A new page in your notebook. Hollis will never believe you." if first else "Another one! The pond likes you."))
	elif k == "sturgeon":
		what = ("OLD WHISKERS! " + ("Legendary. Ada hooked him once, in 1961." if first else "He came back to see you."))
	else:
		what = ("%s! %s" % [String(F.name).to_upper(), (rl + ". A new page in your notebook.") if first else ("%s. %d in the pail." % [rl, Pond.bag().size()])])
	_announce(what)
	if g.fish.total == 1:
		get_tree().create_timer(NAME_AFTER + 1.6).timeout.connect(func(): _note("Your first fish! It goes in the pail by the pantry. Cook it, or sell it to Old Halvard."))
	if g.fish.total == 10 and not pond is LakePond:
		get_tree().create_timer(NAME_AFTER + 1.8).timeout.connect(func(): _note("Ten fish from Ada's pond. Somewhere, Hollis just smiled and does not know why."))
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
	_show_catch(pond.clone("extras", F.model))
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
		Sfx.jackpot()
		_note(text))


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


## Out of the water with a splash; `_update_catch` carries it up and holds it there.
func _show_catch(m: Node3D) -> void:
	_splash.position = at
	_splash.restart()
	Sfx.play("splash")
	pond.ring(at.x, at.z, 1.8)
	if _catch:
		_catch.queue_free()
	_catch = m
	_catch_t = 0.0
	if m:
		var box := CarTrunk._box(m)
		_catch_nose = Vector3(box.end.x, box.get_center().y, box.get_center().z)
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		m.position = at
		m.scale = Vector3.ONE * 1.6   # held up a little bigger, so you can admire it
		pond.add_child(m)


func _update_catch(dt: float) -> void:
	if _catch == null:
		return
	_catch_t += dt
	var calm := exp(-_catch_t * 1.6)   # thrashing as it bursts out, then held up to look at
	var k := minf(1.0, _catch_t / 0.42)
	_catch.position.y = lerpf(-0.25, 0.95, 1.0 - pow(1.0 - k, 3.0)) - 0.2 * smoothstep(0.42, 0.8, _catch_t)
	_catch.rotation.z = sin(_t * 22.0) * 0.5 * calm + 0.75   # it hangs from the line by its nose
	_catch.rotation.y += dt * (1.2 + 7.0 * calm)
	var tail := _catch.find_child("*Tail", true, false) as Node3D
	if tail:
		tail.rotation.y = sin(_t * 30.0) * 0.5
	if _catch_t > 2.4:
		_catch.queue_free()
		_catch = null


## The bobber on its short end of line under the tip, swinging a little behind it.
func _dangle(dt: float) -> void:
	var tip := _tip()
	var to := _bobber.position.lerp(tip + Vector3(0, -HANG, 0), 1.0 - exp(-dt * 14.0)) - tip
	_bobber.position = tip + (to.normalized() if to.length() > 0.001 else Vector3.DOWN) * HANG


## After you stop: the bobber skims home and up to the tip; or the line holds the catch while you look at it.
func _line_in(dt: float) -> void:
	var h := _hands()
	if h == null or h.held_key != "rod":
		_wind = 0.0
	_wind = maxf(0.0, _wind - dt / WIND_IN)
	_bobber.visible = _wind > 0.0
	_line.visible = _wind > 0.0 or _catch != null and h != null and h.held_key == "rod"
	if not _line.visible:
		return
	sag = 0.05
	if _wind > 0.0:
		var k := 1.0 - _wind
		var home := _tip() + Vector3(0, -HANG, 0)
		_bobber.position = _wind_from.lerp(home, k)
		_bobber.position.y = lerpf(_wind_from.y, home.y, k * k * k)
		_draw_line(_bobber.position)
	else:
		_draw_line(_catch.transform * _catch_nose)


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
	var p := {"rx": -0.42 + sin(_t * 1.3) * 0.02, "rz": 0.04, "rate": 6.0}
	match phase:
		"cast":
			p.merge(cast_pose(t), true)
		"nibble":
			p["load"] = 0.12 + 0.12 * absf(sin(_t * 22.0))
			p["rate"] = 14.0
		"bite":
			p["rx"] = -0.56 + sin(_t * 16.0) * 0.03
			p["load"] = 0.5 + 0.15 * sin(_t * 26.0)
			p["wind"] = -9.0
			p["rate"] = 14.0
		"reel":
			var rl := reeling()
			var bolts := run > 0.0
			p["rx"] = -0.3 + 0.2 * tension - (cy - 44.0) / 40.0 * 0.2 - (0.12 if bolts else 0.0) + (sin(_t * 2.6) * 0.05 if rl else 0.0) + (0.4 * sin(t / 0.35 * PI) if t < 0.35 else 0.0)
			p["ry"] = -(cx - 56.0) / 56.0 * 0.35
			p["rz"] = 0.32 + sin(_t * 12.0) * 0.03 * tension   # leant out from behind the pad
			p["at"] = Vector3(-0.05, 0.03, 0.0)
			p["load"] = 0.12 + 0.62 * minf(tension, 1.1) + sin(_t * 19.0) * 0.05 * tension
			p["side"] = clampf((fx - cx) / 56.0, -1.0, 1.0) * 0.5
			p["wind"] = lerpf(11.0, 6.0, minf(tension, 1.0)) if rl else -14.0 if bolts else 0.0
			p["crank"] = rl or not bolts   # a bolting fish strips line: let the crank run
			p["rate"] = 10.0
		"":   # stopped
			if _wind > 0.0:
				p["load"] = 0.08
				p["wind"] = 13.0
				p["crank"] = _wind > 0.15
			else:   # the catch, swung up to look at
				p["rx"] = -0.12
				p["load"] = 0.4 + 0.12 * sin(_t * 9.0) * exp(-_catch_t * 1.6)
				p["rate"] = 10.0
	h.rod_pose = p


## The cast, `s` seconds in: up and back over the shoulder, a breath, thrown forward, and settled out over the water.
static func cast_pose(s: float) -> Dictionary:
	var held := Vector4(-0.42, 0.0, 0.0, 0.0)   # rx, and where the hand goes
	var back := Vector4(0.85, 0.02, 0.08, 0.05)
	var out := Vector4(-0.82, -0.02, 0.0, -0.13)
	var v: Vector4
	if s < 0.42:
		v = held.lerp(back, smoothstep(0.0, 0.42, s))
	elif s < THROW:
		v = back
	elif s < 0.7:
		v = back.lerp(out, pow((s - THROW) / (0.7 - THROW), 1.6))
	else:
		v = out.lerp(held, smoothstep(0.8, 1.35, s))
	return {"rx": v.x, "at": Vector3(v.y, v.z, v.w), "rz": 0.04 - 0.1 * smoothstep(0.0, 0.42, s) * (1.0 - smoothstep(THROW, 0.7, s)), "rate": 30.0,
		"wind": -26.0 if s > RELEASE and s < RELEASE + FLY else 0.0}


func _draw_line(end: Vector3) -> void:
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


# ---------------------------------------------------------------- the reel pad (1.0 drawFishPad)

## The hole seen from above while you reel: the fish, your rod-tip ring, a line between, the tension gauge on the right
## and the bar along the bottom that fills as you wind in.
class FishPad extends CanvasLayer:
	var f: Fishing
	var _c: Control
	var _show := false
	var _lh := 38.0   ## the line under the pad, as last drawn (`PadFrame.layout` centres the pair)
	var art := CozyFish.new()   ## the repainted reel pad (art revamp)

	func _init(fishing: Fishing) -> void:
		f = fishing
		layer = 3
		_c = Control.new()
		_c.set_anchors_preset(Control.PRESET_FULL_RECT)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.theme = load("res://ui/theme.tres")
		_c.draw.connect(_draw_pad)
		_c.visible = false
		add_child(_c)

	func refresh(on: bool) -> void:
		_show = on
		_c.visible = on
		if on:
			_c.queue_redraw()
		else:
			art.hide()

	func _draw_pad() -> void:
		if not _show:
			return
		var text := "Too tight! Ease off and get over the fish" if f.tension > f.band().y else "Keep the ring over the fish with the mouse · hold E to reel"
		art.draw(_c.get_process_delta_time(), f, f.band(), float(Time.get_ticks_msec()) / 1000.0)
		_lh = art.present(_c, _c.get_process_delta_time(), text, _lh)
