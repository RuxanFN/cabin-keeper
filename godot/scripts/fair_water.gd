class_name FairWater
extends Node3D
## Splash Alley at the carnival (carnival.gd): ducks ride three painted waves, and the keeper knocks them over with a jet of water. A coin
## a round; mouse to aim, hold to spray. The far row and the golden duck pay more; it pays in the arcade's tickets, and a really good round wins a
## moose plush (g.prizes). Best round: g.carnBest.

const ROUND := 40.0
const PRICE := 1
const GREAT := 40                 ## points that win the plush
const ROWS := [[0.83, -0.30, 1, 0.42], [1.31, -0.80, 2, -0.55], [1.79, -1.30, 3, 0.68]]   ## [the ducks' feet, their depth, points, m/s] (build_carnival.py's waves)
const SPAN := 2.45                ## a duck goes under this far from the middle, and comes round again
const GUNS := [-2.1, -0.7, 0.7, 2.1]
const MINE := 2                   ## the keeper's gun
const PIVOT := Vector3(0, 1.16, 1.69)
const MUZZLE := Vector3(0, 0.11, 0.42)
const EYE := 1.6
const SOAK := 0.28                ## s of water that knocks a duck over
const DROPS := 34
const JET := 13.0                 ## m/s

var hud: FairHud
var player: CharacterBody3D
var score := 0
var left := 0.0                   ## s of the round to go
var ducks: Array = []             ## {node, row, x, up, want, wait, wet, flop, pts}
var spraying := false
var aim := Vector3(0, 1.5, -0.8)  ## where the jet lands, in the booth's space
var auto = null                   ## the check's own aim
var _guns: Array[Node3D] = []
var _jet: MultiMesh
var _stream: MultiMeshInstance3D
var _splash: GPUParticles3D
var _hiss: AudioStreamPlayer3D
var _flow := 0.0
var _t := 0.0
var _out := Vector3.ZERO


func _init(lib: Node) -> void:
	name = "Water"
	process_physics_priority = 10
	for x in GUNS:
		var g := Fair.piece(lib, "WaterGun")
		g.position = Vector3(x, PIVOT.y, PIVOT.z)
		g.rotation.y = PI
		add_child(g)
		_guns.append(g)
	for r in ROWS.size():
		for i in 4:
			var gold := r == 2 and i == 1
			var n := Fair.piece(lib, "DuckGold" if gold else ("DuckBlue" if (i + r) % 3 == 0 else "Duck"))
			add_child(n)
			ducks.append({"node": n, "row": r, "x": -SPAN + (i + 0.5) * SPAN / 2.0, "up": 1.0, "want": 1.0, "wait": 1.0 + i * 1.3 + r * 0.7, "wet": 0.0, "flop": 0.0, "pts": 6 if gold else int(ROWS[r][2])})
	_place_ducks()


func open() -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.024
	drop.height = 0.15
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = Fx.water_drop()
	_jet = MultiMesh.new()
	_jet.transform_format = MultiMesh.TRANSFORM_3D
	_jet.mesh = drop
	_jet.instance_count = DROPS
	_stream = MultiMeshInstance3D.new()
	_stream.multimesh = _jet
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_stream.visible = false
	add_child(_stream)
	_splash = Fx.crumbs(26, 0.45, 0.016, Fx.water_drop())
	_splash.one_shot = false
	_splash.explosiveness = 0.0
	var pm := _splash.process_material as ParticleProcessMaterial
	pm.direction = Vector3(0, 0.6, 1)
	pm.spread = 55.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.7
	_splash.emitting = false
	add_child(_splash)
	_hiss = AudioStreamPlayer3D.new()
	_hiss.stream = Sfx.looped("res://assets/sfx/pads/loop_jet.wav")
	_hiss.bus = "SFX"
	_hiss.unit_size = 3.0
	_hiss.max_distance = 25.0
	add_child(_hiss)


