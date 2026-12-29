class_name Guitar
extends Node
## The keeper's guitar (Christian, 2026-12-25), beside them wherever they walk. Loose Strings (shop_music.tscn) sells it (`g.gifts.guitar`);
## held, F sits it in their lap, and the one on the shop's rug can be tried first. It works the way The Last of Us Part II's does: the left
## hand holds a chord off a wheel of six (1-6, Q/E for the other wheels), the right strums. Hold the left button and move across the strings:
## each one sounds as the pick passes it, as hard as you are moving, low to high or back; press on a string for that note alone; Space strums
## by itself, down then up; the right button lays a palm on the strings. The low E is the nearest string, as it is in your own lap.
## Real chords in real tuning: CHORDS are frets, low E first, x a string left out. Sounds: tools/cut_guitar.py, one string at a time.
## Tab goes through a songbook of old tunes, a chord at a time. Models: clay_guitar.glb (blender/build_guitar.py).

const MODEL := "res://assets/models/clay_guitar.glb"
const SFX := "res://assets/sfx/guitar/"
const LEAD := 0.060                          ## s of silence every sample starts with (cut_guitar.py), so a strum's strings can start apart within one frame
const OPEN := [40, 45, 50, 55, 59, 64]       ## MIDI: E A D G B E
const BAKED := [0, 3, 6]                     ## frets with a sample; the rest are a semitone from one
const CHORDS := {
	"G": "320003", "C": "x32010", "D": "xx0232", "Em": "022000", "Am": "x02210", "D7": "xx0212",
	"A": "x02220", "E": "022100", "Dm": "xx0231", "F": "133211", "E7": "020100", "A7": "x02020",
	"G7": "320001", "B7": "x21202", "Bm": "x24432", "F#m": "244222", "Bm7": "x20202", "C#m": "x46654", "Cmaj7": "x32000",
	"Fmaj7": "xx3210", "Dsus2": "xx0230", "Dsus4": "xx0233", "Asus2": "x02200", "Cadd9": "x32030", "Em7": "022030"}
const WHEELS := [["G", "C", "D", "Em", "Am", "D7"], ["A", "E", "Dm", "F", "E7", "A7"], ["G7", "Bm", "F#m", "Bm7", "C#m", "Cmaj7"], ["Fmaj7", "Dsus2", "Dsus4", "Asus2", "Cadd9", "Em7"]]
## Old tunes, nobody's: a chord and how many bars it lasts, one strum a bar
const SONGS := [
	["Silent Night", ["G", 4, "D7", 2, "G", 2, "C", 2, "G", 2, "C", 2, "G", 2, "D7", 2, "G", 3, "D7", 1, "G", 2]],
	["Red River Valley", ["G", 1, "D7", 1, "G", 4, "D7", 2, "G", 1, "G7", 1, "C", 2, "D7", 2, "G", 2]],
	["Amazing Grace", ["G", 2, "C", 1, "G", 3, "D", 2, "G", 2, "C", 1, "G", 1, "Em", 1, "D", 1, "G", 2]],
	["Auld Lang Syne", ["G", 1, "D", 1, "G", 1, "C", 1, "G", 1, "D", 1, "C", 1, "D", 1, "G", 1]]]
const PER_PX := 1.0 / 24.0                   ## strings the pick crosses per pixel the mouse moves
const EDGE := 0.9                            ## how far past the outer strings it goes
const SWEEP := 0.045                         ## s Space takes over all six
const STROKE := 0.18                         ## s between two plucks of one strum
# clay_music.py acoustic(): the saddle, the nut, how far the strings stand off the back and spread, at each end
const SADDLE := 0.152
const NUT := 0.86
const OFF := Vector2(0.0675, 0.0650)
const SPREAD := Vector2(0.05412, 0.04212)
const PICK_AT := 0.262                       ## m up from the guitar's foot, where the pick strums
const SIZE := 1.28
const LAP := Vector3(0.235, -0.215, -0.50)   ## where that point is, before the eye

