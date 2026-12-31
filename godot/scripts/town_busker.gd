class_name TownBusker
extends Node3D
## Amos Fenn, the old man who plays guitar in the square's bandstand (Christian, 2026-12-26). His day is TownFolk's (`amos`: at the `bandstand`
## place mornings and afternoons, home on every third day and in a storm); TownLife walks him there and sits him down like anyone. This node, its
## child, gives him the rest: the stool (busker_stool.glb, always there), his guitar on his back or in his lap, the open case, a song at a time
## out of data/busker_songs.gd with a rest and a word between them, and his hands on the notes as they sound. The sounds are the keeper's
## guitar's own strings (guitar.gd, tools/cut_guitar.py), played from the bandstand, so they fade as you walk away; the game's music waits
## while you are near enough to listen (`Sfx.hush`), and the pause menu's song sign shows his (`Sfx.busking`).
## The crowd's walkers stop to listen at the `listen_*` places while he plays (TownCrowd.spots).

const KEY := "amos"
const STOOL := Vector3(64.0, 0.73, -17.62)       ## town space, on the bandstand's boards
const CASE := Vector3(62.85, 0.73, -16.35)
const HEAR := 24.0          ## m on foot: nearer than this the game's own music makes way
const LOST := 45.0          ## m: past it nothing of him is heard
const CARRY := 7.0          ## unit size: how far the strings carry before they fade
const REST := [6.0, 12.0]   ## s between songs
const AHEAD := 0.05         ## s: a note is started this long before it is due, silence first (Guitar.LEAD)
const SIZE := 0.90
## the guitar in his lap: the middle of its strings where he picks, from his hips (body space, +x his left), the neck's way and its face's
const LAP := Vector3(-0.045, 0.905, 0.345)
const NECK := Vector3(0.90, 0.34, 0.16)
const FACE := Vector3(-0.10, 0.10, 1.0)
## on his back, neck up over the left shoulder: its middle from the chest joint
const BACK := Vector3(0.0, 1.02, -0.27)
const WORDS := ["Ah, that one's older than I am.", "Fingers are warming up now.", "My wife liked that one.", "One more, then. Maybe two.",
	"Cold strings tonight.", "Hum along if you know it.", "That one I made up on the train.", "Mm. Missed a note. Nobody saw."]

var life: TownLife
var song := -1              ## in BuskerSongs.ALL while it plays, else -1
var last := -1
var t := 0.0                ## s into the song
var played := 0             ## notes of it so far (check_busker.gd)
var body: Guest             ## him, while he sits there with it in his lap
var _next := 0
var _notes: Array = []
var _rest := 2.0
var _voices: Array = []
var _turn := [0, 0, 0, 0, 0, 0]
var _streams := {}
var _out: Node3D            ## where the sound comes from
var _guitar: Node3D
var _on: Guest              ## who has the guitar
var _lap := false
var _grow := 1.0
var _strings: Array = []
var _shake := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _case: Node3D
var _fret := 3.0            ## where along the neck the left hand is, in frets
var _pick := 2.5            ## and which string the right one is at
var _dip := 0.0
var _q: Array = []          ## his arms' joints as we last set them: [upper, elbow] x 2
var _hushed := false


func _init(l: TownLife) -> void:
	life = l
	name = "Busker"


func _ready() -> void:
	TownLife.drive(self)
	var stool := (load("res://assets/models/busker_stool.glb") as PackedScene).instantiate() as Node3D
	add_child(stool)
	stool.position = STOOL
	_case = (load("res://assets/models/busker_case.glb") as PackedScene).instantiate() as Node3D
	_case.position = CASE
	_case.rotation.y = 0.5
	var sill := StaticBody3D.new()   # town_map.py's colliders leave 0.4 m open between the deck and the top step, where the clay step is solid: the navmesh stopped there
	sill.name = "GazeboSill"   # boards underfoot (audio.gd)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 0.5, 0.6)
	cs.shape = box
	sill.add_child(cs)
	sill.position = Vector3(64.0, 0.47, -14.33)
	add_child(sill)
	_out = Node3D.new()
	add_child(_out)
	_out.position = STOOL + Vector3(0, 0.8, 0.3)
	var lamp := OmniLight3D.new()   # the bandstand's string lights reach him: by day its roof left him nearly black
	lamp.position = STOOL + Vector3(0.2, 2.1, 1.5)
	lamp.light_color = Color(1.0, 0.86, 0.66)
	lamp.light_energy = 1.1
	lamp.omni_range = 4.5
	lamp.distance_fade_enabled = true
	add_child(lamp)
	for s in 6:
		_voices.append([_player(), _player()])
		for f in Guitar.BAKED:
			_streams[Vector2i(s, f)] = load(Guitar.SFX + "s%d_%d.wav" % [s, f])


