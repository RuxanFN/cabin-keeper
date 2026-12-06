class_name LoadingScreen
extends CanvasLayer
## The loading screen `GameState.travel` puts up between scenes (the title into the game). It loads the next scene on a worker
## thread (`ResourceLoader.load_threaded_request`) and shows its real progress.
## The picture: the inn late at night from out by the yard fence, front left: the gable's string lights, warm windows and
## the porch glow, chimney smoke, stars and light snow, the camera creeping in very slowly. It is the scene we are leaving,
## seen through a camera of our own: the title already has the inn, yard, woods and sky up, so the screen costs no building
## (building its own copy froze for 2 s). A scene without an `Inn` gets a plain night backdrop.
## At the end a freeze-frame of the screen stays up while the new scene builds and settles, then fades off it: no black gaps.
## The progress is a string of lights hung across the bottom right: a bulb lights for every tenth of the load. A keeper's
## tip sits bottom left, a new one every TIP_SECS.
## `--loading-shot <png>` saves a screenshot a moment after the screen comes up (`-- --title --check --loading-shot x.png`).

const CAM_FROM := Vector3(-12.2, 5.6, 14.2)   ## high by the yard fence, front left, over the yard pines: the fence leads in
const CAM_TO := Vector3(-11.8, 5.35, 13.7)
const LOOK_AT := Vector3(-2.0, 2.0, 0.5)        ## the cabin sits right of centre, the sky and woods on the left
const HOUR := 23.5            ## NightClock.hold: deep night, the moon up and the stars out
const DIP_OUT := 0.3          ## a quick dip from the old view...
const DIP_IN := 0.5           ## ...up into the loading screen
const ARRIVE := 0.8           ## the freeze-frame fades off the new scene
const SETTLE_MAX := 2.0       ## seconds to wait at most for the new scene's frames to come smoothly
const MIN_SHOW := 2.4         ## seconds the screen stays up at least, so it never flashes past
const FILL_RATE := 0.85       ## how fast the lights catch up with the real progress (per second)
const BULBS := 10
const TIP_SECS := 7.0
const NIGHT := Color(0.04, 0.05, 0.09)
const AMBER := Color("#F2C14E")
const GLASS := Color(0.62, 0.68, 0.8, 0.28)
const WIRE := Color(0.09, 0.07, 0.07, 0.9)
const TIPS := [
	"Your notebook (J) keeps the night's jobs, recipes and notes.",
	"Stir the soup in steady circles, then season it: salt first, herbs after.",
	"Set the lantern down with G. E picks it up again.",
	"E on a curtain draws it shut or opens it.",
	"Old Halvard pays a quarter more for fish than the notebook does.",
	"Porch visitors never come in. The polar bear would like a fish.",
	"A resident with a \"!\" over their head has something to ask you.",
	"Light the bonfire out back with a log to warm up in the yard.",
	"Snow left on the porch tonight is still there tomorrow night.",
	"Wolves only call in the small hours.",
	"Crouch, and the chickadees let you come closer.",
	"B opens the shop and Decorate. The first look in each category is free.",
	"Fresh from the sauna, the hole in the pond ice makes a bracing plunge.",
	"Tap T to skip a tutorial step, hold it to skip them all.",
]