var playing := false
var chord := ""              ## "": every string open
var wheel := 0
var song := -1               ## in SONGS, -1: just playing
var step := 0                ## of the song's chords
var bars := 0                ## strummed on it
var pick := -EDGE            ## the pick, in strings: 0 on the low E, 5 on the high
var plucked: Array = []      ## [string, midi, volume, delay, damped] of the last strum, for the check
var _down := false
var _up_next := false
var _keeper: Node3D
var _voices: Array = []      ## per string [player, player], used in turn
var _turn := [0, 0, 0, 0, 0, 0]
var _knock: AudioStreamPlayer
var _slide: AudioStreamPlayer
var _streams := {}
var _shake := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _stroke_t := -1.0
var _stroke_n := 0
var _moved := 0
var _rig: Node3D
var _strings: Array = []
var _dots: Array = []
var _left: Node3D
var _right: Node3D
var _pick_mesh: Node3D
var _in := 0.0
var _hand_y := 0.75
var _lift := 1.0
var _t := 0.0
var _swing := {}             ## Space's strum on its way: {from, to, t}
var _ui: CanvasLayer
var _page: Control
var _dial: Control
var _title: Label
var _line: Label
var _next: Label
var _keys: KbdLine


func _init(keeper: Node3D) -> void:
	_keeper = keeper
	name = "Guitar"
	add_to_group("guitar")


func _ready() -> void:
	Hands.carried["guitar"] = {"has": func() -> bool: return bool(GameState.g.get("gifts", {}).get("guitar", false)), "build": _build_held, "name": "Guitar · F"}


func _exit_tree() -> void:
	leave()
	if Hands.carried.get("guitar", {}).get("build", Callable()).get_object() == self:
		Hands.carried.erase("guitar")


# ---------------------------------------------------------------- the notes

static func frets(c: String) -> Array:
	if c == "":
		return [0, 0, 0, 0, 0, 0]
	return Array(String(CHORDS[c]).split("")).map(func(f: String) -> int: return -1 if f == "x" else int(f))


## One string, `delay` s from now (under LEAD), `vol` 0..1.
func pluck(s: int, vol: float, delay := 0.0) -> void:
	var f: int = frets(chord)[s]
	var palm := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	plucked.append([s, OPEN[s] + f if f >= 0 else -1, vol, delay, palm])
	_shake[s] = maxf(_shake[s], vol * (0.3 if palm or f < 0 else 1.0))
	_quiet(s, 0.012)
	if f < 0:   # the chord leaves this one out: a fingertip rests on it
		_knock.volume_db = linear_to_db(vol * 0.35)
		_knock.play(LEAD - delay)
	else:
		var base: int = BAKED.reduce(func(a: int, b: int) -> int: return b if absi(b - f) < absi(a - f) else a)
		_turn[s] = 1 - _turn[s]
		var p: AudioStreamPlayer = _voices[s][_turn[s]]
		if p.has_meta("fade"):
			(p.get_meta("fade") as Tween).kill()   # still dying away from two plucks ago: its tween would stop the new note
		p.stream = _streams["%s%d_%d" % ["m" if palm else "s", s, base]]
		p.pitch_scale = pow(2.0, (f - base) / 12.0)
		p.volume_db = linear_to_db(vol * 0.62)
		p.play(LEAD - delay)
	_count_stroke()


## What this string was sounding dies away over `s_` seconds: struck again, or its finger lifted.
func _quiet(s: int, s_: float) -> void:
	var p: AudioStreamPlayer = _voices[s][_turn[s]]
	if p.playing:
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -60.0, s_)
		tw.tween_callback(p.stop)
		p.set_meta("fade", tw)


## The pick goes from where it is to `to` in `secs`, sounding every string it passes.
func sweep(to: float, secs: float) -> void:
	to = clampf(to, -EDGE, 5.0 + EDGE)
	var hit := []
	for s in (range(6) if to > pick else range(5, -1, -1)):
		if (s > pick and s <= to) if to > pick else (s < pick and s >= to):
			hit.append(s)
	var speed := absf(to - pick) / maxf(secs, 0.001)
	for s in hit:
		pluck(s, clampf(0.30 + speed / 130.0, 0.30, 1.0) * randf_range(0.93, 1.0), clampf(absf(s - pick) / maxf(speed, 0.001), 0.0, LEAD))
	_moved += hit.size()
	pick = to


