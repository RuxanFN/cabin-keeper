class_name TutorialCard
extends CanvasLayer
## The tutorial card and the edge arrow (1.0 `.tutcard`, `.tc-*`, `.tutarrow`, renderTutCard, tutEdgeArrow). The card floats
## low in the middle of the screen: a heading with progress dots, the goal in big letters, one line on how with the real
## keys, and the skip hint. 1.0 CSS, at 1280x720: .tutcard bottom 30px, width 640, padding 18px 26px 16px, centred, over a
## radial dark pool; .tc-head Silkscreen 11px .14em #FFC98A; .tc-goal Nunito 900 27px/1.2 (800 here); .tc-hint 700 17.5px
## /1.55 #F6E9D6, max-width 560; .tc-skip Silkscreen 10px .1em, opacity .62.

const AMBER := Color("#FFC98A")
const W := 1280.0
const H := 720.0

var _root: Control
var _card: PanelContainer
var _head: Label
var _dots: Control
var _goal: Label
var _hint: KbdLine
var _lost: Label
var _skip: KbdLine
var _arrow: Control
var _key := ""
var _dot_state := [0, 0, false]
var _fresh_t := 1.0
var _arrow_a := 0.0


func _ready() -> void:
	layer = 2
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_card = PanelContainer.new()   # sized by its text; the backdrop and the padded column both fill it
	_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_card.custom_minimum_size = Vector2(640, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_left = -320
	_card.offset_right = 320
	_card.offset_bottom = -30
	_card.visible = false
	_root.add_child(_card)
	var back := UiStyle.backdrop()
	_card.add_child(back)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 26)
	m.add_theme_constant_override("margin_right", 26)
	m.add_theme_constant_override("margin_top", 18)
	m.add_theme_constant_override("margin_bottom", 16)
	_card.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	m.add_child(v)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hb)
	_head = UiStyle.label(UiStyle.PIXEL, 11, AMBER, 0.14)
	hb.add_child(_head)
	_dots = Control.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	hb.add_child(_dots)
	v.add_child(_gap(9))
	_goal = UiStyle.label(UiStyle.UI_800, 27, UiStyle.CREAM)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_goal)
	v.add_child(_gap(7))
	_hint = KbdLine.new(UiStyle.UI_700, 17, Color("#F6E9D6"), 0.0, 12, Vector4(7, 5, 7, 3))   # `.tc-hint`
	v.add_child(_hint)
	_lost = UiStyle.label(UiStyle.UI_800, 14, AMBER)
	_lost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lost.text = "Lost? Follow the glowing marker, or the arrow at the edge of the screen"
	v.add_child(_lost)
	v.add_child(_gap(9))
	_skip = KbdLine.new(UiStyle.PIXEL, 10, UiStyle.CREAM, 0.1, 9, Vector4(5, 3, 5, 2))   # `.tc-skip`
	_skip.modulate.a = .62
	v.add_child(_skip)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.custom_minimum_size = Vector2(52, 52)
	_arrow.size = Vector2(52, 52)
	_arrow.pivot_offset = Vector2(26, 26)
	_arrow.draw.connect(_draw_arrow)
	_arrow.visible = false
	_root.add_child(_arrow)


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _rich(path: String, size: int, col: Color, spacing_em := 0.0) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", UiStyle.font(path, size, spacing_em))
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_color_override("default_color", col)
	r.add_theme_color_override("font_outline_color", Color(0.18, 0.12, 0.1, 0.7))
	r.add_theme_constant_override("outline_size", 3)
	return r


func _draw_dots() -> void:
	for i in int(_dot_state[1]):
		var c := Vector2(4 + i * 13, 4)
		var on: bool = i < int(_dot_state[0]) or (_dot_state[2] and i == int(_dot_state[0]))
		if i == int(_dot_state[0]) and not on:   # .cur: cream, with a gold ring
			_dots.draw_circle(c, 6, Color(1, .79, .54, .3))
			_dots.draw_circle(c, 4, UiStyle.CREAM)
		else:
			_dots.draw_circle(c, 4, AMBER if on else Color(1, .96, .91, .22))


