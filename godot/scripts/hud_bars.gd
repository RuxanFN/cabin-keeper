class_name HudBars
extends VBoxContainer
## Fire / Cabin / You, bottom left: a pixel picture, the name, how it is in a word and a chunky bar (ui/pixel_hud.gd).
## The word turns pale blue and the bar frosts under 30, the picture shivers, and the heart beats when the keeper is
## cold. The cabin's word gets an arrow for which way its warmth is heading.

const ROWS := [
	["fire", "Fire", "flame", Color("#E8823C"), ["Out", "Embers", "Low", "Crackling", "Roaring"]],
	["cabin", "Cabin", "house", Color("#E0AD4E"), ["Freezing", "Chilly", "Cool", "Cozy", "Toasty"]],
	["body", "You", "heart", Color("#D4605A"), ["Frozen", "Shivering", "Cold", "Warm", "Toasty"]],
]
## In the car's chase view the same bars show the car instead (`HudBars.new(true)`, hud.gd): the tank (`g.carFuel`) and
## the speed, the speed's word in mph.
const CAR_ROWS := [
	["fuel", "Fuel", "fuel", Color("#E0AD4E"), ["Low", "¼", "½", "¾", "Full"]],
	["speed", "Speed", "gauge", Color("#E6D2AE"), []],
]
const SPEED_MAX := 80.0   ## mph at a full bar: car_cockpit.gd's DIAL_MPH
const FUEL_WARN := 20.0   ## % under which the fuel bar frosts and its can shivers, like a low meter
const FROST := PixelHud.FROST
const LOW_WORD := Color("#CFE3F7")

var _rows := {}
var _shown := {}
var _defs: Array
var _car := false
var _k := Vector2i.ZERO
var _cabin_last := -1.0
var rate := 0.0   ## smoothed cabin warmth change per second
var _t := 0.0


func _init(car := false) -> void:
	_car = car
	_defs = CAR_ROWS if car else ROWS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in _defs:
		_shown[r[0]] = 0.0


func _ready() -> void:
	_build()
	PixelHud.backing(self)


func _build() -> void:
	_k = PixelHud.sizes()
	var p := PixelUi.px()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_rows = {}
	add_theme_constant_override("separation", 2 * p)
	for r in _defs:
		var row := PixelHud.row(3)
		add_child(row)
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size = Vector2(17, 17) * p
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cell)
		var icon := PixelHud.cell(r[2], 17)
		cell.add_child(icon)
		var col := PixelHud.column(0)
		col.custom_minimum_size.x = 76 * PixelUi.text_px()
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(col)
		var top := PixelHud.row(4)
		col.add_child(top)
		var lbl := PixelHud.text(r[1])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(lbl)
		var word := PixelHud.text("", PixelUi.CREAM, true)
		top.add_child(word)
		var track := Control.new()
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.custom_minimum_size = Vector2(0, 6 * p)
		col.add_child(track)
		var d := {"icon": icon, "word": word, "track": track, "color": r[3], "v": 0.0}
		track.draw.connect(func(): PixelHud.bar(track, Rect2(Vector2.ZERO, track.size), d.v, d.color))
		_rows[r[0]] = d


func _process(dt: float) -> void:
	_t += dt
	if _k != PixelHud.sizes():
		_build()
	reset_size()
	var p := PixelUi.px()
	position = Vector2(6 * p, floorf((get_viewport_rect().size.y - size.y) / p) * p - 6 * p)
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
	var mph := absf(car.forward_speed()) * 2.23694
	_paint(_defs[0], fuel, HudTop.word(fuel, _defs[0][4]), fuel < FUEL_WARN, dt)
	_paint(_defs[1], clampf(mph / SPEED_MAX * 100.0, 0.0, 100.0), "%d mph" % roundi(mph), false, dt)


## One row: the eased bar, its word, frost and a shivering picture when low (the heart beats instead).
func _paint(r: Array, v: float, txt: String, low: bool, dt: float) -> void:
	var k: String = r[0]
	var row: Dictionary = _rows[k]
	var p := PixelUi.px()
	_shown[k] = lerpf(_shown[k], v, minf(1.0, dt * 6.0))
	row.word.text = txt
	row.word.color = LOW_WORD if low else PixelUi.CREAM
	row.color = FROST if low else r[3]
	row.v = _shown[k] / 100.0
	row.track.queue_redraw()
	var icon: TextureRect = row.icon
	if k == "body":   # two quick thumps a second
		var s := fmod(_t, 1.0)
		icon.texture = PixelUi.icon("heart_big" if low and (s < 0.12 or (s > 0.24 and s < 0.36)) else "heart")
	else:
		icon.position.x = (p if fmod(_t, 0.3) < 0.15 else -p) if low else 0