## Space: down across them all, then up.
func strum() -> void:
	plucked.clear()
	pick = 5.0 + EDGE if _up_next else -EDGE
	var from := pick
	sweep(-EDGE if _up_next else 5.0 + EDGE, SWEEP)
	_swing = {"from": from, "to": pick, "t": 0.0}
	_up_next = not _up_next


func finger(c: String) -> void:
	c = "" if c == chord else c   # the same chord again: lift the hand
	var was := frets(chord)
	var now := frets(c)
	var slid := false
	for s in 6:
		if was[s] != now[s]:
			_quiet(s, 0.05)
			slid = slid or (s < 3 and was[s] > 0 and now[s] > 0)
	chord = c
	if slid and randf() < 0.35:
		_slide.pitch_scale = randf_range(0.9, 1.12)
		_slide.volume_db = randf_range(-26.0, -18.0)
		_slide.play()
	_show()


## Three strings close together are a strum: a bar of the song, if it is on this chord.
func _count_stroke() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _stroke_t > STROKE:
		_stroke_n = 0
	_stroke_t = now
	_stroke_n += 1
	if _stroke_n != 3 or song < 0:
		return
	var tune: Array = SONGS[song][1]
	if chord != tune[step * 2]:
		return
	bars += 1
	if bars >= int(tune[step * 2 + 1]):
		bars = 0
		step += 1
		if step * 2 >= tune.size():
			step = 0
			GameState.n.cozy = maxf(float(GameState.n.get("cozy", 0.0)), 45.0)
			_line.text = ["Not bad at all.", "Ada would have hummed along.", "Again?"].pick_random()
			_next.text = "That was %s" % SONGS[song][0]
			_dial.queue_redraw()
			return
		_turn_to(tune[step * 2])
	_show()


## The wheel that has this chord comes round.
func _turn_to(c: String) -> void:
	for i in WHEELS.size():
		if c in WHEELS[wheel]:
			return
		if c in WHEELS[i]:
			wheel = i


func _songbook() -> void:
	song = song + 1 if song < SONGS.size() - 1 else -1
	step = 0
	bars = 0
	if song >= 0:
		_turn_to(SONGS[song][1][0])
	_show()


# ---------------------------------------------------------------- sitting down with it

## `borrowed`: the shop's, for whoever hasn't one.
func start(borrowed := false) -> void:
	var hands: Hands = _keeper.hands
	if playing or GameState.ui_open or Hands.cat_in_arms() or not (borrowed or hands.held_key_now() == "guitar"):
		return
	if _ui == null:
		_load_sounds()
		_build_ui()
	playing = true
	GameState.ui_open = true
	Sfx.hush = true
	Input.use_accumulated_input = false   # a fast strum is many small moves, each with its own time
	chord = ""
	pick = -EDGE
	_up_next = false
	_in = 0.0
	_build_rig(hands)
	_ui.visible = true
	_show()


func leave() -> void:
	if not playing:
		return
	playing = false
	GameState.ui_open = false
	Sfx.hush = false
	Input.use_accumulated_input = true
	_down = false
	for s in 6:
		_quiet(s, 0.25)
	_rig.queue_free()
	_rig = null
	_ui.visible = false
	var hands: Hands = _keeper.hands
	if is_instance_valid(hands) and hands.held:
		hands.held.visible = true


