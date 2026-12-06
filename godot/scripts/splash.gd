extends Node
## The game's main scene: the KC Studios splash (port of cabin-keeper/kc-splash.js), then the title.
## A pixel cabin roof builds over the letters KC, the chimney smokes, the studio name types in, everything fades (about 5.5 s).
## A left click skips to the end. The fire crackle (fireplace.mp3) starts as the roof builds and dies away under the fade.
## The title loads on a thread from the first frame (about 4 s) while the logo plays. Building it and drawing its first
## frame then block the main thread for about 3 s (the inn dresses itself; the renderer sets up the scene), and anything
## moving on screen would visibly freeze. So at T_OUT the smoke, snow and glow pulse ease out (SETTLE) and leave the logo
## perfectly still; the title is built behind the still logo, and once its frames run smoothly the logo fades off it.
## Launch flags that mean "go straight to a scene" (`--check`, `--inn`, `--road`, `--world`, `--shots`) skip it, unless `--title` is given.

const TITLE := "res://scenes/title.tscn"
const MAIN := "res://scenes/main.tscn"
const FONT := preload("res://assets/fonts/silkscreen-latin-400-normal.woff2")
const ROOF := ["......#......", ".....###.....", "....#####....", "...#######...", "..#########..", ".###########.", "#############"]
const K := ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"]
const C := [".####", "#....", "#....", "#....", "#....", "#....", ".####"]
const NIGHT := Color("#0B1020")
const ROOF_C := Color("#D9824B")
const ROOF_TOP := Color("#E9A15F")
const LETTERS := Color("#FFF6E8")
const CHIMNEY := Color("#7C6B64")
const WORD := Color("#FFE7C4")
const T_ROOF := 0.5
const T_CHIMNEY := 1.15
const T_LETTERS := 1.4
const T_SMOKE := 1.7
const T_GLOW := 1.0
const T_WORD := 2.3
const T_OUT := 4.8
const T_FADE := 0.8
const NAME := "KC STUDIOS"
const GRID_W := 13
const TOP := 4

var _args := OS.get_cmdline_user_args()
var _fast := false         ## --check / --shot: skip the splash after a moment
var _t := 0.0
var _out_t := -1.0         ## seconds since the fade began, -1 before
var _settle := -1.0        ## seconds since the logo began to settle, -1 before
var _crackle: AudioStreamPlayer
var _crackle_on := false
var _flakes: Array = []
var _glow: GradientTexture2D
var _canvas: Control
var _title: Node
var _bg: ColorRect        ## the dark behind the logo: it hides the title until the logo fades
var _smooth := 0          ## smooth frames in a row since the title was built
var _still := 0           ## frames drawn perfectly still, before building
const SMOOTH := 3
const SETTLE := 0.6       ## the smoke, snow and glow pulse ease out


