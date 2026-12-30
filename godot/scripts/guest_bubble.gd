class_name GuestBubble
extends Node3D
## The bubble over a guest's head (1.0 drawOverhead, drawNeedBubble): one pixel icon per open wish, each ringed by how much
## patience is left (green, amber, red), plus a crossed-out ingredient for something they cannot eat; while they speak it
## is a speech bubble with the words typing in. A SubViewport draws it, a billboard Sprite3D shows it (1.0 chatSprite:
## 512 x 192 canvas, 1.3 m wide, over everything). Pixel art like the rest of the UI (tools/bake_ui_art.py `bubble`): every
## art pixel is `K` canvas pixels, and everything is placed on that grid; patience is a chunky bar under each wish.

const D := preload("res://data/guests_data.gd")
const SAY_CPS := 38.0
const INK := Color("33241F")
const K := 3   ## canvas pixels an art pixel: the 16-pixel wish pictures are 48 wide, as in 1.0
const UP := 192   ## canvas pixels more above, for a long speech: it grows up from the tail
const GREEN := Color("6E9B5B")
const AMBER := Color("E0A13C")
const RED := Color("C9473A")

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
	_font = PixelUi.silkscreen()
	if _icons.is_empty():
		for n in D.NEED_PX.values() + D.DISH_PX.values() + ["bowl", "onion", "mushroom", "milk", "potato"]:
			_icons[n] = load("res://assets/px/%s.png" % n)
	_vp = SubViewport.new()
	_vp.size = Vector2i(512, 192 + UP)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_pen = Control.new()
	_pen.size = Vector2(512, 192)
	_pen.position.y = UP
	_pen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pen.draw.connect(_paint)
	_vp.add_child(_pen)
	_sp = Sprite3D.new()
	_sp.texture = _vp.get_texture()
	_sp.pixel_size = 1.3 / 512.0
	_sp.offset.y = UP / 2.0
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
	speech_until = guest.mgr.now + maxf(3.4, TalkType.secs(text, SAY_CPS) + 2.2)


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
		speech_shown = TalkType.step(speech_text, speech_shown, dt, SAY_CPS, global_position, TalkType.voice(String(guest.data.get("name", "")), guest.data))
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
	var speaking: bool = speech_text != "" and speech_until > guest.mgr.now
	if speaking:
		_paint_speech()
	else:
		_paint_needs()


## `r` in art pixels: a pixel bubble with its tail under it at `tail_x`, pink for a cross word.
func _bubble(r: Rect2i, tail_x: int, cross := false) -> void:
	var tag := "_cross" if cross else ""
	PixelUi.box_at("bubble" + tag, 3, 3, 3, 3, K).draw(_pen.get_canvas_item(), Rect2(r.position * K, r.size * K))
	var t := PixelUi.box_at("bubble_tail" + tag, 0, 0, 0, 0, K)
	t.draw(_pen.get_canvas_item(), Rect2(Vector2(tail_x - 3, r.end.y - 1) * K, Vector2(7, 5) * K))


## An art-pixel rectangle on the canvas.
func _px(x: int, y: int, w: int, h: int, c: Color) -> void:
	_pen.draw_rect(Rect2(x * K, y * K, w * K, h * K), c)


func _paint_needs() -> void:
	var keys := _keys()
	if keys.is_empty():
		return
	var avoid_on: bool = guest.avoid != null and guest.state == "sitting"
	var n := keys.size() + (1 if avoid_on else 0)
	var cw := 22   # art pixels a wish
	var w := 6 + n * cw
	var x0 := (170 - w) / 2
	var top := 64 - 37
	_bubble(Rect2i(x0, top, w, 30), 85)
	for i in keys.size():
		var k: String = keys[i]
		var cx := x0 + 3 + i * cw + 3
		var f := clampf(guest.needs[k].t / guest.needs[k].max, 0.0, 1.0)
		var icon: String = D.DISH_PX.get(guest.data.likes, "bowl") if k == "food" else D.NEED_PX[k]
		_icon(icon, Vector2i(cx, top + 4))
		_px(cx, top + 22, 16, 4, PixelUi.OUTLINE)   # patience: a dark trough, filled green, then amber, then red
		_px(cx + 1, top + 23, 14, 2, Color("E8DCC7"))
		var fill := ceili(f * 14.0)
		if fill > 0:
			var col := GREEN if f > 0.5 else (AMBER if f > 0.25 else RED)
			_px(cx + 1, top + 23, fill, 2, col)
			_px(cx + 1, top + 23, fill, 1, col.lightened(0.3))
	if avoid_on:
		var cx := x0 + 3 + keys.size() * cw + 3
		var ing: String = {"onion": "onion", "mushroom": "mushroom", "dairy": "milk", "potato": "potato"}.get(guest.avoid.key, "onion")
		_icon(ing, Vector2i(cx, top + 4))
		for j in 16:   # struck out: a red stroke two pixels thick, corner to corner
			_px(cx + j, top + 4 + 15 - j, 2, 2, RED)


## A 16-pixel picture with its top left at `at`, in art pixels.
func _icon(icon: String, at: Vector2i) -> void:
	var tex: Texture2D = _icons.get(icon)
	if tex:
		_pen.draw_texture_rect(tex, Rect2(at * K, Vector2(16, 16) * K), false)


func _paint_speech() -> void:
	var size := 8 * K
	var lines := _wrap(speech_text, 440.0, size)
	var w := 12
	for l in lines:
		w = maxi(w, ceili(_font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / K) + 12)
	w = mini(166, w)
	var line_h := 10   # art pixels a line
	var h := 6 + lines.size() * line_h
	var bot := 64 - 6
	var x0 := (170 - w) / 2
	_bubble(Rect2i(x0, bot - h, w, h), 85, guest.arguing)
	var left := int(speech_shown)
	for i in lines.size():
		if left <= 0:
			break
		var part: String = lines[i].substr(0, left)
		left -= lines[i].length() + 1
		var lw := _font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_pen.draw_string(_font, Vector2(roundf(256.0 - lw / 2.0), (bot - h + 3 + i * line_h) * K + roundi(_font.get_ascent(size))), part, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)


func _wrap(text: String, width: float, size: int) -> Array:
	var lines := [""]
	for word in text.split(" "):
		var t: String = (lines[lines.size() - 1] + " " + word).strip_edges()
		if _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and lines[lines.size() - 1] != "":
			lines.append(word)
		else:
			lines[lines.size() - 1] = t
	return lines