func _input(e: InputEvent) -> void:
	if not playing:
		if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F and not GameState.ui_open and _keeper.hands.held_key_now() == "guitar":
			get_viewport().set_input_as_handled()
			start()
		return
	if e is InputEventMouseMotion:
		var now := Time.get_ticks_usec()
		var secs := clampf((now - int(get_meta("moved", now))) / 1e6, 0.001, 0.05)
		set_meta("moved", now)
		var to := clampf(pick - e.relative.y * PER_PX * float(GameState.settings.get("sens", 1.0)), -EDGE, 5.0 + EDGE)
		if _down:
			sweep(to, secs)
		else:
			pick = to
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_down = e.pressed
		plucked.clear()
		if _down and absf(pick - roundf(pick)) < 0.32 and pick > -0.32 and pick < 5.32:   # set down on a string, not between two
			pluck(roundi(pick), 0.62)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		for s in 6:
			_quiet(s, 0.06)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				finger(WHEELS[wheel][e.physical_keycode - KEY_1])
			KEY_Q, KEY_E:
				wheel = posmod(wheel + (1 if e.physical_keycode == KEY_E else -1), WHEELS.size())
				_show()
			KEY_SPACE:
				strum()
			KEY_TAB:
				_songbook()
			KEY_ESCAPE, KEY_F:
				leave()
	get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not playing:
		return
	_t += dt
	_in = minf(1.0, _in + dt * 2.6)
	var hands: Hands = _keeper.hands
	if hands.held:
		hands.held.visible = false   # the same guitar, now in your lap
	if _rig == null:
		return
	_rig.position.y = -0.5 * pow(1.0 - _in, 3.0) + sin(_t * 1.1) * 0.0016
	for s in 6:
		_shake[s] *= exp(-dt * (2.2 + s * 0.5))
		(_strings[s] as MeshInstance3D).set_blend_shape_value(0, _shake[s] * 0.34 * sin(_t * (211.0 + s * 37.0)))
	var at := pick
	if not _swing.is_empty():
		_swing.t += dt / 0.11   # slower than it sounds, or nobody would see it
		at = lerpf(_swing.from, _swing.to, smoothstep(0.0, 1.0, _swing.t))
		if _swing.t >= 1.0:
			_swing = {}
	_lift = lerpf(_lift, 0.0 if _down or not _swing.is_empty() else 1.0, 1.0 - exp(-dt * 22.0))
	_right.position = _spot(at, PICK_AT) + Vector3(0, 0, 0.002 + 0.012 * _lift)
	var f := frets(chord)
	var want := 0.0
	var n := 0
	for s in 6:
		_dots[s].visible = f[s] > 0
		if f[s] > 0:
			var y := lerpf(fret_y(f[s]), fret_y(f[s] - 1), 0.42)
			_dots[s].position = _spot(s, y) + Vector3(0, 0, 0.001)
			want += y
			n += 1
	_hand_y = lerpf(_hand_y, want / n if n else fret_y(3), 1.0 - exp(-dt * 16.0))
	_left.position.y = _hand_y


static func fret_y(n: int) -> float:
	return SADDLE + (NUT - SADDLE) * pow(2.0, -n / 12.0)


## On string `s` (or between two), `y` m up from the guitar's foot, in the model's own space.
static func _spot(s: float, y: float) -> Vector3:
	var k := (y - SADDLE) / (NUT - SADDLE)
	return Vector3((s / 5.0 - 0.5) * lerpf(SPREAD.x, SPREAD.y, k), y, lerpf(OFF.x, OFF.y, k))


func _build_rig(hands: Hands) -> void:
	_rig = Node3D.new()
	_rig.name = "GuitarRig"
	hands.view_root().add_child(_rig)
	var g := (load(MODEL) as PackedScene).instantiate() as Node3D
	# its neck to the left and a little up, its face tipped back at you, the low E nearest
	var b := Basis(Vector3.BACK, -0.13) * Basis(Vector3(0, 0.80, -0.60), Vector3.LEFT, Vector3(0, 0.60, 0.80)) * Basis.from_scale(Vector3.ONE * SIZE)
	g.transform = Transform3D(b, LAP - b * Vector3(0, PICK_AT, OFF.x))
	_rig.add_child(g)
	_strings = range(6).map(func(i: int) -> Node: return g.find_child("GuitarString%d" % i, true, false))
	var dot := g.find_child("GuitarDot", true, false) as Node3D
	_dots = [dot]
	for i in 5:
		var d := dot.duplicate() as Node3D
		dot.get_parent().add_child(d)
		_dots.append(d)
	_right = Node3D.new()
	g.add_child(_right)
	_pick_mesh = g.find_child("GuitarPick", true, false)
	_pick_mesh.reparent(_right, false)
	_pick_mesh.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, 1.2), Vector3.ZERO)
	_left = Node3D.new()
	g.add_child(_left)
	_left.position = Vector3(0, _hand_y, 0)
	for a in [_right, _left]:
		var left: bool = a == _left
		# in the guitar's space: the strumming arm comes over its near edge, the other round behind the neck, thumb over the top
		var arm := hands._make_arm({"pose": "grip", "at": Vector3(-0.026, -0.012, 0.052) if not left else Vector3(0.0, 0.0, 0.043), "r": 0.003 if not left else 0.0205,
			"dir": Vector3(-0.72, -0.42, 0.42) if not left else Vector3(-0.9, 0.25, -0.35), "along": Vector3(0.5, 0.3, 1.0) if not left else Vector3.UP,
			"back": Vector3(-0.2, 0.2, 1.0) if not left else Vector3(-0.3, 0, -1.0), "scale": 0.92 if not left else 0.88}, left)
		a.add_child(arm)