func play(p: CharacterBody3D) -> bool:
	if player or p.seated or hud.blinking():
		return false
	if int(GameState.g.coins) < PRICE:
		get_tree().call_group("hud", "note", "A round at Splash Alley is a coin.")
		Sfx.play("thud")
		return false
	GameState.g.coins = int(GameState.g.coins) - PRICE
	Sfx.play("coins")
	player = p
	_out = p.global_position
	p.sit(to_global(Vector3(GUNS[MINE], 0.0, PIVOT.z + 0.72)), global_rotation.y, EYE)
	p.cam.rotation.x = -0.08
	p.hands.set_shown(false)
	hud.open([["Mouse", "aim, hold to spray"], ["E", "stop"]])
	_start()
	return true


func _start() -> void:
	score = 0
	left = ROUND
	hud.drop_card()
	for d in ducks:
		d.want = 0.0
		d.wait = randf_range(0.2, 2.2)
		d.flop = 0.0
		d.wet = 0.0
	Sfx.play("ding", null, 0.7)


func _finish() -> void:
	var g: Dictionary = GameState.g
	var best := int(g.get("carnBest", 0))
	var tickets := score / 2
	g["tickets"] = int(g.get("tickets", 0)) + tickets
	g["carnBest"] = maxi(best, score)
	var lines := ["%d points" % score, "%d arcade ticket%s" % [tickets, "" if tickets == 1 else "s"]]
	if score >= GREAT:
		var pz: Dictionary = g.get("prizes", {})
		pz["moose"] = int(pz.get("moose", 0)) + 1
		g["prizes"] = pz
		lines.append("And a moose plush off the top rail!")
		Sfx.play("jackpot")
	else:
		lines.append("Your best is %d. %d wins a plush." % [g.carnBest, GREAT])
		Sfx.play("gift")
	GameState.save_game()
	hud.line("")
	hud.card("New best!" if score > best and best > 0 else "Time!", lines, [["E", "Again, 1 coin"], ["W", "Leave"]])


func leave() -> void:
	if player == null:
		return
	var p := player
	_off()
	if p.seated:
		p.stand(_out)


func _off() -> void:
	if is_instance_valid(player):
		player.hands.set_shown(true)
	player = null
	left = 0.0
	hud.close()


func _physics_process(dt: float) -> void:
	step(dt)


func step(dt: float) -> void:
	_t += dt
	if player and (not is_instance_valid(player) or not player.seated):
		_off()
	spraying = false
	if player and hud.has_card():
		if Input.is_action_just_pressed("interact") and not GameState.ui_open:
			if int(GameState.g.coins) >= PRICE:
				GameState.g.coins = int(GameState.g.coins) - PRICE
				Sfx.play("coins")
				_start()
			else:
				leave()
		elif Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO and not GameState.ui_open:
			leave()
	elif player:
		left -= dt
		hud.line("score %d   time %d" % [score, ceili(maxf(left, 0.0))])
		if left <= 0.0:
			_finish()
		elif not GameState.ui_open and Input.is_action_just_pressed("interact"):
			leave()
		else:
			_aim(dt)
			spraying = auto != null or not GameState.ui_open and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_flow = move_toward(_flow, 1.0 if spraying else 0.0, dt / 0.16)
	_tick_ducks(dt)
	_draw_jet()


## Where the crosshair meets the ducks: the nearest row whose wave does not hide that spot.
func _aim(dt: float) -> void:
	var to := aim
	if auto != null:
		to = auto
	else:
		var inv := global_transform.affine_inverse()
		var from: Vector3 = inv * player.cam.global_position
		var dir: Vector3 = inv.basis * -player.cam.global_basis.z
		if dir.z < -0.05:
			for r in ROWS:
				to = from + dir * ((r[1] - from.z) / dir.z)
				if to.y < r[0] + 0.45:
					break
	to = Vector3(clampf(to.x, -2.7, 2.7), clampf(to.y, 0.75, 2.45), to.z)
	aim = aim.lerp(to, 1.0 - exp(-dt * 16.0))
	var g := _guns[MINE]
	var d := aim - g.position
	g.rotation = Vector3(-atan2(d.y + 0.12, Vector2(d.x, d.z).length()), atan2(d.x, d.z), 0)