## .tutarrow svg (viewBox 48, shown at 52px): the path M14 9 36 24 14 39 20 24Z, fill #FFC98A, stroke #2E1E1A 3.
func _draw_arrow() -> void:
	var k := 52.0 / 48.0
	var pts := PackedVector2Array([Vector2(14, 9) * k, Vector2(36, 24) * k, Vector2(14, 39) * k, Vector2(20, 24) * k])
	_arrow.draw_colored_polygon(pts, AMBER)
	var line := pts.duplicate()
	line.append(pts[0])
	_arrow.draw_polyline(line, UiStyle.BAR, 3.0 * k, true)


## `view` null hides the card. `marker` is the 3D marker (the arrow points at it when it is off screen).
func show_view(view, marker: Node3D, cam: Camera3D, t: float) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.drive_fp or LookoutBench.seated:   # driving in first person shows no UI but the car's keys (hud.gd); nor does the lookout bench
		view = null
	if view == null:
		_card.visible = false
		_key = ""
		_arrow.visible = false
		return
	var plain: Dictionary = view.duplicate()
	plain.erase("fresh")   # it is true for the first .6s of a step: only a change of text restarts the fade
	var key := JSON.stringify(plain)
	if key != _key:
		var new_step: bool = _key == "" or view.get("fresh", false) or view.get("ok", false)
		_key = key
		_apply(view)
		if new_step:
			_fresh_t = 0.0
	if _fresh_t < 1.0:   # .tutcard.fresh: tutCardIn .45s, fade in while rising 10px
		_fresh_t = minf(1.0, _fresh_t + get_process_delta_time() / .45)
		_card.modulate.a = _fresh_t
		_card.offset_bottom = -30 + (1.0 - _fresh_t) * 10
	_card.visible = true
	_edge_arrow(marker, cam, t)


func _apply(v: Dictionary) -> void:
	_head.text = String(v.head).to_upper()
	_dot_state = [int(v.dots[0]), int(v.dots[1]), v.get("ok", false)] if v.has("dots") else [0, 0, false]
	_dots.visible = v.has("dots")
	_dots.custom_minimum_size = Vector2(maxi(0, int(_dot_state[1]) * 13 - 5), 8)
	_dots.queue_redraw()
	var ok: bool = v.get("ok", false)
	_goal.text = ("✓  " if ok else "") + String(v.goal)
	_goal.add_theme_color_override("font_color", Color("#D8EBC6") if ok else UiStyle.CREAM)
	var hint: String = v.get("hint", "")
	_hint.visible = hint != ""
	_hint.set_color(Color("#E2F0D6") if ok else Color("#F6E9D6"))
	_hint.set_text(hint)
	_lost.visible = v.get("lost", false)
	_skip.visible = v.get("skip", false)
	_skip.set_text("{T} SKIP STEP · HOLD {T} SKIP TUTORIAL")


## When the thing to use is off screen (or behind you), an arrow at the edge of the screen points the way.
func _edge_arrow(marker: Node3D, cam: Camera3D, t: float) -> void:
	if marker == null or not marker.visible or cam == null:
		_arrow.visible = false
		return
	var l := cam.global_transform.affine_inverse() * marker.global_position
	var th := tan(deg_to_rad(cam.fov) * .5)
	var behind := l.z > 0.0
	var dz := maxf(absf(l.z), 0.001)
	var x := l.x / (dz * th * W / H)
	var y := l.y / (dz * th)
	if not behind and absf(x) < .88 and absf(y) < .82:
		_arrow.visible = false
		return
	var a := atan2(-y * H, x * W)
	var m := 64.0
	var k := minf((W / 2 - m) / maxf(absf(cos(a)), 1e-6), (H / 2 - m) / maxf(absf(sin(a)), 1e-6))
	_arrow.position = Vector2(clampf(W / 2 + cos(a) * k, m, W - m), clampf(H / 2 + sin(a) * k, H * .24, H * .7)) - Vector2(26, 26)   # kept off the corners, where the clock and meters sit
	_arrow.rotation = a
	_arrow.modulate.a = .75 + .25 * (.5 + .5 * cos(t * TAU))   # arrowNudge 1s: 100% to 75%
	_arrow.visible = true