## Carried about: slung low in front of you, a hand round its neck.
func _build_held(hands: Hands) -> Node3D:
	var g := Node3D.new()
	var o := (load(MODEL) as PackedScene).instantiate() as Node3D
	for n in ["GuitarDot", "GuitarPick"]:
		o.find_child(n, true, false).free()
	o.basis = Basis(Vector3.BACK, -0.42) * Basis(Vector3(0, 0.80, -0.60), Vector3.LEFT, Vector3(0, 0.60, 0.80))
	o.position = Vector3(0.02, -0.15, 0.02) - o.basis * Vector3(0, PICK_AT, OFF.x)
	g.add_child(o)
	o.add_child(hands._make_arm({"pose": "grip", "r": 0.0205, "at": Vector3(0.0, 0.62, 0.043), "dir": Vector3(-0.9, -0.25, -0.35), "along": Vector3.UP, "back": Vector3(-0.3, 0, -1.0), "scale": 0.95}, true))
	return g


func _load_sounds() -> void:
	for s in 6:
		for f in BAKED:
			for k in ["s", "m"]:
				_streams["%s%d_%d" % [k, s, f]] = load(SFX + "%s%d_%d.wav" % [k, s, f])
		_voices.append([_player(), _player()])
	_knock = _player()
	_knock.stream = load(SFX + "dead.wav")
	_slide = _player()
	_slide.stream = load(SFX + "squeak.wav")


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	add_child(p)
	return p


# ---------------------------------------------------------------- the wheel, the chord and the songbook on screen

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 3
	add_child(_ui)
	_page = PixelUi.on_grid(CenterContainer.new())
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.anchor_bottom = 0.46
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.theme = PixelUi.theme()
	_ui.add_child(_page)
	var sheet := PixelUi.panel()
	_page.add_child(sheet)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(300, 0), 3, true)
	sheet.add_child(col)
	var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 8)
	col.add_child(row)
	_dial = Control.new()   # sized by _show
	_dial.draw.connect(_draw_dial)
	row.add_child(_dial)
	var words := PixelUi.fit(VBoxContainer.new(), Vector2(140, 0), 3, true)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	_title = PixelUi.label("", "PxName")
	_next = PixelUi.label("", "PxName")
	_line = PixelUi.label("", "PxBody")
	for l: Label in [_title, _next, _line]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(l)
	_keys = KbdLine.new()
	col.add_child(_keys)
	_keys.set_text("{1} to {6} chord · {Q} {E} more chords · hold {LMB} and cross the strings · {SPACE} strum · {RMB} palm · {TAB} songs · {ESC} put it down")


func _show() -> void:
	if song < 0:
		_title.text = "Just playing"
		_next.text = "Chords %d of %d" % [wheel + 1, WHEELS.size()]
		_line.text = "Pick a chord, then strum across the strings."
	else:
		var tune: Array = SONGS[song][1]
		_title.text = SONGS[song][0]
		_next.text = "%s  %d / %d" % [spoken(tune[step * 2]), bars, tune[step * 2 + 1]]
		var ahead := range(step + 1, mini(step + 4, tune.size() / 2)).map(func(i: int) -> String: return spoken(tune[i * 2]))
		_line.text = "Then " + ", ".join(ahead) if ahead else "Last one"
	_dial.custom_minimum_size = Vector2(150, 92) * _dial_px()
	_dial.queue_redraw()