func _ready() -> void:
	Cheats.install(get_tree())
	var direct := false
	for flag in ["--check", "--inn", "--road", "--world", "--shots"]:
		direct = direct or flag in _args
	if direct and "--title" not in _args:
		# --road / --inn / --world start in the seamless world, whose root is the mountain inn (world.gd)
		var to := "res://scenes/mountain_inn.tscn" if ("--road" in _args or "--inn" in _args or "--world" in _args) else MAIN
		get_tree().change_scene_to_file.call_deferred(to)
		return
	_fast = "--check" in _args or "--shot" in _args
	ResourceLoader.load_threaded_request(TITLE, "PackedScene", true)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_splash)
	_bg = ColorRect.new()
	_bg.color = NIGHT
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_bg)
	layer.add_child(_canvas)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		_flakes.append({"x": rng.randf(), "y": rng.randf(), "v": 0.018 + rng.randf() * 0.03, "s": rng.randf() * TAU, "a": 0.15 + rng.randf() * 0.35})
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.85, 0.51, 0.29, 0.30), Color(0.85, 0.51, 0.29, 0.10), Color(0.85, 0.51, 0.29, 0.0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = grad
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 256
	_crackle = AudioStreamPlayer.new()
	var stream = load("res://assets/sfx/fireplace.mp3")
	if stream:
		_crackle.stream = stream
		add_child(_crackle)
	RenderingServer.set_default_clear_color(NIGHT)


func _process(dt: float) -> void:
	if _canvas == null:
		return
	if _settle < 0.0:
		_t += dt
		if _t >= T_OUT or (_fast and _t > 0.3):
			_settle = 0.0
	elif _settle < SETTLE:
		_settle += dt
		_t += dt
	elif _title == null:   # perfectly still: build the title behind the logo once it has loaded
		_still += 1
		if _still >= 2 and ResourceLoader.load_threaded_get_status(TITLE) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var packed: PackedScene = ResourceLoader.load_threaded_get(TITLE)
			_title = (packed if packed else load(TITLE)).instantiate()
			get_tree().root.add_child(_title)
			get_tree().current_scene = _title
			_title._music.stream_paused = true   # 1.0 splashOn: the menu music waits for the splash to go
	elif _smooth < SMOOTH:   # its first frames are slow; the logo waits them out
		_smooth = _smooth + 1 if dt < 0.05 else 0
	else:
		if _out_t < 0.0:
			_title._music.stream_paused = false
		_out_t = maxf(_out_t, 0.0) + dt
		_bg.modulate.a = 1.0 - clampf(_out_t / T_FADE, 0.0, 1.0)
		if _out_t >= T_FADE:
			queue_free()
			return
	if not _crackle_on and _t >= T_ROOF and _crackle.stream:
		_crackle_on = true
		_crackle.volume_db = -80.0
		_crackle.play(3.0)
	if _crackle_on and _crackle.playing:
		var amb: float = GameState.settings.get("amb", 0.8)
		var k := 1.0 if _out_t < 0.0 else clampf(1.0 - _out_t / T_FADE, 0.0, 1.0)
		var fade_in := clampf((_t - T_ROOF) / 0.5, 0.0, 1.0)
		_crackle.volume_db = -80.0 if amb <= 0.0 else linear_to_db(amb * 0.9 * k * fade_in)
		if k <= 0.0:
			_crackle.stop()
	_canvas.queue_redraw()


## 0 while the logo plays, rising to 1 as it settles still.
func _calm() -> float:
	return 0.0 if _settle < 0.0 else clampf(_settle / SETTLE, 0.0, 1.0)


func _input(e: InputEvent) -> void:
	if _canvas == null:
		return
	if e is InputEventKey or e is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _settle < 0.0:
			_settle = 0.0


func _px() -> float:
	var s := _canvas.size
	return maxf(4.0, roundf(minf(s.x, s.y) * 0.024))


func _draw_splash() -> void:
	var s := _canvas.size
	var px := _px()
	var master := 1.0 if _out_t < 0.0 else 1.0 - clampf(_out_t / T_FADE, 0.0, 1.0)
	_canvas.modulate.a = master
	_canvas.draw_rect(Rect2(Vector2.ZERO, s), NIGHT)
	# snow
	var size := maxf(2.0, roundf(px * 0.28))
	var calm := _calm()
	for f in _flakes:
		f.y += f.v * get_process_delta_time() * (1.0 - calm)
		f.s += get_process_delta_time() * 0.7 * (1.0 - calm)
		if f.y > 1.02:
			f.y = -0.02
		var x := roundf((f.x + sin(f.s) * 0.006) * s.x / size) * size
		var y := roundf(f.y * s.y / size) * size
		_canvas.draw_rect(Rect2(x, y, size, size), Color(1.0, 0.965, 0.91, f.a * (1.0 - calm)))
	# layout: mark, gap, word, centred as a column
	var gap := px * 1.6
	var fs := int(px * 1.9)
	var col_h := 19.0 * px + gap + fs
	var top := (s.y - col_h) * 0.5
	var origin := Vector2((s.x - GRID_W * px) * 0.5, top)
	# glow
	var gw := px * 34.0
	var ga := clampf((_t - T_GLOW) / 1.4, 0.0, 1.0)
	if _t > T_GLOW + 1.4:
		ga *= 0.9 + 0.1 * sin(_t * 2.4) * (1.0 - calm)
	_canvas.draw_texture_rect(_glow, Rect2(s.x * 0.5 - gw * 0.5, s.y * 0.46 - gw * 0.5, gw, gw), false, Color(1, 1, 1, ga))
	# smoke puffs leave the chimney one after another, forever
	for i in 3:
		var d := T_SMOKE + i * 0.8
		if _t >= d:
			var k := fposmod(_t - d, 2.4) / 2.4
			var a := lerpf(0.0, 0.6, k / 0.12) if k < 0.12 else (lerpf(0.6, 0.35, (k - 0.12) / 0.48) if k < 0.6 else lerpf(0.35, 0.0, (k - 0.6) / 0.4))
			_cell(origin, px, 9 + (i % 2) + k, 1.0 + TOP - k * 4.0, Color(LETTERS, a * (1.0 - calm)))
	# chimney, then the roof builds from the eave up to the peak, each row from the middle outwards
	for r in range(4, 1, -1):
		for c in [9, 10]:
			_drop(origin, px, c, r, CHIMNEY, T_CHIMNEY + (4 - r) * 0.07)
	for r in ROOF.size():
		for c in ROOF[r].length():
			if ROOF[r][c] == "#":
				_drop(origin, px, c, r, ROOF_TOP if r < 2 else ROOF_C, T_ROOF + (6 - r) * 0.09 + absf(c - 6) * 0.012)
	# the letters sweep in column by column
	for pair in [[K, 1], [C, 7]]:
		var rows: Array = pair[0]
		for r in rows.size():
			for c in rows[r].length():
				if rows[r][c] == "#":
					var d: float = T_LETTERS + (pair[1] + c) * 0.035 + r * 0.012
					if _t >= d:
						_cell(origin, px, pair[1] + c, 8 + r + TOP, Color(LETTERS, clampf((_t - d) / 0.2, 0.0, 1.0)))
	# the studio name types in, letter by letter
	var spacing := fs * 0.24
	var widths := 0.0
	for ch in NAME:
		widths += FONT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + spacing
	var x := (s.x - (widths - spacing)) * 0.5
	var base := top + 19.0 * px + gap + fs * 0.85
	for i in NAME.length():
		var d := T_WORD + i * 0.06
		var ch := NAME[i]
		var w := FONT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if _t >= d:
			var k := clampf((_t - d) / 0.18, 0.0, 1.0)
			var p := Vector2(x, base + (1.0 - k) * fs * 0.25)
			_canvas.draw_string_outline(FONT, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(px * 0.5), Color(0.18, 0.12, 0.1, k))
			_canvas.draw_string(FONT, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(WORD, k))
		x += w + spacing


## One pixel of the mark that drops in 2 mark-pixels over 0.27 s from `delay`.
func _drop(origin: Vector2, px: float, c: int, r: int, color: Color, delay: float) -> void:
	if _t < delay:
		return
	var k := clampf((_t - delay) / 0.27, 0.0, 1.0)
	_cell(origin, px, c, r + TOP - (1.0 - k) * 2.0, Color(color, k))


func _cell(origin: Vector2, px: float, c: float, r: float, color: Color) -> void:
	_canvas.draw_rect(Rect2(origin.x + roundf(c * px), origin.y + roundf(r * px), px, px), color)