func _exit_tree() -> void:
	_hush(false)
	if _case and _case.get_parent() == null:
		_case.free()


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.unit_size = CARRY
	p.max_distance = LOST
	_out.add_child(p)
	return p


## Is it a day he plays? Two in three, and never in a storm.
static func out() -> bool:
	return int(GameState.g.get("night", 1)) % 3 != 0 and Fire.storm() < TownLife.STORM


func playing() -> bool:
	return song >= 0


func _physics_process(dt: float) -> void:
	_people(dt)


func _process(dt: float) -> void:
	if not TownLife.by_tick:
		_people(minf(dt, 0.1))


func _people(dt: float) -> void:
	var b: Guest = life.bodies.get(KEY)
	if b != null and (not is_instance_valid(b) or b.is_queued_for_deletion()):
		b = null
	var st: Dictionary = life._st.get(KEY, {})
	var sat: bool = b != null and st.to == "bandstand" and st.sit_k >= 1.0
	_carry(b, sat, dt)
	body = b if sat else null
	if sat != _case.is_inside_tree():
		if sat:
			add_child(_case)
		else:
			remove_child(_case)
	if not sat:
		_stop()
		_rest = 2.5
		_near()
		return
	var talking := life.talking == KEY
	if talking:
		_stop()
		_rest = maxf(_rest, 3.0)
	elif song < 0:
		_rest -= dt
		if _rest <= 0.0:
			start()
	else:
		_play(dt)
	_pose(b, st, dt, talking)
	_near()


## The next song, or `which`.
func start(which := -1) -> void:
	if which < 0:
		which = randi() % BuskerSongs.ALL.size()
		if which == last:
			which = (which + 1) % BuskerSongs.ALL.size()
	song = which
	last = which
	t = -0.6
	_next = 0
	played = 0
	_notes = BuskerSongs.notes(BuskerSongs.ALL[song])


func _stop() -> void:
	if song < 0:
		return
	song = -1
	for s in 6:
		_quiet(s, 0.3)


func _play(dt: float) -> void:
	t += dt
	while _next < _notes.size() and _notes[_next][0] - t <= AHEAD:
		_pluck(_notes[_next])
		_next += 1
	if _next >= _notes.size() and t > _notes[-1][0] + 3.5:
		song = -1
		_rest = randf_range(REST[0], REST[1])
		if randf() < 0.7:
			TownIdle.say(body, life._st[KEY].idle, WORDS.pick_random(), 3.5)


func _pluck(n: Array) -> void:
	var s: int = n[1]
	var f: int = n[2]
	var base: int = Guitar.BAKED.reduce(func(a: int, b: int) -> int: return b if absi(b - f) < absi(a - f) else a)
	_quiet(s, 0.02)
	_turn[s] = 1 - _turn[s]
	var p: AudioStreamPlayer3D = _voices[s][_turn[s]]
	if p.has_meta("fade"):
		(p.get_meta("fade") as Tween).kill()
	p.stream = _streams[Vector2i(s, base)]
	p.pitch_scale = pow(2.0, (f - base) / 12.0)
	p.volume_db = linear_to_db(n[3] * randf_range(0.9, 1.05))
	p.play(Guitar.LEAD - clampf(n[0] - t, 0.0, AHEAD))
	_shake[s] = n[3]
	_dip = 1.0
	played += 1


func _quiet(s: int, secs: float) -> void:
	var p: AudioStreamPlayer3D = _voices[s][_turn[s]]
	if p.playing:
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -60.0, secs)
		tw.tween_callback(p.stop)
		p.set_meta("fade", tw)


## The game's own music waits while the keeper is on foot within earshot of a song.
func _near() -> void:
	var keeper := life._keeper()
	var cam := get_viewport().get_camera_3d()
	_hush(playing() and keeper != null and keeper.is_visible_in_tree() and cam != null and cam.global_position.distance_to(_out.global_position) < HEAR)


func _hush(on: bool) -> void:
	Sfx.busking = BuskerSongs.ALL[song].name if on else ""
	if on != _hushed:
		_hushed = on
		Sfx.hush = on or GameState.ui_open and Sfx.hush   # his own guitar, taken up beside Amos, keeps its hush


# ---------------------------------------------------------------- the guitar and his hands

