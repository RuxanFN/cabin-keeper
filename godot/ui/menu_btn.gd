class_name MenuBtn
extends Button
## 1.0's menu buttons (`.tbtn` and `.tbtn.primary`, shared by the title, pause menu, ledger, shop and admin panel), sized by
## CSS `--u` (`UiStyle.u()`, min(1vw, 1.72vh)).
## `.tbtn`: Silkscreen caps clamp(12, 1.06u, 19)px, ls .14em, #E9DAC6, opacity .74, padding .62u 16 .62u 30 (30/30 and centred in
## `.gm`). Selected (focus or hover): opacity 1, #FFF6E8, nudged 5px right (title only), a 15px flame at left 7 and a 2px
## gradient underline (#FFC98A to clear) at left 30, bottom .3u.
## `.tbtn.primary`: radius 10, gradient #EBA266 to #CC6C3C, text clamp(15, 1.12u, 21)px ls .08em #FFF6E8 with shadow 0 1 0
## rgba(70,30,12,.8), padding clamp(15,1.15u,22) clamp(28,2.1u,42) clamp(14,1.1u,21) clamp(50,3.5u,68), box-shadow = warm
## top edge, baked lip `0 3px 0 #8E4424` and a breathing orange halo (`tglow` 4.6s, .18 to .3, x1.55 selected), the flame at
## left clamp(18,1.35u,26) and a `small` line in Nunito 800 clamp(12,.9u,15) #FFE7C4.

const FLAME := preload("res://assets/ui/flame.svg")
const WARM := Color("#FFC98A")

var primary := false
var sub := ""
var flush := false:   ## on the title: `margin-left: -30px`, so the text lines up with the column and the flame hangs outside
	set(v):
		flush = v
		_apply_boxes()
var gm := false:   ## in an in-game menu (`.gm`): centred, 30px each side, no nudge
	set(v):
		gm = v
		_apply_boxes()
var _sel := false
var _t := randf() * 4.6
var _nudge := 0.0
var _u := 12.384
var _bg: Control


## `.tbtn`. `_legacy_size` is kept for old callers: the size now comes from `--u`.
static func quiet(text: String, _legacy_size := 0) -> MenuBtn:
	var b := MenuBtn.new()
	b.text = text
	b._setup()
	return b


## `.tbtn.primary`: `sub_text` is its `<small>` line (empty hides it).
static func main(text: String, sub_text := "", _legacy_size := 0) -> MenuBtn:
	var b := MenuBtn.new()
	b.primary = true
	b.text = text
	b.sub = sub_text
	b._setup()
	return b


func _setup() -> void:
	_u = UiStyle.u()
	flat = true
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	focus_mode = Control.FOCUS_ALL
	var size := roundi(clampf(_u * 1.12, 15, 21) if primary else clampf(_u * 1.06, 12, 19))
	add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, size, 0.08 if primary else 0.14))
	add_theme_font_size_override("font_size", size)
	_apply_boxes()
	var col := UiStyle.CREAM if primary else Color("#E9DAC6")
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, UiStyle.CREAM if primary or c != "font_color" else col)
	UiStyle.glow(self)
	if primary:
		UiStyle.shadow_only(self, Color(70 / 255.0, 30 / 255.0, 12 / 255.0, 0.8))   # text-shadow 0 1px 0 rgba(70,30,12,.8)
	if primary:   # the orange face is drawn on a child behind the text (a Button draws its text before its own _draw)
		_bg = Control.new()
		_bg.show_behind_parent = true
		_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg.draw.connect(_draw_primary_bg)
		add_child(_bg)
	focus_entered.connect(_set_sel.bind(true))
	focus_exited.connect(_set_sel.bind(false))
	mouse_entered.connect(grab_focus)
	modulate.a = 1.0 if primary else 0.74


func _apply_boxes() -> void:
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, _box())


func _box() -> StyleBox:
	var sb := StyleBoxEmpty.new()
	if primary:
		sb.content_margin_left = clampf(_u * 3.5, 50, 68)
		sb.content_margin_right = clampf(_u * 2.1, 28, 42)
		sb.content_margin_top = clampf(_u * 1.15, 15, 22)
		sb.content_margin_bottom = clampf(_u * 1.1, 14, 21) + (7.0 + clampf(_u * 0.9, 12, 15) if sub != "" else 0.0)   # small: margin-top 7, line-height 1
	else:
		sb.content_margin_left = 0.0 if flush else 30.0
		sb.content_margin_right = 30.0 if gm else 16.0
		var fsz := roundi(clampf(_u * 1.06, 12, 19))
		var trim := maxf(0.0, (UiStyle.font(UiStyle.PIXEL, fsz, 0.14).get_height(fsz) - fsz * 1.0) * 0.5)   # CSS `normal` line height is the em box; Godot's is taller
		sb.content_margin_top = _u * 0.62 - trim
		sb.content_margin_bottom = _u * 0.62 - trim
	return sb


