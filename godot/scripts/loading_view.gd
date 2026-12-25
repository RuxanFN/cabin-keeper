class_name LoadingView
extends Control
## What the loading screen shows: the valley with its train (loading_train.gd), the little railway across the bottom right (the
## engine gets as far as the load has, the halt's signal turns green when the game is ready) and a keeper's tip, a new one every TIP_SECS.
## The curtain (curtain_show.gd) draws it in its own process, where the load can't make it stutter; where there is no curtain
## loading_screen.gd draws it itself. Both call `tick` every frame. It must not name a heavy script: the curtain has to start fast.

const FOLLOW := 2.2           ## how quickly the engine closes on the real progress (per second), easing in
const TIP_SECS := 7.0
const TIP_COLOR := Color("#F8E9CF")
const TIP_K := 1.2            ## the tip's words, against the HUD's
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

var train: LoadingTrain
var with_train := true        ## false: only the words and the railway, on the dark
var silent := false
var _ui: Control
var _rail: LoadingRail
var _tip: PixelHud.Words
var _tip_i := 0
var _tip_t := 0.0
var _shown := 0.0             ## progress the engine shows, 0..1; never ahead of the real load
var _speed := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if with_train:
		train = LoadingTrain.new()
		train.silent = silent
		add_child(train)
	_build_ui()


## The game is ready: the signal is green.
func done() -> void:
	_rail.ready_ = true


func tick(real_dt: float, goal: float) -> void:
	_tip_t += real_dt
	if _tip_t >= TIP_SECS:
		_tip_t = 0.0
		_next_tip()
	var was := _shown
	_speed = lerpf(_speed, (goal - _shown) * FOLLOW, 1.0 - exp(-real_dt * 5.0))   # it gathers way and brakes, no jerks
	_shown = clampf(_shown + _speed * real_dt, was, maxf(was, goal))
	_rail.at = _shown
	_rail.tick(real_dt, (_shown - was) / maxf(real_dt, 0.0001))


## Fade away off the game over `secs`, the words last: the signal shows its green a moment.
func leave(t: Tween, secs: float) -> void:
	if train:
		t.tween_property(train, "modulate:a", 0.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_ui, "modulate:a", 0.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	_corner(0.0, Vector2(0.62, 0.52), 0.62)   # the words' corner darkens softly, the railway's a little
	_corner(1.0, Vector2(0.50, 0.40), 0.42)
	_rail = LoadingRail.new()
	_rail.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rail.offset_right = -floorf(_margin().x / PixelUi.px()) * PixelUi.px()
	_rail.offset_bottom = -floorf(_margin().y / PixelUi.px()) * PixelUi.px()
	_ui.add_child(_rail)
	var tip_box := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 3) as VBoxContainer   # floating like the HUD: outlined pixel words
	tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_box.anchor_top = 1.0
	tip_box.anchor_bottom = 1.0
	tip_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var k := PixelUi.px()
	tip_box.offset_left = floorf(_margin().x / k) * k
	tip_box.offset_bottom = -floorf(_margin().y / k) * k
	_ui.add_child(tip_box)
	tip_box.add_child(PixelHud.text("KEEPER'S TIP", PixelUi.GOLD))
	_tip_i = randi() % TIPS.size()
	_tip = PixelHud.text(TIPS[_tip_i], TIP_COLOR, true)
	_tip.k = TIP_K
	_tip.wrap = mini(300, int((_ui.get_viewport_rect().size.x - _margin().x * 2.0) / k - LoadingRail.art_size().x - 24.0))   # art pixels: up to the railway on a narrow screen
	tip_box.add_child(_tip)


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


## A soft dark patch in a bottom corner, so the words read over the snow. `size` is in windows.
func _corner(x: float, part: Vector2, dark: float) -> void:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(0.015, 0.02, 0.05, dark), Color(0.015, 0.02, 0.05, dark * 0.55), Color(0.015, 0.02, 0.05, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(x, 1.0)
	tex.fill_to = Vector2(1.0 - x, 1.0)
	tex.width = 256
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0 if x == 0.0 else 1.0 - part.x
	r.anchor_right = part.x if x == 0.0 else 1.0
	r.anchor_top = 1.0 - part.y
	r.anchor_bottom = 1.0
	_ui.add_child(r)