func _carry(b: Guest, sat: bool, dt: float) -> void:
	if b != _on or b == null:
		if is_instance_valid(_guitar):
			_guitar.queue_free()
		_guitar = null
		_on = b
		if b == null:
			return
	if _guitar == null:
		_guitar = (load("res://assets/models/clay_guitar_amos.glb") as PackedScene).instantiate() as Node3D
		for n in ["GuitarDot", "GuitarPick"]:
			_guitar.find_child(n, true, false).free()
		_strings = range(6).map(func(i: int) -> Node: return _guitar.find_child("GuitarString%d" % i, true, false))
		b.add_child(_guitar)
		_lap = sat
		_grow = 1.0
		_q = []
	if sat != _lap:   # off his back as he sits, onto it as he gets up: small, then there
		_grow -= dt / 0.25
		if _grow <= 0.0:
			_lap = sat
			_grow = 0.01
			_q = []
	else:
		_grow = minf(1.0, _grow + dt / 0.25)
	var k := SIZE * maxf(_grow, 0.01)
	if _lap:
		var y := NECK.normalized()
		var x := y.cross(FACE).normalized()
		var g := Basis(x, y, x.cross(y))
		var at := LAP + Vector3(0, b.torso.position.y, 0)
		at = TownHold._front(b, at - g.z * 0.11) + g.z * 0.11   # clear of his waistcoat
		_guitar.transform = Transform3D(g * Basis.from_scale(Vector3.ONE * k), at - g * Vector3(0, Guitar.PICK_AT, Guitar.OFF.x) * SIZE)
	else:
		var g := Basis(Vector3.BACK, -0.35) * Basis(Vector3.UP, PI)
		var tr := Transform3D(g * Basis.from_scale(Vector3.ONE * k), BACK - g * Vector3(0, 0.42, 0) * SIZE)
		_guitar.transform = b.global_transform.affine_inverse() * b.torso.global_transform * tr
	for s in 6:
		_shake[s] *= exp(-dt * (2.2 + s * 0.5))
		(_strings[s] as MeshInstance3D).set_blend_shape_value(0, _shake[s] * 0.3 * sin(Time.get_ticks_msec() * 0.001 * (211.0 + s * 37.0)))


## Both hands on it: the left where the frets of the chord are, or up the neck after the tune; the right at the string it plucks.
func _pose(b: Guest, st: Dictionary, dt: float, talking: bool) -> void:
	if not _lap:
		return
	var want := 2.0
	if playing() and _next < _notes.size():
		var n: Array = _notes[_next]
		var f := Guitar.frets(n[4]).filter(func(v): return v > 0)
		want = maxf(n[2] - 1.5, f.reduce(func(a, v): return a + v, 0) / float(f.size()) if f else 2.0)
		if n[0] - t < 0.2:
			_pick = lerpf(_pick, float(n[1]), 1.0 - exp(-dt * 18.0))
	_fret = lerpf(_fret, want, 1.0 - exp(-dt * 11.0))
	_dip *= exp(-dt * 9.0)
	var neck := (lerpf(Guitar.fret_y(floori(_fret)), Guitar.fret_y(floori(_fret) + 1), fposmod(_fret, 1.0)) + Guitar.fret_y(maxi(0, floori(_fret) - 1))) * 0.5
	var left := _guitar.to_global(Vector3(0.012 + 0.006 * _dip, neck, 0.030))
	var over := Guitar._spot(_pick, Guitar.PICK_AT + 0.03) + Vector3(-0.012 - 0.018 * _dip, 0.0, 0.058 - 0.010 * _dip)
	if not playing():   # between songs it rests on the box
		over = Vector3(-0.03, 0.20, 0.115)
	var right := _guitar.to_global(over)
	b.reach_arm(0, left)
	b.reach_arm(1, right)
	if _q.is_empty():
		_q = [b.arms[0].quaternion, b.elbows[0].quaternion, b.arms[1].quaternion, b.elbows[1].quaternion]
	var e := 1.0 - exp(-dt * 16.0)
	for i in 2:
		_q[i * 2] = (_q[i * 2] as Quaternion).slerp(b.arms[i].quaternion, e)
		_q[i * 2 + 1] = (_q[i * 2 + 1] as Quaternion).slerp(b.elbows[i].quaternion, e)
		b.arms[i].quaternion = _q[i * 2]
		b.elbows[i].quaternion = _q[i * 2 + 1]
	if playing() and not talking:   # his head goes with it, and one boot
		var spb: float = 60.0 / BuskerSongs.ALL[song].bpm
		var beat := t / spb
		var slow := 3.0 if BuskerSongs.ALL[song].bar == 6 else 1.0   # six-eight is felt in two
		b.head.rotation.x += 0.10 + 0.045 * sin(beat / slow * TAU)
		b.head.rotation.z = 0.05 * sin(beat / slow * PI)
		if b.gaiter:
			b.gaiter.feet[1].rotation.x = -0.22 * maxf(0.0, sin(beat / slow * TAU))
	else:
		b.head.rotation.z = lerpf(b.head.rotation.z, 0.0, 1.0 - exp(-dt * 5.0))
