class_name HudGuestCard
extends VBoxContainer
## Look at a seated guest and their card floats at the right edge, centred: name, role, then each need with its picture,
## what it is, how to help and a patience bar (green, amber, red), ticked off when done.

const D := preload("res://data/guests_data.gd")
const ICON := {"food": "bowl", "cold": "quilt", "cocoa": "cocoa", "company": "chat", "cat": "paw", "sweet": "cookie", "music": "record"}
const WIDTH := 170.0   ## art pixels, more with larger text

var _sig := ""
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	PixelHud.backing(self)


## Art pixels across.
func _wide() -> int:
	return roundi(WIDTH * PixelUi.text_px() / PixelUi.px())


func _process(dt: float) -> void:
	_t -= dt
	if visible:
		reset_size()
		var vp := PixelHud.area(self)
		var p := PixelUi.px()
		position = Vector2(floorf((vp.x - size.x) / p) * p - 6 * p, minf(maxf(roundf((vp.y - size.y) * 0.4 / p) * p, HelperList.bottom + 4 * p), vp.y - size.y))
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
		s += "|%s:%d:%s:%s:%s" % [k, int(clampf(v.t / v.max, 0.0, 1.0) * 50.0), v.done, v.failed, NbContent.need_info(g, k).how]
	return s


func _build(g: Guest) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var p := PixelUi.px()
	custom_minimum_size.x = _wide() * p
	add_theme_constant_override("separation", 5 * p)
	add_child(PixelHud.text(String(g.data.name).to_upper(), PixelUi.GOLD_HI))
	add_child(_line(String(g.data.get("role", "")) + (" · eating" if g.state == "fed" else ""), PixelUi.CREAM))
	for k in g.needs:
		add_child(_need_row(g, k))
	if g.avoid:
		add_child(_line("Can't eat %s. Leave it out of the basket" % g.avoid.word, Color("#FFB8A0")))
	if g.arguing:
		add_child(_line("Bickering. Talk to them to calm things down.", Color("#FFB8A0")))
	if g.data.get("pref", "") != "" and D.PREF.has(g.data.pref):
		var word: String = D.PREF[g.data.pref].word
		var met: bool = g.mgr.pref_met(g)
		add_child(_line(("Happy with their seat (%s)" % word) if met else ("Wanted to sit %s" % word), Color("#BFE3A8")))


## A sentence, wrapped to the card (less `inset` art pixels beside a picture).
func _line(t: String, col: Color, inset := 0) -> PixelHud.Words:
	var w := PixelHud.text("", col)
	w.wrap = _wide() - inset - 2
	w.text = t
	return w


func _need_row(g: Guest, k: String) -> Control:
	var v: Dictionary = g.needs[k]
	var info: Dictionary = NbContent.need_info(g, k)
	var ok: bool = v.done or v.failed
	var row := PixelHud.row(3)
	var icon: String = ICON.get(k, "note")
	row.add_child(PixelHud.cell(icon if ResourceLoader.exists("res://assets/px/%s.png" % icon) else "note", 17))
	var col := PixelHud.column(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_line(String(info.title), PixelUi.CREAM_HI, 20))
	col.add_child(_line("Done!" if v.done else ("Gave up waiting" if v.failed else String(info.how)), Color("#E9DAC6"), 20))
	if not ok:
		var f := clampf(v.t / v.max, 0.0, 1.0)
		var c := Color("#8FBF5E") if f > 0.5 else (Color("#F0A040") if f > 0.25 else Color("#E8604E"))
		var bar := Control.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0, 6 * PixelUi.px())
		bar.draw.connect(func(): PixelHud.bar(bar, Rect2(Vector2.ZERO, Vector2(bar.size.x, 5 * PixelUi.px())), f, c))
		col.add_child(bar)
	row.add_child(col)
	if ok:
		row.modulate.a = 0.65
	return row