## The chart as large as the words beside it, where the screen has the height.
static func _dial_px() -> int:
	var k := PixelUi.page_px()
	return k if PixelUi.window == null and (Engine.get_main_loop() as SceneTree).root.size.y / k >= 330 else PixelUi.px()


## A chord's name as written: Silkscreen has no small letters, and Em must not read as E M.
static func spoken(c: String) -> String:
	return c if "maj" in c else c.replace("m", "min")


## Six chords round a chart of the one you hold: strings upright, low E on the left, a dot for each finger.
func _draw_dial() -> void:
	var p := float(_dial_px())
	var font := PixelUi.pixel_font()
	var want: String = SONGS[song][1][step * 2] if song >= 0 else ""
	var write := func(t: String, at: Vector2, c: Color) -> void:   # centred on `at`
		var w: float = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(8 * p)).x
		var foot := Vector2(roundf((at.x * p - w / 2.0) / p) * p, (at.y + 3.0) * p)
		_dial.draw_string_outline(font, foot, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(8 * p), int(2 * p), PixelUi.EDGE)
		_dial.draw_string(font, foot, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(8 * p), c)
	for i in 6:   # clockwise from the top left, as they are numbered
		var c: String = WHEELS[wheel][i]
		var at := [Vector2(24, 14), Vector2(75, 7), Vector2(126, 14), Vector2(126, 74), Vector2(75, 84), Vector2(24, 74)][i] as Vector2
		var r := Rect2((at - Vector2(23, 7)) * p, Vector2(46, 14) * p)
		var on := PixelUi.GOLD if c == chord else PixelUi.DONE if c == want else PixelUi.CREAM
		_dial.draw_rect(Rect2(r.position, r.size - Vector2(0, p)), Color(on, 0.10 if on == PixelUi.CREAM else 0.33))
		_dial.draw_rect(Rect2(r.position.x, r.end.y - p, r.size.x, p), Color(on, 0.36 if on == PixelUi.CREAM else 0.9))
		write.call("%d %s" % [i + 1, spoken(c)], at, PixelUi.TEXT)
	var f := frets(chord)
	var o := Vector2(60, 26)
	var top := maxi(1, f.max() - 3)   # the chart's first fret
	for i in 5:
		_dial.draw_rect(Rect2((o + Vector2(0, i * 10)) * p, Vector2(31, 2 if i == 0 and top == 1 else 1) * p), PixelUi.TEXT)
	for s in 6:
		_dial.draw_rect(Rect2((o + Vector2(s * 6, 0)) * p, Vector2(1, 41) * p), PixelUi.TEXT_SOFT)
		if f[s] > 0:
			_dial.draw_rect(Rect2((o + Vector2(s * 6 - 2, (f[s] - top) * 10 + 3)) * p, Vector2(5, 5) * p), PixelUi.BERRY)
		else:
			write.call("x" if f[s] < 0 else "o", o + Vector2(s * 6 + 1, -5), PixelUi.TEXT_SOFT)
	if top > 1:
		write.call(str(top), o + Vector2(-7, 5), PixelUi.TEXT_SOFT)


# ---------------------------------------------------------------- `-- --check`, part "guitar"

const QUALITY := {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11], "sus2": [0, 2, 7], "sus4": [0, 5, 7], "add9": [0, 2, 4, 7]}
const ROOTS := {"C": 0, "C#": 1, "D": 2, "E": 4, "F": 5, "F#": 6, "G": 7, "A": 9, "B": 11}


