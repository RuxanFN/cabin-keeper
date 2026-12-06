class_name GuestBubble
extends Node3D
## The bubble over a guest's head (1.0 drawOverhead, drawNeedBubble): one pixel icon per open wish, each ringed by how much
## patience is left (green, amber, red), plus a crossed-out ingredient for something they cannot eat; while they speak it
## is a speech bubble with the words typing in. A SubViewport draws it, a billboard Sprite3D shows it (1.0 chatSprite:
## 512 x 192 canvas, 1.3 m wide, over everything).

const D := preload("res://data/guests_data.gd")
const SAY_CPS := 38.0
const INK := Color("33241F")
const PAPER := Color("FFF6E8")
const RING_BG := Color("E8DCC7")

var guest: Guest
var speech_text := ""
var speech_shown := 0.0
var speech_until := 0.0
var _vp: SubViewport
var _pen: Control
var _sp: Sprite3D
var _sig := ""
var _font: Font
static var _icons := {}   ## loaded before any draw: a texture first loaded inside _draw shows white


func _init(g: Guest = null) -> void:
	guest = g


func _ready() -> void:
	_font = load(UiStyle.UI_700) as Font   # 1.0 guestSays: 700 26px Nunito, not the pixel font
	if _icons.is_empty():
		for n in D.NEED_PX.values() + D.DISH_PX.values() + ["bowl", "onion", "mushroom", "milk", "potato"]:
			_icons[n] = load("res://assets/px/%s.png" % n)
	_vp = SubViewport.new()
	_vp.size = Vector2i(512, 192)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_pen = Control.new()
	_pen.size = Vector2(512, 192)
	_pen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pen.draw.connect(_paint)
	_vp.add_child(_pen)
	_sp = Sprite3D.new()
	_sp.texture = _vp.get_texture()
	_sp.pixel_size = 1.3 / 512.0
	_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sp.shaded = false
	_sp.no_depth_test = true
	_sp.render_priority = 6
	_sp.modulate = Color("E8E0D4")
	_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sp.visible = false
	add_child(_sp)


func speak(text: String) -> void:
	speech_text = text
	speech_shown = 0.0
	speech_until = guest.mgr.now + maxf(3.4, text.length() / SAY_CPS + 2.2)


func hide_all() -> void:
	speech_text = ""
	speech_until = 0.0
	if _sp:
		_sp.visible = false


func _keys() -> Array:
	var out := []
	if guest.state != "sitting" and guest.state != "fed":
		return out
	for k in guest.pending():
		if k != "food" or guest.state != "fed":
			out.append(k)
	return out


func _process(dt: float) -> void:
	if guest == null or not is_instance_valid(guest) or _sp == null:
		return
	var now: float = guest.mgr.now
	var speaking: bool = speech_text != "" and speech_until > now
	var keys := _keys()
	var show := speaking or (not keys.is_empty() and not guest.lying)
	_sp.visible = show and guest.visible
	if guest.state == "none" or guest.state == "knocking":
		_sp.visible = speaking
	if not _sp.visible:
		return
	global_position = guest.head.global_position + Vector3(0, 0.6 * guest.scale.y + (0.0 if speaking else sin(now * 2.2 + guest.seat) * 0.025), 0)
	var sig := ""
	if speaking:
		speech_shown = minf(speech_text.length(), speech_shown + dt * SAY_CPS)
		guest.speech.shown = speech_shown
		sig = "s%d%s%s" % [int(speech_shown), speech_text, "a" if guest.arguing else ""]
	else:
		if speech_text != "":
			speech_text = ""
			guest.speech = null
		for k in keys:
			sig += "%s%d," % [k, ceili(guest.needs[k].t / guest.needs[k].max * 24.0)]
		sig += "|" + (guest.avoid.key if guest.avoid else "")
	if sig != _sig:
		_sig = sig
		_pen.queue_redraw()


func _paint() -> void:
	var speaking := speech_text != "" and speech_until > guest.mgr.now
	if speaking:
		_paint_speech()
	else:
		_paint_needs()


