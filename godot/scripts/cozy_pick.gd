class_name CozyPick
extends CozyTreat
## What to cook: two or three things side by side on a board. Mouse sideways looks along them, a click takes one.

const NAMES := {"pancakes": "Pancakes", "panfish": "Pan-fried fish", "cheesetoast": "Cheese toast", "sausage": "Sausages", "mallow": "Marshmallows"}

var kinds: Array = []
var at := 0
var _x := 0.0
var _lift: Array = []
var _ims: Array = []


func _init(list: Array) -> void:
	kinds = list
	_x = 0.5
	for k in kinds:
		_lift.append(0.0)


func move(rel: Vector2) -> void:
	_x = clampf(_x + rel.x * 0.006, 0.0, kinds.size() - 0.01)
	if int(_x) != at:
		at = int(_x)
		snd("pick_look")


func press(down: bool) -> void:
	if down and not done:
		done = true
		snd("pick_take")


func picked() -> String:
	return kinds[at]


func step(dt: float) -> void:
	t += dt
	for i in kinds.size():
		_lift[i] = lerpf(_lift[i], 1.0 if i == at else 0.0, minf(1.0, dt * 14.0))


func label() -> String:
	return "%s · E or click to start" % NAMES[picked()]


func _picture(kind: String) -> Image:
	var c := Vector2(W, H) * 0.5
	if kind in ["pancakes", "panfish"]:
		var s := CozySkillet.new(kind)
		return s.layer(func() -> void:
			s.ell(c.x + 2, c.y + 13, 31, 12, Color(P.ink, 0.4))
			s.ell(c.x, c.y + 9, 31, 13, P.ink)
			s.ell(c.x, c.y + 8, 30, 12, P.white)
			s.ell(c.x, c.y + 9, 23, 8, P.snow)
			for i in (3 if kind == "pancakes" else 1):
				s._paint_cake(c + Vector2([0, 2, -1][i], 4 - i * 6), 24.0, 0.6, 0.5, 0.4, 4.0, false)
			if kind == "pancakes":   # a pat of butter
				s.rect(int(c.x) - 5, int(c.y) - 14, 11, 8, P.ink)
				s.rect(int(c.x) - 4, int(c.y) - 13, 9, 4, P.cream)
				s.rect(int(c.x) - 4, int(c.y) - 9, 9, 2, P.butter))
	var b := CozyToast.new(kind)
	for i in CozyToast.SEG:
		b.skin[i] = 0.5 if kind != "mallow" else 0.18 + 0.32 * hash1(i + 3)
	return b.layer(func() -> void:
		b.ell(c.x + 2, c.y + 22, 26, 6, Color(P.ink, 0.35))
		b._food(c))


func draw(dt: float) -> void:
	if not ensure_base("pick" + str(kinds)):
		paint_card()
		for y in range(26, 140):
			for x in range(10, W - 10):
				if x in [10, W - 11] or y in [26, 139]:
					px(x, y, P.ink)
				else:
					px(x, y, tone([P.wood, P.wood2, P.wood3, P.caramel], 0.5 + sin(y * 0.8 + noise2(x * 0.03, y * 0.3) * 6.0) * 0.12 + (0.3 if y == 27 else 0.0), x, y))
		_ims = kinds.map(func(k): return _picture(k))
		store_base()
	begin()
	for i in kinds.size():
		var c := Vector2(W * (i + 0.5) / kinds.size() * 0.88 + W * 0.06, 86)
		var l: float = _lift[i]
		ell(c.x, c.y + 4, 31, 29, Color(P.ink, 0.25 * l))
		ring(c.x, c.y + 4, 32, 30, 2, Color(P.gold, l))
		lay(_ims[i], Vector2i((c - Vector2(W, H) * 0.5 - Vector2(0, l * (6.0 + sin(t * 4.0) * 1.5))).round()))
	draw_fx(dt)