## Every chord is made of its name's notes, on strings a sample reaches; a strum sounds them in order, spread out, and back again; buying it
## puts it in the hotbar; songs move on with the right chord only; putting it down gives everything back.
func check() -> String:
	for c: String in CHORDS:
		var root := c.left(2) if c.length() > 1 and c[1] == "#" else c.left(1)
		var notes: Array = QUALITY[c.substr(root.length())].map(func(i: int) -> int: return (i + int(ROOTS[root])) % 12)
		var has := {}
		var f := frets(c)
		for s in 6:
			if f[s] >= 0:
				has[(OPEN[s] + f[s]) % 12] = true
				if BAKED.all(func(b: int) -> bool: return absi(b - f[s]) > 1):
					return "%s: no sample near fret %d" % [c, f[s]]
		if f.size() != 6 or has.keys().any(func(n: int) -> bool: return n not in notes) or notes.any(func(n: int) -> bool: return not has.has(n) and n != notes[-1] and n != notes[2]):
			return "%s (%s) sounds %s, its notes are %s" % [c, CHORDS[c], has.keys(), notes]
		if c != "B7" and WHEELS.all(func(w: Array) -> bool: return c not in w):   # B7 is only Amos's (town_busker.gd)
			return c + " is on no wheel"
	for t in SONGS:
		if t[1].size() % 2 or range(0, t[1].size(), 2).any(func(i: int) -> bool: return not CHORDS.has(t[1][i])):
			return "%s has a chord nobody can play" % t[0]
	var gifts: Dictionary = GameState.g.get("gifts", {}).duplicate()
	var was := [GameState.n.get("sel"), GameState.n.get("handsFree", false), GameState.n.get("cozy", 0.0)]
	var bad := await _try()
	leave()
	song = -1
	GameState.g.gifts = gifts
	GameState.n.sel = was[0]
	GameState.n.handsFree = was[1]
	GameState.n.cozy = was[2]
	return bad


func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _try() -> String:
	var hands: Hands = _keeper.hands
	GameState.g.gifts = {}
	if "guitar" in hands.inv_items():
		return "a guitar nobody bought is in the hotbar"
	GameState.g.gifts = {"guitar": true}
	hands.select_slot("guitar")
	for i in 3:
		await get_tree().process_frame
	if hands.held_key != "guitar" or hands.held == null:
		return "the bought guitar can't be held"
	await _key(KEY_F)
	if not playing or not GameState.ui_open or _rig == null:
		return "F did not start it"
	if _strings.any(func(s: Node) -> bool: return s == null or (s as MeshInstance3D).get_blend_shape_count() == 0):
		return "the model's strings can't shake"
	for s in 6:   # where the script thinks the strings are, against the model
		var box: AABB = (_strings[s] as MeshInstance3D).mesh.get_aabb()
		if not box.grow(0.002).has_point(_spot(s, 0.5)):
			return "string %d is not where the pick looks for it" % s
	await _key(KEY_1)
	await _key(KEY_SPACE)
	if chord != "G" or plucked.map(func(p: Array) -> int: return p[1]) != [43, 47, 50, 55, 59, 67]:
		return "a G down strum played %s" % [plucked]
	if range(5).any(func(i: int) -> bool: return plucked[i + 1][3] <= plucked[i][3]) or plucked[-1][3] > LEAD:
		return "the strum's strings do not follow each other: %s" % [plucked]
	finger("D")
	strum()
	if plucked.map(func(p: Array) -> int: return p[1]) != [66, 62, 57, 50, -1, -1]:
		return "a D up strum played %s" % [plucked]
	pick = 0.5
	var press := InputEventMouseButton.new()   # between two strings, so the press alone sounds nothing
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	var move := InputEventMouseMotion.new()
	move.relative.y = -1.9 / (PER_PX * float(GameState.settings.get("sens", 1.0)))
	Input.parse_input_event(press)
	Input.parse_input_event(move)
	await get_tree().process_frame
	await get_tree().process_frame
	_down = false
	if plucked.map(func(p: Array) -> int: return p[0]) != [1, 2]:
		return "the pick passed strings 1 and 2 and played %s" % [plucked]
	song = 0
	step = 0
	bars = 0
	finger("C")
	_stroke_t = -1.0
	strum()
	if bars != 0:
		return "Silent Night went on with the wrong chord"
	finger("G")
	for i in 4:
		_stroke_t = -1.0
		strum()
	if step != 1 or bars != 0:
		return "four bars of G did not move Silent Night on (chord %d, bar %d)" % [step, bars]
	await _key(KEY_ESCAPE)
	if playing or GameState.ui_open or Sfx.hush or not Input.use_accumulated_input:
		return "putting it down left the game waiting"
	return ""