func _set_sel(on: bool) -> void:
	if on and not _sel and is_visible_in_tree():
		Sfx.play("tick", null, 0.3, 1.25, "UI" if AudioServer.get_bus_index("UI") >= 0 else "SFX")   # a soft wooden tick as the flame moves
	_sel = on
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0 if (on or primary) else 0.74, 0.2)
	tw.tween_property(self, "_nudge", 5.0 if (on and not gm and not primary) else 0.0, 0.28)
	queue_redraw()


func _process(dt: float) -> void:
	_t += dt
	if _sel or primary:
		queue_redraw()
		if _bg:
			_bg.queue_redraw()


func _draw() -> void:
	if primary:
		_draw_primary_fg()
		return
	if not _sel:
		return
	draw_set_transform(Vector2(_nudge, 0))
	var shift := -30.0 if flush else 0.0
	draw_texture_rect(FLAME, Rect2(7 + shift, size.y * 0.5 - 8.5, 15, 15), false)   # `::before`: left 7, 15px, margin-top -8.5
	var l := 30.0 + shift
	var r := size.x - (30.0 if gm else 16.0)
	var y := size.y - _u * 0.3 - 2.0
	for i in 16:   # `linear-gradient(90deg, #FFC98A, transparent)`
		draw_rect(Rect2(l + (r - l) * i / 16.0, y, (r - l) / 16.0 + 1, 2), Color(WARM, 1.0 - float(i) / 16.0))
	draw_set_transform(Vector2.ZERO)


func _draw_primary_bg() -> void:
	var halo := 0.18 + 0.12 * (0.5 - 0.5 * cos(_t * TAU / 4.6))   # `tglow`
	halo *= (1.55 if _sel else 1.0) * 0.6   # StyleBoxFlat shadows are denser than a CSS blur
	var rect := Rect2(Vector2.ZERO, _bg.size)
	var warm := Color(1, 0.55, 0.235)
	var halo_box := StyleBoxFlat.new()
	halo_box.bg_color = Color(warm, 0.0)
	halo_box.set_corner_radius_all(10)
	halo_box.shadow_color = Color(warm, halo)
	halo_box.shadow_size = 22
	halo_box.draw(_bg.get_canvas_item(), rect)
	var halo2 := StyleBoxFlat.new()   # 0 0 64px 12px at .45 of it
	halo2.bg_color = Color(warm, 0.0)
	halo2.set_corner_radius_all(10)
	halo2.shadow_color = Color(warm, halo * 0.45)
	halo2.shadow_size = 44
	halo2.draw(_bg.get_canvas_item(), rect.grow(6))
	var lip := StyleBoxFlat.new()   # 0 3px 0 #8E4424
	lip.bg_color = Color("#8E4424")
	lip.set_corner_radius_all(10)
	lip.draw(_bg.get_canvas_item(), Rect2(rect.position + Vector2(0, 3), rect.size))
	UiStyle.draw_round_gradient(_bg, rect, 10.0, Color("#EBA266"), Color("#CC6C3C"))
	_bg.draw_rect(Rect2(rect.position + Vector2(10, 0), Vector2(rect.size.x - 20, 1)), Color(1, 0.918, 0.8, 0.6))   # inset 0 1 0 rgba(255,234,204,.6)
	_bg.draw_rect(Rect2(rect.position + Vector2(8, rect.size.y - 2), Vector2(rect.size.x - 16, 2)), Color(0.47, 0.19, 0.07, 0.3))   # inset 0 -2 0

func _draw_primary_fg() -> void:
	var px := clampf(_u * 1.4, 18, 24)
	var wob := sin(_t * TAU / 1.4)
	draw_texture_rect(FLAME, Rect2(clampf(_u * 1.35, 18, 26), size.y * 0.5 - px * 0.55 - 0.02 * px * wob, px, px * (0.97 - 0.03 * wob)), false)   # `tflick`
	if sub != "":
		var sz := roundi(clampf(_u * 0.9, 12, 15))
		var font := UiStyle.font(UiStyle.UI_800, sz, 0.02)
		var top := clampf(_u * 1.15, 15, 22) + clampf(_u * 1.12, 15, 21) + 7.0
		draw_string(font, Vector2(clampf(_u * 3.5, 50, 68), top + font.get_ascent(sz) + 1.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color("#FFE7C4", 0.92))