func _tick_ducks(dt: float) -> void:
	var playing := player != null and left > 0.0
	for d in ducks:
		var r: Array = ROWS[d.row]
		d.x += r[3] * dt * (1.0 if playing else 0.4)
		if absf(d.x) > SPAN:
			d.x = -signf(d.x) * SPAN
		d.wait -= dt
		if d.wait <= 0.0:
			var show: bool = d.want < 0.5 or not playing
			d.want = 1.0 if show else 0.0
			d.flop = 0.0
			d.wet = 0.0
			d.wait = randf_range(2.6, 4.6) if show else randf_range(0.8, 2.2)
		var edge := smoothstep(SPAN, SPAN - 0.35, absf(d.x))
		d.up = move_toward(d.up, minf(d.want, edge), dt / 0.28)
		if d.flop > 0.0:
			d.flop = minf(d.flop + dt / 0.25, 1.0)
		elif playing and _flow > 0.8 and d.up > 0.7 and absf(aim.z - r[1]) < 0.2 and absf(aim.x - d.x) < 0.21 and aim.y > r[0] - 0.05 and aim.y < r[0] + 0.48:
			d.wet += dt
			if d.wet >= SOAK:
				d.flop = 0.01
				d.want = 0.0
				d.wait = randf_range(1.8, 3.0)
				score += d.pts
				Sfx.play("fish_plop", d.node.global_position, 0.8, 1.0 + 0.1 * d.row)
				Sfx.play("ding", null, 0.5, 1.5 if d.pts == 6 else 0.9 + 0.15 * d.row)
		else:
			d.wet = maxf(d.wet - dt, 0.0)
	_place_ducks()


func _place_ducks() -> void:
	for d in ducks:
		var r: Array = ROWS[d.row]
		var n: Node3D = d.node
		n.position = Vector3(d.x, r[0] - 0.5 * (1.0 - smoothstep(0.0, 1.0, d.up)) + 0.02 * sin(_t * 2.2 + d.x * 3.0), r[1])
		n.rotation = Vector3(-1.2 * d.flop, 0.0, 0.05 * sin(_t * 1.7 + d.x * 2.0))
		n.visible = d.up > 0.02


## Drops along the arc from the muzzle to `aim`, running with the water.
func _draw_jet() -> void:
	if _jet == null:
		return
	_stream.visible = _flow > 0.02
	_splash.emitting = _flow > 0.9
	if _flow > 0.02 and not _hiss.playing:
		_hiss.play()
	elif _flow <= 0.02 and _hiss.playing:
		_hiss.stop()
	if not _stream.visible:
		return
	_hiss.volume_db = linear_to_db(_flow * 0.6)
	var from := _guns[MINE].transform * MUZZLE
	var secs := maxf((aim - from).length() / JET, 0.05)
	var v := (aim - from) / secs + Vector3.UP * 4.9 * secs
	for i in DROPS:
		var u := fmod((i + _t * JET * 7.0) / DROPS, 1.0)
		var s := u * secs * _flow
		var at := from + v * s - Vector3.UP * 4.9 * s * s
		var dir := (v - Vector3.UP * 9.8 * s).normalized()
		var wob := Vector3(sin(i * 7.1), cos(i * 5.3), sin(i * 3.7)) * 0.014 * u
		var x := dir.cross(Vector3.UP).normalized()
		_jet.set_instance_transform(i, Transform3D(Basis(x, dir, x.cross(dir)).scaled_local(Vector3(1.0 + u * 0.5, 1.0, 1.0 + u * 0.5)), at + wob))
	_splash.position = aim + Vector3(0, 0, 0.08)
