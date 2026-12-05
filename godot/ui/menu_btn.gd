class_name MenuBtn
extends Button
## 1.0's menu buttons (`.tbtn` and `.tbtn.primary`, shared by the title, pause menu, ledger, shop and admin panel).
## Quiet: pixel caps in cream, dimmed; focused or hovered it brightens, nudges right and gets a little flame and a warm
## underline. Primary: Ada's orange, with the lit flame and a second line (`small`) in Nunito 800.

const FLAME := preload("res://assets/ui/flame.svg")
const WARM := Color("#FFC98A")

var primary := false
var sub := ""
var _sel := false


static func quiet(text: String, size := 19) -> MenuBtn:
	var b := MenuBtn.new()
	b.text = text
	b._setup(size)
	return b


## `.tbtn.primary`: `sub` is its `<small>` line (empty hides it).
static func main(text: String, sub_text := "", size := 21) -> MenuBtn:
	var b := MenuBtn.new()
	b.primary = true
	b.text = text
	b.sub = sub_text
	b._setup(size)
	return b


func _setup(size: int) -> void:
	flat = true
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	focus_mode = Control.FOCUS_ALL
	add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, size, 0.08 if primary else 0.14))
	add_theme_font_size_override("font_size", size)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, _box(s))
	var col := UiStyle.CREAM if primary else Color("#E9DAC6")
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, UiStyle.CREAM if primary or c != "font_color" else col)
	UiStyle.glow(self)
	if primary:
		add_theme_color_override("font_outline_color", Color(0.27, 0.12, 0.05, 0.8))
	focus_entered.connect(_set_sel.bind(true))
	focus_exited.connect(_set_sel.bind(false))
	mouse_entered.connect(grab_focus)
	modulate.a = 1.0 if primary else 0.74


func _box(state: String) -> StyleBox:
	var sb := StyleBoxFlat.new()
	sb.content_margin_left = 50.0 if primary else 30.0
	sb.content_margin_right = 30.0 if primary else 16.0
	sb.content_margin_top = 13.0 if primary else 9.0
	sb.content_margin_bottom = (13.0 + (20.0 if sub != "" else 0.0)) if primary else 9.0
	if not primary:
		sb.bg_color = Color(0, 0, 0, 0)
		return sb
	sb.set_corner_radius_all(10)
	var lit := state in ["hover", "focus", "hover_pressed"]
	sb.bg_color = Color("#EBA266").lerp(Color("#CC6C3C"), 0.5)   # CSS gradient #EBA266 to #CC6C3C, flat here
	if lit:
		sb.bg_color = sb.bg_color.lightened(0.07)
	sb.border_width_bottom = 3   # `0 3px 0 #8E4424`
	sb.border_color = Color("#8E4424")
	sb.shadow_color = Color(1, 0.55, 0.24, 0.42 if lit else 0.22)   # the breathing halo
	sb.shadow_size = 18 if lit else 12
	return sb


func _set_sel(on: bool) -> void:
	_sel = on
	create_tween().tween_property(self, "modulate:a", 1.0 if (on or primary) else 0.74, 0.2)
	queue_redraw()


func _draw() -> void:
	var pad := 50.0 if primary else 30.0
	if primary:
		var s := 22.0
		draw_texture_rect(FLAME, Rect2(18, size.y * 0.5 - s * 0.55, s, s), false)
		if sub != "":
			draw_string(UiStyle.font(UiStyle.UI_800, 14), Vector2(pad, size.y - 11), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#FFE7C4"))
		return
	if _sel:
		draw_texture_rect(FLAME, Rect2(7, size.y * 0.5 - 8, 15, 15), false)
		draw_rect(Rect2(pad, size.y - 6, size.x - pad - 16, 2), WARM)

