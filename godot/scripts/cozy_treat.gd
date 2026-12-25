class_name CozyTreat
extends CozyPad
## What the skillet, bread, toasting, pie and coffee pads share. Unlike the older pads each one holds its own rules as well as its
## picture, so it plays and draws without the inn (tools/treat_strips.gd, check_treats.gd). TreatPads owns the one that is up: it
## passes the mouse on (`move`, `press`, `wheel`), calls `step` then `draw` each frame, and reads `result` once `done`.

var t := 0.0
var done := false
var heat := 1.0          ## how hot the hearth is, 0.6 to 1.3: it browns that much faster
var rng := RandomNumberGenerator.new()


func step(_dt: float) -> void:
	pass


func draw(_dt: float) -> void:
	pass


func move(_rel: Vector2) -> void:
	pass


func press(_down: bool) -> void:
	pass


func label() -> String:
	return ""


## {q: "plain" | "good" | "perfect", n: how many it made}
func result() -> Dictionary:
	return {"q": "plain", "n": 1}


## A share of the best score, as the word a dish carries.
static func word_of(share: float) -> String:
	return "perfect" if share >= 0.8 else ("good" if share >= 0.45 else "plain")


static func points(grade: String) -> float:
	return {"perfect": 1.0, "good": 0.6}.get(grade, 0.0)


# ---------------------------------------------------------------- sound: silent where there is no game round the pad

func snd(name: String, vol := 1.0) -> void:
	if Sfx.is_node_ready():
		Sfx.play(name, null, vol)


func hum(name: String, vol: float, pitch := 1.0) -> void:
	if Sfx.is_node_ready():
		Sfx.hold(name, vol, pitch)


func hit(x: float, y: float, grade: String, n := 0) -> void:
	burst(x, y, grade)
	if not Sfx.is_node_ready():
		return
	if grade == "miss":
		snd("aw", 0.7)
	else:
		Sfx.combo(n, grade == "perfect")


# ---------------------------------------------------------------- shared painting

static var _rand := PackedFloat32Array()


## The same random number for the same `i`, 0..1. From a table: the pads ask for thousands a frame.
static func hash1(i: int) -> float:
	if _rand.is_empty():
		_rand.resize(4096)
		for k in 4096:
			_rand[k] = fposmod(sin(k * 12.9898) * 43758.5453, 1.0)
	return _rand[i & 4095]


## Soft value noise, 0..1.
static func noise2(x: float, y: float) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var fx := x - xi
	var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	return lerpf(lerpf(hash1(xi + yi * 57), hash1(xi + 1 + yi * 57), fx), lerpf(hash1(xi + (yi + 1) * 57), hash1(xi + 1 + (yi + 1) * 57), fx), fy)


## Paints into a fresh image with the usual brushes, then gives `img` back. Same size as the pad, so nothing is clipped twice.
func layer(painter: Callable) -> Image:
	var keep := img
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	painter.call()
	var out := img
	img = keep
	return out


func lay(im: Image, at := Vector2i.ZERO) -> void:
	img.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), at)


var _kept := {}


## A picture painted once and kept under `key`: `painter` draws it on a fresh `w` x `h` canvas. The oldest go when there are many.
func kept(key: String, w: int, h: int, painter: Callable) -> Image:
	if not _kept.has(key):
		if _kept.size() > 90:
			_kept.erase(_kept.keys()[0])
		var keep := img
		img = Image.create(w, h, false, Image.FORMAT_RGBA8)
		painter.call()
		_kept[key] = img
		img = keep
	return _kept[key]


const BROWN := [[0.0, Color("f8e6b8")], [0.22, Color("f3d592")], [0.42, Color("e3ab58")], [0.56, Color("c98438")], [0.72, Color("96562a")], [0.95, Color("543020")], [1.3, Color("241820")]]


## How something browns over a fire: pale, gold at about 0.5, dark, then black. `raw` is its own colour before it starts.
static func browned(b: float, raw := Color("f8e6b8")) -> Color:
	for i in range(1, BROWN.size()):
		if b <= BROWN[i][0]:
			var c: Color = (BROWN[i - 1][1] as Color).lerp(BROWN[i][1], clampf((b - BROWN[i - 1][0]) / (BROWN[i][0] - BROWN[i - 1][0]), 0.0, 1.0))
			return raw.lerp(c, clampf(b / 0.3, 0.0, 1.0))
	return BROWN[-1][1]


static func ramp_of(c: Color) -> Array:
	return [c.darkened(0.5).lerp(P.plum, 0.25), c.darkened(0.28), c.darkened(0.12), c, c.lightened(0.16), c.lightened(0.34)]


const GX := 198      ## the brass gauge, as the stir and oven pads have it
const GY := 18
const GH := 124


## A brass gauge painted into the base: `fill` gives the colour inside the glass at a value 0..1; `gold` and `fine` are its windows.
func paint_gauge(fill: Callable, gold: Vector2, fine: Vector2) -> void:
	rect(GX - 3, GY - 5, 21, GH + 10, P.ink)
	for y in range(GY - 4, GY + GH + 4):
		for x in range(GX - 2, GX + 17):
			px(x, y, tone(CozyStir.BRASS, 0.9 - absf((x - (GX - 2)) / 18.0 - 0.3) * 1.5, x, y))
	rect(GX + 2, GY, 11, GH, P.ink)
	for y in range(GY + 1, GY + GH - 1):
		var v := (GY + GH - 1 - y) / float(GH - 2)
		rect(GX + 3, y, 9, 1, fill.call(v))
		if v >= fine.x and v <= fine.y:
			rect(GX + 9, y, 3, 1, P.sage if y % 3 else P.moss)
		if v >= gold.x and v <= gold.y:
			rect(GX + 8, y, 4, 1, P.gold)
	rect(GX + 3, GY + 1, 1, GH - 2, Color(P.white, 0.35))
	for k in 9:
		rect(GX - 1, GY + 4 + k * 14, 2, 1, CozyStir.BRASS[0])
	for y in [GY - 2, GY + GH + 1]:
		for x in [GX + 1, GX + 13]:
			px(x, y, CozyStir.BRASS[3])


var _nv := 0.0
var _nvv := 0.0


func needle(v: float, dt: float, warn := false) -> void:
	var s := spring(_nv, _nvv, v, dt, 240.0, 15.0)
	_nv = s[0]
	_nvv = s[1]
	var y := GY + GH - 1 - int(clampf(_nv, 0.0, 1.0) * (GH - 2))
	sprite(GX - 12, y - 4, ["....oo", "..ooao", "ooaaao", "oaaaao", "ooaaao", "..ooao", "....oo"], {"o": P.ink, "a": P.rose if warn and int(t * 8.0) % 2 else P.white})
	rect(GX + 2, y, 11, 1, P.white)
	rect(GX + 2, y + 1, 11, 1, P.ink)


## Steam or smoke curling up from (x, y).
func wisp(x: float, y: float, n: int, c: Color, rise := 46.0, seed_ := 0.0) -> void:
	for i in n:
		var ph := fposmod(t * 0.42 + i / float(n) + seed_, 1.0)
		var r := 2.0 + ph * 5.0
		ell(x + sin(ph * 5.0 + i * 2.1) * 5.0, y - ph * rise, r, r * 0.8, Color(c, c.a * sin(ph * PI)))
