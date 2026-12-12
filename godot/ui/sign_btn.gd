class_name SignBtn
extends Button
## The title's Continue: a small wooden plank hung on two chains under the logo sign. The word in cream pixel caps, the run
## it continues under it in Nunito. It sways on its chains like the logo; selected (focus or hover) it warms
## up and swings once, with a soft creak.

const WOOD := Color("#8F5D39")
const WOOD_LIT := Color("#A26A41")
const EDGE := Color("#4A2E22")
const CHAIN := Color("#8C8C88")

var sub := "":   ## the line under the word; empty hides it
	set(v):
		sub = v
		if _sub:
			_sub.text = v
			_sub.visible = v != ""
var _sub: Label
var _sel := false
var _t := randf() * 10.0
var _kick := 0.0   ## the swing when it is selected, dying away
var _lit := 0.0
var _u := 12.0
var _chain := 0.0  ## height of the chains above the plank


func _init(word: String) -> void:
	_u = UiStyle.u()
	text = word
	flat = true
	focus_mode = Control.FOCUS_ALL
	_chain = roundf(_u * 2.0)
	custom_minimum_size = Vector2(roundf(_u * 16.0), _chain + roundf(_u * 5.0))
	var px := roundi(clampf(_u * 1.5, 18, 30))
	add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, px, 0.1))
	add_theme_font_size_override("font_size", px)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, UiStyle.CREAM)
	UiStyle.glow(self)
	var sb := StyleBoxEmpty.new()   # the word sits in the plank's upper half, the sub line under it
	sb.content_margin_top = _chain + _u * 0.9
	sb.content_margin_bottom = _u * 2.4
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, sb)
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plank := Control.new()   # drawn behind the word (a Button draws its text before its own _draw)
	plank.show_behind_parent = true
	plank.set_anchors_preset(Control.PRESET_FULL_RECT)
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plank.draw.connect(_draw_plank.bind(plank))
	add_child(plank)
	_sub = UiStyle.label(UiStyle.UI_800, roundi(clampf(_u * 0.9, 13, 17)), Color("#F2CF8A"), 0.02)
	_sub.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sub.offset_top = _chain + _u * 2.9
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.visible = false
	add_child(_sub)
	focus_entered.connect(_set_sel.bind(true))
	focus_exited.connect(_set_sel.bind(false))
	mouse_entered.connect(grab_focus)
	resized.connect(func(): pivot_offset = Vector2(size.x * 0.5, 0.0))   # it hangs from the middle of its chains


func _set_sel(on: bool) -> void:
	if on and not _sel and is_visible_in_tree():
		Sfx.play("creak_small", null, 0.25, 1.15, "UI" if AudioServer.get_bus_index("UI") >= 0 else "SFX")
		_kick = 1.0
	_sel = on


func _process(dt: float) -> void:
	_t += dt
	_kick = maxf(0.0, _kick - dt * 0.9)
	_lit = move_toward(_lit, 1.0 if _sel else 0.0, dt * 5.0)
	rotation = sin(_t * 0.63) * 0.012 + sin(_t * 7.0) * 0.05 * _kick * _kick
	get_child(0).queue_redraw()


func _draw_plank(c: Control) -> void:
	var w := c.size.x
	var top := _chain
	var h := c.size.y - top
	for x in [w * 0.2, w * 0.8]:   # the chains: open links, alternate ones seen edge-on
		var links := int(top / 7.0)
		for k in links:
			var r := Rect2(x - (3.0 if k % 2 == 0 else 1.0), k * 7.0, 6.0 if k % 2 == 0 else 2.0, 9.0)
			c.draw_rect(r, CHAIN, k % 2 != 0, 2.0 if k % 2 == 0 else -1.0)
	var body := Rect2(0, top, w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = WOOD.lerp(WOOD_LIT, _lit)
	sb.border_color = EDGE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(2, 5)
	sb.draw(c.get_canvas_item(), body)
	for f in [0.36, 0.68]:   # the board seams
		c.draw_rect(Rect2(6, body.position.y + h * f, w - 12, 2), Color(EDGE, 0.45))
	for x in [w * 0.06, w * 0.94 - 6]:   # nail heads
		c.draw_rect(Rect2(x, body.position.y + 9, 6, 6), Color("#3A2A22"))
	if _lit > 0.01:   # a warm edge when selected, like the flame on the other buttons
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color(0, 0, 0, 0)
		glow.border_color = Color(UiStyle.AMBER, 0.55 * _lit)
		glow.set_border_width_all(2)
		glow.set_corner_radius_all(5)
		glow.draw(c.get_canvas_item(), body.grow(3))