func _bubble(rect: Rect2, tail_x: float, fill: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = INK
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(26)
	sb.anti_aliasing = true
	var y := rect.end.y
	var tail := PackedVector2Array([Vector2(tail_x - 10, y - 4), Vector2(tail_x, y + 22), Vector2(tail_x + 12, y - 4)])
	_pen.draw_colored_polygon(tail, INK)
	_pen.draw_style_box(sb, rect)
	_pen.draw_colored_polygon(PackedVector2Array([Vector2(tail_x - 7, y - 3), Vector2(tail_x, y + 14), Vector2(tail_x + 9, y - 3)]), fill)
	_pen.draw_rect(Rect2(tail_x - 6, y - 7, 15, 8), fill)


func _paint_needs() -> void:
	var keys := _keys()
	if keys.is_empty():
		return
	var avoid_on: bool = guest.avoid != null and guest.state == "sitting"
	var n := keys.size() + (1 if avoid_on else 0)
	var w := 26.0 + n * 66.0
	var x0 := (512.0 - w) / 2.0
	var top := 192.0 - 112.0 - 2.0
	_bubble(Rect2(x0, top + 6, w, 78), 256.0, PAPER)
	for i in keys.size():
		var k: String = keys[i]
		var cx := x0 + 46.0 + i * 66.0
		var cy := top + 45.0
		var f := clampf(guest.needs[k].t / guest.needs[k].max, 0.0, 1.0)
		_pen.draw_arc(Vector2(cx, cy), 27.0, 0, TAU, 40, RING_BG, 6.0, true)
		var col := Color("6E9B5B") if f > 0.5 else (Color("E0A13C") if f > 0.25 else Color("C9473A"))
		if f > 0.0:
			_pen.draw_arc(Vector2(cx, cy), 27.0, -PI / 2.0, -PI / 2.0 + f * TAU, 40, col, 6.0, true)
		var icon: String = D.DISH_PX.get(guest.data.likes, "bowl") if k == "food" else D.NEED_PX[k]
		_icon(icon, Vector2(cx, cy))
	if avoid_on:
		var cx := x0 + 46.0 + keys.size() * 66.0
		var cy := top + 45.0
		var ing: String = {"onion": "onion", "mushroom": "mushroom", "dairy": "milk", "potato": "potato"}.get(guest.avoid.key, "onion")
		_icon(ing, Vector2(cx, cy))
		_pen.draw_arc(Vector2(cx, cy), 25.0, 0, TAU, 40, Color("C9473A"), 6.0, true)
		_pen.draw_line(Vector2(cx - 18, cy + 18), Vector2(cx + 18, cy - 18), Color("C9473A"), 6.0, true)


func _icon(icon: String, at: Vector2) -> void:
	var tex: Texture2D = _icons.get(icon)
	if tex:
		_pen.draw_texture_rect(tex, Rect2(at - Vector2(24, 24), Vector2(48, 48)), false)


func _paint_speech() -> void:
	var size := 26
	var lines := _wrap(speech_text, 440.0, size)
	var w := 36.0
	for l in lines:
		w = maxf(w, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 36.0)
	w = minf(500.0, w)
	var h := 18.0 + lines.size() * 30.0
	var bot := 192.0 - 16.0
	_bubble(Rect2((512.0 - w) / 2.0, bot - h, w, h), 256.0, Color("FBE3DC") if guest.arguing else PAPER)
	var left := int(speech_shown)
	for i in lines.size():
		if left <= 0:
			break
		var part: String = lines[i].substr(0, left)
		left -= lines[i].length() + 1
		var lw := _font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_pen.draw_string(_font, Vector2(256.0 - lw / 2.0, bot - h + 7.0 + i * 30.0 + _font.get_ascent(size)), part, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)


func _wrap(text: String, width: float, size: int) -> Array:
	var lines := [""]
	for word in text.split(" "):
		var t: String = (lines[lines.size() - 1] + " " + word).strip_edges()
		if _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and lines[lines.size() - 1] != "":
			lines.append(word)
		else:
			lines[lines.size() - 1] = t
	return lines
