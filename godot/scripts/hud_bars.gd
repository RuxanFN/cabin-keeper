class_name HudBars
extends VBoxContainer
## Fire / Cabin, bottom left: a pixel picture (it names the row) and a round-ended bar (ui/pixel_hud.gd `log_bar`), each state with its own
## little effect (bar_fx.gd). Under 30 the bar frosts and a word beside it says how it is, coloured by its state; the rest of the time it is quiet. Arrows by the cabin's word: which way its warmth heads. The keeper's own warmth (`n.body`) has no bar (Kevin, 2026-12-21):
## the notes in fire.gd and the view turning blue (film.gd) tell it.

const ROWS := [
	["fire", "flame", Color("#E8823C"), ["Out", "Embers", "Low", "Crackling", "Roaring"],
		[Color("#B9C3D4"), Color("#F0806A"), Color("#F5A050"), Color("#FFC983"), Color("#FFE7A8")]],
	["cabin", "house", Color("#E0AD4E"), ["Freezing", "Chilly", "Cool", "Cozy", "Toasty"],
		[Color("#BFE0F7"), Color("#D6E8F6"), Color("#EFE0C4"), Color("#FFD9A0"), Color("#FFC983")]],
]
const FROST := PixelHud.FROST
const BAR := 92   ## art pixels

var _rows := {}
var _shown := {}
var _k := Vector2i.ZERO
var _cabin_last := -1.0
var rate := 0.0   ## smoothed cabin warmth change per second
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in ROWS:
		_shown[r[0]] = 0.0


func _ready() -> void:
	_build()


func _build() -> void:
	_k = PixelHud.sizes()
	var p := PixelUi.px()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_rows = {}
	add_theme_constant_override("separation", 2 * p)
	for r in ROWS:
		var row := PixelHud.row(3)
		add_child(row)
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size = Vector2(17, 17) * p
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cell)
		var icon := PixelHud.cell(r[1], 17)
		cell.add_child(icon)
		var track := Control.new()
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.custom_minimum_size = Vector2(BAR, 13) * p
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(track)
		var trend := Control.new()
		trend.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trend.custom_minimum_size = Vector2(15, 7) * p
		trend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(trend)
		var word := PixelHud.text("")
		row.add_child(word)
		var d := {"icon": icon, "word": word, "track": track, "color": r[2], "v": 0.0, "state": 0}
		trend.draw.connect(func(): _draw_trend(trend, r[0]))
		d["trend"] = trend
		track.draw.connect(func():
			PixelHud.log_bar(track, track.size.x, d.v, d.color)
			BarFx.draw(track, r[0], d.state, d.v, int(track.size.x / p), ((cell.global_position - track.global_position) / p).round(), _t))
		_rows[r[0]] = d


func _process(dt: float) -> void:
	_t += dt
	if _k != PixelHud.sizes():
		_build()
	reset_size()
	var p := PixelUi.px()
	position = Vector2((PixelHud.MARGIN - 1) * p, floorf((PixelHud.area(self).y - size.y) / p) * p - (PixelHud.MARGIN - 2) * p)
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
		_paint(r, v, v < 30.0, dt)


## Which way the cabin's warmth is heading: a pixel arrow, two when it falls fast.
func _draw_trend(ci: Control, meter: String) -> void:
	ci.visible = meter == "cabin" and absf(rate) > 0.06
	if not ci.visible:
		return
	var p := PixelUi.px()
	var up := rate > 0.0
	for i in (2 if rate < -0.25 else 1):
		var x := 8 - i * 7
		for row in 3:   # a dark arrow, then the lit one a pixel inside it
			var y := (row if up else 5 - row) + 1
			ci.draw_rect(Rect2((x + 2 - row) * p, (y - 1) * p, (3 + row * 2) * p, 3 * p), PixelHud.DARK)
		for row in 3:
			var y := (row if up else 5 - row) + 1
			ci.draw_rect(Rect2((x + 3 - row) * p, y * p, (1 + row * 2) * p, p), PixelUi.GOLD if up else BarFx.ICE_LO)


## One row: the eased bar, its word, frost when low.
func _paint(r: Array, v: float, low: bool, dt: float) -> void:
	var k: String = r[0]
	var row: Dictionary = _rows[k]
	_shown[k] = lerpf(_shown[k], v, minf(1.0, dt * 6.0))
	row.word.text = HudTop.word(v, r[3])
	row.word.color = r[4][BarFx.state(v)]
	row.word.visible = low
	row.color = FROST if low else r[2]
	row.v = _shown[k] / 100.0
	row.state = BarFx.state(v)
	row.track.queue_redraw()
	row.trend.queue_redraw()
	var icon: TextureRect = row.icon
	if k == "fire":   # the pictures hold still (Kevin, 2026-12-21): a dead fire's is grey, embers' dim
		icon.modulate = [Color(0.5, 0.52, 0.6), Color(0.85, 0.72, 0.68), Color.WHITE, Color.WHITE, Color.WHITE][row.state]
