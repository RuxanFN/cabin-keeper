class_name HudGuestCard
extends VBoxContainer
## 1.0 `#gcard` (updateGuestCard): look at a seated guest and their card floats at the right edge, centred: name, role,
## then each need with its picture, what it is, how to help and a patience bar (green, amber, red), crossed off when done.
## CSS: `.gcard` right 18, top 50%, width 290, cream #FFF6E8; `h3` Silkscreen 15 uppercase ls .06em; `.role` Nunito 700 12
## #F3E3CC, margin 3 0 6; `.w` grid 26px + 1fr, gap 8, padding 5 0; `b` 800 13.5; `span` 700 12.5 #F3E3CC; `.bar` 8px tall,
## 2px cream border, rgba(46,30,26,.35) inside; `.w.ok` opacity .6; `.note` 800 12.5 #FFB8A0; `.seat` 700 12 #BFE3A8.

const D := preload("res://data/guests_data.gd")
const ICON := {"food": "bowl", "cold": "quilt", "cocoa": "cocoa", "company": "chat", "cat": "paw", "sweet": "cookie", "music": "record"}
const WIDTH := 290.0

var _sig := ""
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	custom_minimum_size.x = WIDTH
	visible = false


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 and _sig != "":
		return
	_t = 0.2
	var g := _looked_at()
	if g == null or GameState.ui_open:
		visible = false
		_sig = ""
		return
	var sig := _signature(g)
	if sig != _sig:
		_sig = sig
		_build(g)
	visible = true
	position = Vector2(get_viewport_rect().size.x - 18.0 - WIDTH, (get_viewport_rect().size.y - size.y) / 2.0)


## The guest the crosshair is on, seated or eating (1.0: hoverId 'guest..' and state sitting/fed).
func _looked_at() -> Guest:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return null
	var tgt = p.get("_target")
	if tgt == null or not is_instance_valid(tgt) or not (tgt.get_parent() is Guest):
		return null
	var g := tgt.get_parent() as Guest
	return g if g.state == "sitting" or g.state == "fed" else null


func _signature(g: Guest) -> String:
	var s := "%s|%s|%s|%s" % [g.get_instance_id(), g.state, g.arguing, g.seat]
	for k in g.needs:
		var v: Dictionary = g.needs[k]
		s += "|%s:%d:%s:%s:%s" % [k, int(clampf(v.t / v.max, 0.0, 1.0) * 50.0), v.done, v.failed, NbContent.need_info(g, k).how]
	return s


func _build(g: Guest) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var h := UiStyle.label(UiStyle.PIXEL, 15, UiStyle.CREAM, 0.06, HORIZONTAL_ALIGNMENT_LEFT)
	h.text = String(g.data.name).to_upper()
	add_child(h)
	var role := UiStyle.label(UiStyle.UI_700, 12, UiStyle.CREAM_2, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	role.text = String(g.data.get("role", "")) + (" · eating" if g.state == "fed" else "")
	add_child(_pad(role, 3, 6))
	for k in g.needs:
		add_child(_need_row(g, k))
	if g.avoid:
		add_child(_note("Can't eat %s. Leave it out of the basket" % g.avoid.word, Color("FFB8A0"), UiStyle.UI_800, 4))
	if g.arguing:
		add_child(_note("Bickering. Talk to them to calm things down.", Color("FFB8A0"), UiStyle.UI_800, 4))
	if g.data.get("pref", "") != "" and D.PREF.has(g.data.pref):
		var word: String = D.PREF[g.data.pref].word
		var met: bool = g.mgr.pref_met(g)
		add_child(_note(("Happy with their seat (%s)" % word) if met else ("Wanted to sit %s" % word), Color("BFE3A8"), UiStyle.UI_700, 3))


func _need_row(g: Guest, k: String) -> Control:
	var v: Dictionary = g.needs[k]
	var info: Dictionary = NbContent.need_info(g, k)
	var ok: bool = v.done or v.failed
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(26, 20)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := "res://assets/px/%s.png" % ICON.get(k, "note")
	ic.texture = load(p if ResourceLoader.exists(p) else "res://assets/px/note.png")
	row.add_child(ic)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UiStyle.label(UiStyle.UI_800, 14, UiStyle.CREAM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	title.text = ("✓ " if v.done else "") + String(info.title)   # 1.0 strikes a met wish through; a tick reads the same here
	col.add_child(title)
	var how := UiStyle.label(UiStyle.UI_700, 13, UiStyle.CREAM_2, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	how.text = "Done!" if v.done else ("Gave up waiting" if v.failed else String(info.how))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size.x = WIDTH - 34.0
	col.add_child(how)
	if not ok:
		col.add_child(_Bar.new(clampf(v.t / v.max, 0.0, 1.0)))
	row.add_child(col)
	var m := _pad(row, 5, 5)
	if ok:
		m.modulate.a = 0.6
	return m


func _note(text: String, c: Color, font: String, top: int) -> Control:
	var l := UiStyle.label(font, 13, c, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDTH
	return _pad(l, top, 0)


func _pad(c: Control, top: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(c)
	return m


## `.bar`: 8px pill, 2px cream border, the fill green over half, amber over a quarter, red below.
class _Bar extends Control:
	var f := 1.0
	func _init(v: float) -> void:
		f = v
		custom_minimum_size = Vector2(0, 11)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(0, 3, size.x, 8)
		draw_rect(Rect2(r.position + Vector2(0, 1), r.size), Color(0, 0, 0, 0.3))
		draw_rect(r, Color(46.0 / 255.0, 30.0 / 255.0, 26.0 / 255.0, 0.35))
		var c := Color("7FB86A") if f > 0.5 else (Color("E0A13C") if f > 0.25 else Color("E0574A"))
		draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(maxf(0.0, (r.size.x - 4) * f), r.size.y - 4)), c)
		draw_rect(r, Color(1.0, 0.965, 0.91, 0.85), false, 2.0)
