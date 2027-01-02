class_name HudGuestCard
extends Control
## Look at a seated guest and what they want comes up at the right, straight on the scene like the rest of the HUD (Kevin, 2026-12-29: no
## card behind it): who they are, then each wish with what to do about it and how long they will wait (green, amber, red). Built like the
## purse above it: the pictures share a column at the screen's edge and the words end beside them; their name is centred over it all. Drawn by hand in art pixels.

const D := preload("res://data/guests_data.gd")
const ICON := {"cold": "it_blanket", "cocoa": "it_cup", "company": "up_bench", "cat": "it_cat", "sweet": "it_cookies", "music": "it_vinyl",
	"snowball": "it_snowball", "hush": "it_hush", "plain": "it_bowl"}
const W := 190         ## art pixels across
const PIC := 28        ## the pictures' column at the right
const COL := 154       ## where the words beside it end
const LINE := 12       ## a line of words to the next
const SOFT := Color("#EBDCC8")
const FAINT := Color("#CDBBA6")
const WARN := Color("#FFB09A")

var showing: Guest     ## hold this guest's card up whatever is looked at (tools/hud_shots.gd)
var _sig := ""
var _t := 0.0
var _name := ""
var _role := ""
var _rows: Array = []  ## [{art, title, how, left (0..1, -1 when it is over), done, y, lines, tall}]
var _wide := 0         ## how far the longest line reaches from COL: the bars are as long
var _foot: Array = []  ## [[words, colour]]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(dt: float) -> void:
	_t -= dt
	if visible:
		_place()
	if _t > 0.0 and _sig != "":
		return
	_t = 0.2
	var g := showing if showing else _looked_at()
	if g == null or GameState.ui_open:
		visible = false
		_sig = ""
		return
	var sig := _signature(g)
	if sig != _sig:
		_sig = sig
		_build(g)
		_place()
		queue_redraw()
	visible = true


## At the right edge a little above the middle, below the purse and Biscuit's list, clear of the hotbar.
func _place() -> void:
	var k := PixelUi.px()
	var vp := (PixelHud.area(self) / k).floor()
	var h := size.y / k
	var top := maxf(roundf((vp.y - h) * 0.42), ceilf(maxf(HelperList.bottom, HudPurse.foot) / PixelHud.pixel()) + 10.0)
	position = Vector2(vp.x - PixelHud.MARGIN - W, minf(top, vp.y - h - 4.0)) * k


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
	var s := "%s|%s|%s|%s|%s" % [g.get_instance_id(), g.state, g.arguing, g.seat, PixelHud.sizes()]
	for k in g.needs:
		var v: Dictionary = g.needs[k]
		s += "|%s:%d:%s:%s:%s" % [k, _left(v), v.done, v.failed, NbContent.need_info(g, k).how]
	return s


## How long they will still wait, in steps the bar can show.
func _left(v: Dictionary) -> int:
	return ceili(clampf(v.t / v.max, 0.0, 1.0) * COL)


func _build(g: Guest) -> void:
	_name = String(g.data.name)
	_role = String(g.data.get("role", "")) + (" · eating" if g.state == "fed" else "")
	_rows = []
	_wide = 84
	_foot = []
	var y := 33
	for k in g.needs:
		var v: Dictionary = g.needs[k]
		var info: Dictionary = NbContent.need_info(g, k)
		var art: String = "it_" + String(g.data.likes) if k == "food" else ICON.get(k, "it_hand")
		var over: bool = v.done or v.failed
		var how: String = "Done" if v.done else "Gave up waiting" if v.failed else String(info.how)
		var words := PixelUi.pixel_font().get_multiline_string_size(how, HORIZONTAL_ALIGNMENT_RIGHT, COL, 8)
		_wide = mini(COL, maxi(_wide, maxi(PixelHud.wide(info.title), ceili(words.x))))
		var tall := 14 + roundi(words.y / LINE) * LINE + (0 if over else 7)
		_rows.append({"art": art, "title": info.title, "how": how, "left": -1 if over else _left(v), "share": v.t / v.max, "done": v.done, "y": y, "tall": tall})
		y += maxi(tall, 28) + 9
	if g.arguing:
		_foot.append(["Bickering. Go and talk to them.", WARN])
	if g.avoid:
		_foot.append(["Can't eat %s" % g.avoid.word, WARN])
	if g.data.get("pref", "") != "" and D.PREF.has(g.data.pref):
		var word: String = D.PREF[g.data.pref].word
		_foot.append(["Happy to sit " + word, PixelUi.DONE] if g.mgr.pref_met(g) else ["Would rather sit " + word, FAINT])
	if not _foot.is_empty():
		y += _foot.size() * LINE
	size = Vector2(W, y) * PixelUi.px()


## Words that end at `x`, wrapped if wider than `x`.
func _words(x: int, y: int, s: String, col: Color) -> void:
	var k := PixelUi.px()
	for d in [1, 0]:   # one pixel further: the last letter's own gap
		draw_multiline_string(PixelUi.pixel_font(), Vector2(1, y + 7 + d) * k, s, HORIZONTAL_ALIGNMENT_RIGHT, x * k, 8 * k, -1, PixelUi.PAGE_EDGE if d else col)


func _rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	var k := PixelUi.px()
	draw_rect(Rect2(x * k, y * k, w * k, h * k), c)


func _draw() -> void:
	var k := PixelUi.px()
	var mid := (COL - _wide + W) / 2
	if PixelUi.spells(_name):
		draw_texture(PixelUi.letters(_name, true), Vector2(mid - PixelUi.width(_name) / 2, 0) * k)
	else:
		_words(mid + PixelHud.wide(_name) / 2, 0, _name, PixelUi.GOLD_HI)
	_words(mid + PixelHud.wide(_role) / 2, 13, _role, SOFT)
	for r in _rows:
		var off: bool = r.left < 0
		PixelHud.put(self, r.art, Vector2(W - PIC / 2, r.y + maxi(r.tall, 28) / 2 - 1), off)
		_words(COL, r.y, r.title, FAINT if off else PixelUi.CREAM_HI)
		_words(COL, r.y + 14, r.how, PixelUi.DONE if r.done else FAINT if off else SOFT)
		if off:
			continue
		var x := COL - _wide
		var full := ceili(clampf(r.share, 0.0, 1.0) * _wide)
		var y: int = r.y + r.tall - 3
		var c := Color("#9CC56C") if r.share > 0.5 else Color("#F0A848") if r.share > 0.25 else Color("#EE6E5A")
		_rect(x + 1, y, _wide - 2, 1, PixelHud.TROUGH)   # a slim bar with round ends
		_rect(x, y + 1, _wide, 2, PixelHud.TROUGH)
		_rect(x + 1, y + 3, _wide - 2, 1, PixelHud.TROUGH)
		if full > 2:
			_rect(x + 1, y, full - 2, 1, c.lightened(0.35))
			_rect(x, y + 1, full, 2, c)
			_rect(x + 1, y + 3, full - 2, 1, c.darkened(0.2))
	var y := int(size.y / k) - _foot.size() * LINE
	for f in _foot:
		_words(mid + PixelHud.wide(f[0]) / 2, y, f[0], f[1])
		y += LINE