var target := ""
var _args := OS.get_cmdline_user_args()
var _cam: Camera3D
var _ui: Control
var _lights: Control
var _tip: Label
var _tip_i := 0
var _fade: ColorRect
var _glow: GradientTexture2D
var _loading := false
var _shown := 0.0             ## progress the lights show, 0..1; never ahead of the real load
var _up := 0.0                ## real seconds the screen has been up
var _tip_t := 0.0
var _t := 0.0
var _shot_done := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color(NIGHT, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	var ok := ResourceLoader.load_threaded_request(target, "PackedScene", true) == OK
	if not ok:
		push_error("loading screen: can't load %s" % target)
	await _tween(_fade, "color:a", 1.0, DIP_OUT)
	if not ok:
		_leave(null)
		return
	var host := get_tree().current_scene
	if host and host.get_node_or_null("Inn"):
		_cam = Camera3D.new()
		_cam.fov = 34.0   # a long lens flattens the cabin into a picture
		host.add_child(_cam)
		_cam.make_current()
		for l in host.find_children("*", "CanvasLayer", true, false):
			l.visible = false   # the title's menu, the game's HUD
	else:
		var bg := ColorRect.new()
		bg.color = NIGHT
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	_build_ui()
	move_child(_fade, -1)
	_loading = true
	_process(0.0)   # the camera is in place before the first frame shows
	await get_tree().process_frame   # the new view's first frames (shadows, shaders) render under the dark
	await get_tree().process_frame
	await _tween(_fade, "color:a", 0.0, DIP_IN)


func _process(dt: float) -> void:
	if not _loading:
		return
	var real_dt := dt / maxf(Engine.time_scale, 0.001)   # --check runs the title at time_scale 4
	_up += real_dt
	_t += real_dt
	if _cam:
		NightClock.hold = HOUR
		_cam.position = CAM_FROM.lerp(CAM_TO, smoothstep(0.0, 40.0, _t))   # a slow creep in, never quite still
		_cam.look_at(LOOK_AT, Vector3.UP)
	var p := []
	var st := ResourceLoader.load_threaded_get_status(target, p)
	if st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		push_error("loading screen: %s failed to load" % target)
		_loading = false
		_leave(null)
		return
	var real: float = 1.0 if st == ResourceLoader.THREAD_LOAD_LOADED else float(p[0]) if p.size() > 0 else 0.0
	_shown = move_toward(_shown, real, real_dt * FILL_RATE)
	_tip_t += real_dt
	if _tip_t >= TIP_SECS:
		_tip_t = 0.0
		_next_tip()
	_lights.queue_redraw()
	if "--loading-shot" in _args and not _shot_done and _up > 1.6:
		_shot_done = true
		var path := _args[_args.find("--loading-shot") + 1]
		get_viewport().get_texture().get_image().save_png(path)
		print("loading screen shot saved to %s" % path)
	if st == ResourceLoader.THREAD_LOAD_LOADED and _shown >= 1.0 and _up >= MIN_SHOW:
		_loading = false
		_leave(ResourceLoader.load_threaded_get(target))


func _input(e: InputEvent) -> void:
	if e is InputEventKey or e is InputEventMouseButton:
		get_viewport().set_input_as_handled()   # nothing reaches the old or new scene while this is up


## Freeze the screen as it is, swap the new scene in under it, wait for it to run smoothly, then fade the freeze-frame off.
func _leave(packed: PackedScene) -> void:
	if _loading or _ui:
		await get_tree().create_timer(0.35, true, false, true).timeout   # let the last bulb be seen lit
	var still: TextureRect = null
	if DisplayServer.get_name() != "headless":   # --headless (the checks) never draws, so frame_post_draw never comes
		await RenderingServer.frame_post_draw
		still = TextureRect.new()
		still.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
		still.set_anchors_preset(Control.PRESET_FULL_RECT)
		still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		still.stretch_mode = TextureRect.STRETCH_SCALE
		still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(still)
	for c in get_children():
		if c != still:
			c.queue_free()   # the live words, lights and fade: the freeze-frame has them all
	NightClock.hold = -1.0
	get_tree().unload_current_scene()   # first: two NightSky nodes at once fight over the tree's node_added signal
	var next: Node = packed.instantiate() if packed else load(target).instantiate()
	get_tree().root.add_child(next)
	get_tree().current_scene = next
	var waited := 0.0
	var smooth := 0
	while smooth < 3 and waited < SETTLE_MAX:   # shaders compile and the inn dresses itself over its first frames
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var dt := (Time.get_ticks_usec() - t0) / 1000000.0
		waited += dt
		smooth = smooth + 1 if dt < 0.05 else 0
	if still:
		await _tween(still, "modulate:a", 0.0, ARRIVE)
	queue_free()


func _tween(obj: Object, prop: String, to: float, secs: float) -> void:
	var t := create_tween().set_ignore_time_scale(true)
	t.tween_property(obj, prop, to, secs)
	await t.finished


# --- the words and the lights ---------------------------------------------------------------------

func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	var shade := TextureRect.new()   # the bottom fifth darkens a little so the words read over the snow
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(0.03, 0.03, 0.06, 0.0), Color(0.03, 0.03, 0.06, 0.55)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 0.72
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	var gg := Gradient.new()   # a small warm halo for a lit bulb
	gg.offsets = PackedFloat32Array([0.0, 1.0])
	gg.colors = PackedColorArray([Color(AMBER, 0.32), Color(AMBER, 0.0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = gg
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 64
	_glow.height = 64
	_lights = Control.new()
	_lights.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lights.draw.connect(_draw_lights)
	_ui.add_child(_lights)
	var u := UiStyle.u()
	var tip_box := VBoxContainer.new()
	tip_box.add_theme_constant_override("separation", roundi(u * 0.55))
	tip_box.anchor_top = 1.0
	tip_box.anchor_bottom = 1.0
	tip_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tip_box.offset_left = _margin().x
	tip_box.offset_bottom = -_margin().y
	tip_box.offset_right = _margin().x + _ui.get_viewport_rect().size.x * 0.5
	_ui.add_child(tip_box)
	var head := UiStyle.label(UiStyle.PIXEL, roundi(clampf(u * 0.95, 10.0, 22.0)), UiStyle.GOLD, 0.12, HORIZONTAL_ALIGNMENT_LEFT)
	head.text = "KEEPER'S TIP"
	tip_box.add_child(head)
	_tip = UiStyle.label(UiStyle.PIXEL, roundi(clampf(u * 1.3, 13.0, 30.0)), UiStyle.CREAM, 0.02, HORIZONTAL_ALIGNMENT_LEFT)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_box.add_child(_tip)
	_tip_i = randi() % TIPS.size()
	_tip.text = TIPS[_tip_i]


func _next_tip() -> void:
	var t := create_tween().set_ignore_time_scale(true)
	t.tween_property(_tip, "modulate:a", 0.0, 0.4)
	t.tween_callback(func():
		_tip_i = (_tip_i + 1) % TIPS.size()
		_tip.text = TIPS[_tip_i])
	t.tween_property(_tip, "modulate:a", 1.0, 0.5)


## Screen margins: 6% of the width (at least 28 px) and 7% of the height.
func _margin() -> Vector2:
	var s := _ui.get_viewport_rect().size
	return Vector2(maxf(28.0, roundf(s.x * 0.06)), maxf(20.0, roundf(s.y * 0.07)))


## One art pixel in screen pixels: whole numbers only, so the lights stay crisp at every resolution.
func _px() -> float:
	var s := _lights.size
	return maxf(2.0, roundf(minf(s.x, s.y) / 200.0))


## The string of lights: a dark wire swagged between three tacks, a bulb hanging from it every 9 art pixels, lit left to
## right as the load goes on. The bulb being lit fades up; lit bulbs breathe a little.
func _draw_lights() -> void:
	var px := _px()
	var m := _margin()
	var s := _lights.size
	var step := 9
	var span := step * (BULBS - 1) + 6         # art pixels from the first tack to the last
	var x0 := s.x - m.x - span * px
	var y0 := s.y - m.y - 14.0 * px             # the tack line; the bulbs hang below it
	var swags := 2
	var sag := 3.0
	var wire_y := func(i: float) -> float:      # art-pixel x along the string -> sag in art pixels
		var k := fposmod(i / (span / float(swags)), 1.0)
		return sag * 4.0 * k * (1.0 - k)
	for i in span + 1:
		var y: float = roundf(wire_y.call(float(i)))
		_lights.draw_rect(Rect2(x0 + i * px, y0 + y * px, px, px), WIRE)
	for i in swags + 1:   # tacks
		var tx := x0 + roundf(i * span / float(swags)) * px
		_lights.draw_rect(Rect2(tx - px, y0 - px, px * 3.0, px * 2.0), Color(0.16, 0.11, 0.09))
	var lit := _shown * BULBS
	for b in BULBS:
		var ax := 3 + b * step
		var ay: float = roundf(wire_y.call(float(ax)))
		var bx := x0 + (ax - 1) * px
		var by := y0 + (ay + 1.0) * px
		var k := clampf(lit - b, 0.0, 1.0)
		var breathe := 0.94 + 0.06 * sin(_t * 1.7 + b * 1.3)
		if k > 0.0:
			var gw := px * 14.0
			_lights.draw_texture_rect(_glow, Rect2(bx + px * 1.5 - gw * 0.5, by + px * 2.5 - gw * 0.5, gw, gw), false, Color(1, 1, 1, k * breathe))
		_lights.draw_rect(Rect2(bx + px, by, px, px), Color(0.2, 0.15, 0.12))   # the socket, then 3x2 of glass and a tip
		var glass := GLASS.lerp(Color(AMBER, 1.0), k * breathe)
		_lights.draw_rect(Rect2(bx, by + px, px * 3.0, px * 2.0), glass)
		_lights.draw_rect(Rect2(bx + px, by + px * 3.0, px, px), glass)
		if k > 0.0:   # the hot spot
			_lights.draw_rect(Rect2(bx, by + px, px, px), Color(UiStyle.CREAM, k * 0.85))
