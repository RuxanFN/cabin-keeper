class_name HudBars
extends VBoxContainer
## 1.0's Fire / Cabin / You bars, bottom left (`.hud .meters`, `updateHud` setM). CSS: `.meters` left/bottom 16, width 210; rows gap 10;
## `.meter` tile 26 + gap 8; `.lbl` Silkscreen 11 (ls .04em); `.word` Nunito 800 11.5 #F3E3CC (#CFE3F7 when low, under 30); `.barx` 9px high,
## 2px border rgba(255,246,232,.85), fill rgba(46,30,26,.35), pill; fill ember / amber / rose, frost when low, width eases over .4s;
## the icon shivers when low. The cabin's word gets an arrow for which way its warmth is heading (`N.cabinRate`).

const ROWS := [
	["fire", "Fire", "flame", Color("#D9824B"), ["Out", "Embers", "Low", "Crackling", "Roaring"]],
	["cabin", "Cabin", "house", Color("#D7A75A"), ["Freezing", "Chilly", "Cool", "Cozy", "Toasty"]],
	["body", "You", "heart", Color("#C98582"), ["Frozen", "Shivering", "Cold", "Warm", "Toasty"]],
]
## In the car's chase view the same bars show the car instead (`HudBars.new(true)`, hud.gd): the tank (`g.carFuel`) and
## the speed, the speed's word in km/h.
const CAR_ROWS := [
	["fuel", "Fuel", "fuel", Color("#D7A75A"), ["Low", "¼", "½", "¾", "Full"]],
	["speed", "Speed", "gauge", Color("#E6D2AE"), []],
]
const SPEED_MAX := 80.0   ## km/h at a full bar: car_cockpit.gd's DIAL_KMH
const FUEL_WARN := 20.0   ## % under which the fuel bar frosts and its can shivers, like a low meter
const FROST := Color("#8FB0CB")
const LOW_WORD := Color("#CFE3F7")

var _rows := {}
var _shown := {}
var _car := false
var _defs: Array
var _cabin_last := -1.0
var rate := 0.0   ## smoothed cabin warmth change per second
var _t := 0.0


func _init(car := false) -> void:
	_car = car
	_defs = CAR_ROWS if car else ROWS
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 16
	offset_right = 16 + 210
	offset_top = -16
	offset_bottom = -16
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for r in _defs:
		_shown[r[0]] = 0.0
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		var tile := Control.new()
		tile.custom_minimum_size = Vector2(26, 26)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tile)
		var icon := TextureRect.new()   # `.tile img.px` 32px, centred on the 26px tile
		icon.texture = load("res://assets/px/%s.png" % r[2])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.size = Vector2(32, 32)
		icon.position = Vector2(-3, -3)
		icon.pivot_offset = Vector2(16, 16)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(icon)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(top)
		var lbl := UiStyle.label(UiStyle.PIXEL, 11, Color("#FFF6E8"), 0.04, HORIZONTAL_ALIGNMENT_LEFT)
		lbl.text = r[1]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(lbl)
		var word := UiStyle.label(UiStyle.UI_800, 11, UiStyle.CREAM_2, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
		top.add_child(word)
		var track := Panel.new()
		track.custom_minimum_size = Vector2(0, 9)
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.18, 0.118, 0.102, 0.35)
		sb.set_border_width_all(2)
		sb.border_color = Color(1, 0.965, 0.91, 0.85)
		sb.set_corner_radius_all(99)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(0, 1)
		track.add_theme_stylebox_override("panel", sb)
		col.add_child(track)
		var fill := Panel.new()
		fill.position = Vector2(2, 2)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fb := StyleBoxFlat.new()
		fb.bg_color = r[3]
		fb.set_corner_radius_all(99)
		fill.add_theme_stylebox_override("panel", fb)
		var hl := ColorRect.new()   # `inset 0 2px 0 rgba(255,255,255,.35)`: a light 2px edge along the top of the pill
		hl.color = Color(1, 1, 1, 0.35)
		hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.add_child(hl)
		track.add_child(fill)
		_rows[r[0]] = {"icon": icon, "word": word, "track": track, "fill": fill, "fb": fb, "hl": hl}


func _process(dt: float) -> void:
	_t += dt
	if _car:
		_process_car(dt)
		return
	var n: Dictionary = GameState.n
	visible = not n.is_empty()
	if not visible:
		return
	var cabin := float(n.get("cabin", 0.0))
	if _cabin_last >= 0.0:
		rate = lerpf(rate, (cabin - _cabin_last) / maxf(dt, 1e-3), minf(1.0, dt * 2.0))
	_cabin_last = cabin
	for r in ROWS:
		var k: String = r[0]
		var v := clampf(float(n.get(k, 0.0)), 0.0, 100.0)
		var txt := HudTop.word(v, r[4])
		if k == "cabin":
			txt += " ↓↓" if rate < -0.25 else (" ↓" if rate < -0.06 else (" ↑" if rate > 0.06 else ""))
		_paint(r, v, txt, v < 30.0, dt)


func _process_car(dt: float) -> void:
	var car: Node = null
	for c in get_tree().get_nodes_in_group("player_car"):
		if c.driving:
			car = c
	if car == null:
		return
	var fuel := float(GameState.g.get("carFuel", 1.0)) * 100.0
	var kmh := absf(car.forward_speed()) * 3.6
	_paint(_defs[0], fuel, HudTop.word(fuel, _defs[0][4]), fuel < FUEL_WARN, dt)
	_paint(_defs[1], clampf(kmh / SPEED_MAX * 100.0, 0.0, 100.0), "%d km/h" % roundi(kmh), false, dt)


## One row: the eased bar, its word, frost and a shivering icon when low.
func _paint(r: Array, v: float, txt: String, low: bool, dt: float) -> void:
	var k: String = r[0]
	var row: Dictionary = _rows[k]
	_shown[k] = lerpf(_shown[k], v, minf(1.0, dt * 6.0))   # `transition: width .4s`
	row.word.text = txt
	row.word.add_theme_color_override("font_color", LOW_WORD if low else UiStyle.CREAM_2)
	row.fb.bg_color = FROST if low else r[3]
	var track: Panel = row.track
	var fill: Panel = row.fill
	fill.size = Vector2(maxf(0.0, (track.size.x - 4.0) * _shown[k] / 100.0), maxf(0.0, track.size.y - 4.0))
	fill.visible = fill.size.x > 1.0
	var hl: ColorRect = row.hl
	hl.position = Vector2(minf(4.0, fill.size.x * 0.5), 0)
	hl.size = Vector2(maxf(0.0, fill.size.x - 2.0 * hl.position.x), 2)
	var icon: TextureRect = row.icon
	icon.rotation = deg_to_rad(sin(_t * TAU / 0.5) * 4.0) if low else 0.0   # `shiver`
	icon.position.x = -3.0 + (sin(_t * TAU / 0.5) if low else 0.0)
