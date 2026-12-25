class_name ArcadeGames
## The arcade's cabinet games (arcade.gd runs them): each is a Node2D drawn at 320x240 into its cabinet's SubViewport (the
## rules think in 160x120, `X2` turns one into the other; the art is tools/bake_arcade_art.py's assets/arcade/), so the same picture shows on the cabinet's screen in the room and, while you play, big in the middle of yours. All four
## are original to Maplewood Falls. When nobody is playing, a bot plays behind the title (the attract mode).
##   Cocoa Catch    slide a mug left and right under falling marshmallows and candy canes; icicles crack it
##   Sled Hop       a sled runs down the hill: Space hops the rocks and logs, stars in the air are a bonus
##   Pancake Tower  a pancake slides over the stack: Space drops it, what hangs over is lost; a perfect drop keeps it all
##   Star Sweep     fly a little saucer round the arena gathering stars while comets bounce about
## `tick(dt, inp)` with inp {x, y (-1..1), a (Space pressed this frame)}. `tickets()` is what a finished game pays.

const X2 := 2.0
const W := 160.0
const H := 120.0
const NAMES := {"cocoa": "COCOA CATCH", "sled": "SLED HOP", "pancake": "PANCAKE TOWER", "star": "STAR SWEEP"}
const CREAM := Color("#FFF6E8")


static func make(key: String) -> Game:
	var g: Game
	match key:
		"cocoa": g = CocoaGame.new()
		"sled": g = SledGame.new()
		"pancake": g = PancakeGame.new()
		_: g = StarGame.new()
	g.key = key
	g.reset()
	return g


## The other cabinets' screens: a still from a made-up game, drawn once (seeded by the cabinet's id).
static func attract_art(seed_: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var img := Image.create(80, 60, false, Image.FORMAT_RGB8)
	var skies := [Color("#141a3a"), Color("#0e2a24"), Color("#2a1030"), Color("#10203a"), Color("#1a1a1a")]
	var inks := [Color("#ffd040"), Color("#3ff0e0"), Color("#ff4fb0"), Color("#9cff8a"), Color("#ffa34a"), Color("#c79bff"), Color("#eaf4ff")]
	img.fill(skies[rng.randi() % skies.size()])
	for _k in 30:   # stars
		img.set_pixel(rng.randi() % 80, rng.randi() % 40, Color(1, 1, 1, 1) * rng.randf_range(.4, 1))
	match rng.randi() % 4:
		0:   # a maze
			var c: Color = inks[rng.randi() % inks.size()]
			for x in range(4, 76, 8):
				for y in range(6, 56, 8):
					if rng.randf() < .55:
						img.fill_rect(Rect2i(x, y, 8 if rng.randf() < .5 else 2, 2 if rng.randf() < .5 else 8), c)
			img.fill_rect(Rect2i(38, 30, 4, 4), Color("#ffd040"))
		1:   # a road racing off to the horizon
			img.fill_rect(Rect2i(0, 34, 80, 26), Color("#2f6a3a"))
			for y in range(34, 60):
				var hw := 4 + (y - 34) * 1.4
				img.fill_rect(Rect2i(int(40 - hw), y, int(hw * 2), 1), Color("#4a4a52"))
				if (y / 3) % 2 == 0:
					img.fill_rect(Rect2i(39, y, 2, 1), Color("#ffd040"))
			img.fill_rect(Rect2i(34, 50, 12, 6), inks[rng.randi() % inks.size()])
		2:   # invaders of a sort: rows of little critters over a cannon
			for row in 3:
				var c: Color = inks[(row + rng.randi()) % inks.size()]
				for col in 7:
					img.fill_rect(Rect2i(10 + col * 9, 8 + row * 8, 5, 4), c)
			img.fill_rect(Rect2i(36, 52, 8, 3), Color("#eaf4ff"))
		_:   # platforms and a little hero
			for k in 5:
				img.fill_rect(Rect2i(rng.randi() % 60, 14 + k * 9, 20, 2), inks[rng.randi() % inks.size()])
			img.fill_rect(Rect2i(0, 56, 80, 4), Color("#8a5a34"))
			img.fill_rect(Rect2i(20, 50, 3, 6), Color("#ff4fb0"))
	img.fill_rect(Rect2i(0, 0, 80, 7), Color(0, 0, 0))
	for x in range(2, 30, 4):   # a score line of blocky digits
		img.fill_rect(Rect2i(x, 2, 3, 3), CREAM)
	return ImageTexture.create_from_image(img)


class Game extends Node2D:
	var key := ""
	var playing := false   ## false: the attract mode, the bot plays behind the title
	var over := false
	var score := 0
	var t := 0.0
	var over_t := 0.0
	var rng := RandomNumberGenerator.new()
	var fx := Callable()   ## arcade.gd's sounds: fx.call("start" | "over" | "tick" | ...), assets/sfx/pads/arc_*
	var font: Font = load(UiStyle.PIXEL)
	var bits: Array = []   ## flying specks: [at, speed, life left, life, colour, size, gravity], in screen pixels like all below
	var pops: Array = []   ## words floating up: [at, text, colour, life left]
	var shake := 0.0       ## s of screen shake left
	var _told := 0         ## tickets counted up so far on the game-over card
	static var _art := {}

	func reset() -> void:
		over = false
		score = 0
		t = 0.0
		over_t = 0.0
		bits = []
		pops = []
		shake = 0.0
		_told = 0
		_reset()

	func tick(dt: float, inp: Dictionary) -> void:
		t += dt
		if over:
			over_t += dt
			var n := mini(tickets(), int(maxf(over_t - 0.7, 0.0) * maxf(14.0, tickets())))
			if n != _told:
				_told = n
				_sound("tick")
			if not playing and over_t > 2.0:
				reset()   # the attract mode starts again
		else:
			_step(dt, inp if playing else _bot())
		shake = maxf(shake - dt, 0.0)
		for b in bits:
			b[1].y += b[6] * dt
			b[0] += b[1] * dt
			b[2] -= dt
		bits = bits.filter(func(b): return b[2] > 0.0)
		for p in pops:
			p[0].y -= 26.0 * dt
			p[3] -= dt
		pops = pops.filter(func(p): return p[3] > 0.0)
		queue_redraw()

	func end() -> void:
		if not over:
			over = true
			_sound("over")

	func tickets() -> int:
		return 0

	func _sound(s: String) -> void:
		if playing and fx.is_valid():
			fx.call(s)

	func _draw() -> void:
		_paint()
		if playing:
			_text(str(score), Vector2(8, 20), CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		if not playing:
			var logo := _tex("logo")
			_at(Vector2(160, 66 + roundf(sin(t * 1.6) * 2.0)), logo.get_size() / 2.0)
			draw_texture(logo, Vector2.ZERO)
			_at()
			draw_texture(_shared("press"), Vector2(108, 134))
			if fmod(t, 1.0) < 0.65:
				_text("PRESS E", Vector2(0, 151), Color("#ffe08a"))
		elif over:
			_card()

	## The game-over card: drops in, then the tickets count up.
	func _card() -> void:
		var k := clampf(over_t / 0.35, 0.0, 1.0)
		draw_rect(Rect2(0, 0, 320, 240), Color(0.05, 0.03, 0.12, 0.5 * k))
		var y := roundf(lerpf(-120.0, 62.0, 1.0 - pow(1.0 - k, 3.0)))
		draw_texture(_shared("card"), Vector2(66, y))
		var o := _shared("over")
		draw_texture(o, Vector2(roundf(160 - o.get_width() / 2.0), y - 14))
		_text("SCORE %d" % score, Vector2(0, y + 54), CREAM)
		var s := "+%d" % _told
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var x := roundf(160 - (w + 28) / 2.0)
		draw_texture(_shared("ticket"), Vector2(x, y + 82))
		_text(s, Vector2(x + 28, y + 95), Color("#ffdc7a"), HORIZONTAL_ALIGNMENT_LEFT)

	func _tex(part: String) -> Texture2D:
		return _shared(key + "_" + part)

	static func _shared(file: String) -> Texture2D:
		if not _art.has(file):
			_art[file] = load("res://assets/arcade/%s.png" % file)
		return _art[file]

	## Draw from here on with `pivot` of the picture at `at`, on whole pixels; nothing puts it back.
	func _at(at := Vector2.ZERO, pivot := Vector2.ZERO, scl := Vector2.ONE, rot := 0.0) -> void:
		var xf := Transform2D(rot, scl, 0.0, at.round())
		draw_set_transform_matrix(xf * Transform2D(0.0, -pivot.floor()))

	## One frame of a strip.
	func _spr(part: String, frames: int, frame: int, at: Vector2, pivot := Vector2.INF, scl := Vector2.ONE, rot := 0.0, tint := Color.WHITE) -> void:
		var tx := _tex(part)
		var sz := Vector2(tx.get_width() / float(frames), tx.get_height())
		_at(at + _jolt(), sz / 2.0 if pivot == Vector2.INF else pivot, scl, rot)
		draw_texture_rect_region(tx, Rect2(Vector2.ZERO, sz), Rect2(Vector2(sz.x * posmod(frame, frames), 0), sz), tint)
		_at()

	func _jolt() -> Vector2:
		return Vector2(roundf(sin(t * 90.0) * 6.0 * shake), roundf(cos(t * 70.0) * 5.0 * shake))

	## `n` specks thrown out from `at`.
	func _burst(at: Vector2, n: int, cols: Array, speed: float, grav := 260.0, up := 0.0, life := 0.6) -> void:
		for _k in n:
			var v := Vector2.from_angle(randf() * TAU) * speed * randf_range(0.35, 1.0) - Vector2(0, up)
			var l := life * randf_range(0.6, 1.0)
			bits.append([at, v, l, l, Color(cols[randi() % cols.size()]), 2 + randi() % 3, grav])

	func _pop(at: Vector2, s: String, c: Color) -> void:
		pops.append([at, s, c, 0.8])

	func _paint_fx() -> void:
		for b in bits:
			var s: float = ceilf(b[5] * minf(b[2] / b[3] * 2.0, 1.0))
			draw_rect(Rect2((b[0] as Vector2).round(), Vector2(s, s)), b[4])
		for p in pops:
			_text(p[1], (p[0] as Vector2).round() - Vector2(160, 0), Color(p[2], minf(p[3] * 4.0, 1.0)))

	func _text(s: String, at: Vector2, c: Color, al := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		var w := 320.0 if al == HORIZONTAL_ALIGNMENT_CENTER else -1.0
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 2), Vector2(0, 2)]:
			draw_string(font, at + o, s, al, w, 16, Color(0.08, 0.05, 0.16, c.a))
		draw_string(font, at, s, al, w, 16, c)

	func _star(c: Vector2, r: float, col: Color) -> void:
		var p := PackedVector2Array()
		for k in 10:
			var a := -PI / 2 + k * PI / 5
			p.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * .45))
		draw_colored_polygon(p, col)

	func _reset() -> void:
		pass

	func _step(_dt: float, _inp: Dictionary) -> void:
		pass

	func _bot() -> Dictionary:
		return {"x": 0.0, "y": 0.0, "a": false}

	func _paint() -> void:
		pass


## Slide the mug under what falls: marshmallows 1, candy canes 3, an icicle cracks a mug (three mugs).
class CocoaGame extends Game:
	var mx := 80.0
	var items: Array = []   # [x, y, kind (0 marshmallow, 1 cane, 2 icicle), speed]
	var lives := 3
	var spawn := 0.0
	var hurt := 0.0
	var caught := 0    # marshmallows in the mug: a full one is drunk and starts again
	var bump := 0.0    # s left of the mug's squash after a catch
	var lean := 0.0
	const BUMP := 0.3
	const SMOKE := [Vector2(71, 138), Vector2(129, 132), Vector2(218, 133), Vector2(280, 131)]   # over the picture's chimneys

	func _reset() -> void:
		caught = 0
		bump = 0.0
		lean = 0.0
		mx = 80.0
		items = []
		lives = 3
		spawn = 0.4
		hurt = 0.0

	func tickets() -> int:
		return score / 4 + (1 if score > 0 else 0)

	func _step(dt: float, inp: Dictionary) -> void:
		mx = clampf(mx + float(inp.x) * 100.0 * dt, 12.0, W - 12.0)
		var pace := 1.0 + t / 35.0
		spawn -= dt
		if spawn <= 0.0:
			spawn = rng.randf_range(.4, .8) / pace
			var r := rng.randf()
			items.append([rng.randf_range(8.0, W - 8.0), -6.0, 0 if r < .6 else (1 if r < .7 else 2), rng.randf_range(30.0, 42.0) * pace])
		hurt = maxf(hurt - dt, 0.0)
		bump = maxf(bump - dt, 0.0)
		lean = lerpf(lean, float(inp.x) * 0.1, 1.0 - exp(-12.0 * dt))
		for it in items.duplicate():
			it[1] += it[3] * dt
			if it[1] > 98.0 and it[1] < 110.0 and absf(it[0] - mx) < 12.0:
				items.erase(it)
				if it[2] == 2:
					lives -= 1
					hurt = .6
					shake = 0.35
					caught = 0
					_burst(Vector2(it[0] * X2, 206), 16, ["#93cdf6", "#ffffff", "#5f93dc"], 130.0, 320.0, 60.0)
					_burst(Vector2(mx * X2, 208), 12, ["#7d4230", "#a8623e", "#fff6ec"], 90.0, 320.0, 70.0)
					_sound("ice")
					if lives <= 0:
						end()
				else:
					score += 1 if it[2] == 0 else 3
					bump = BUMP
					var at := Vector2(mx * X2, 200)
					if it[2] == 0:
						caught += 1
						_burst(at, 7, ["#7d4230", "#a8623e", "#ffffff"], 60.0, 300.0, 60.0, 0.45)
						_pop(at - Vector2(0, 14), "+1", CREAM)
						_sound("marsh")
						if caught % 7 == 0:   # a full mug
							_burst(at - Vector2(0, 10), 22, ["#ffe08a", "#ffb648", "#ffffff"], 110.0, 120.0, 40.0, 0.8)
					else:
						_burst(at, 12, ["#e0483e", "#fff6ec", "#ffe08a"], 95.0, 200.0, 50.0)
						_pop(at - Vector2(0, 14), "+3", Color("#ffe08a"))
						_sound("cane")
			elif it[1] > 114.0:   # past the mug: it lands on the rail
				items.erase(it)
				var g := Vector2(it[0] * X2, 226)
				if it[2] == 2:
					_burst(g, 14, ["#93cdf6", "#cdf0ff", "#ffffff"], 90.0, 300.0, 70.0, 0.5)
					_sound("shatter")
				else:
					_burst(g, 8, ["#ffffff", "#d6e1fa"], 45.0, 200.0, 40.0, 0.4)

	func _bot() -> Dictionary:
		var target := mx
		var best := -99.0
		for it in items:
			if it[2] != 2 and it[1] > best and it[1] < 104.0:
				best = it[1]
				target = it[0]
		for it in items:
			if it[2] == 2 and it[1] > 60.0 and absf(it[0] - mx) < 16.0:
				target = mx + (24.0 if it[0] < mx else -24.0)
		return {"x": clampf((target - mx) / 6.0, -1.0, 1.0), "y": 0.0, "a": false}

	func _paint() -> void:
		draw_texture(_tex("bg"), Vector2.ZERO)
		for k in 9:   # a few of the stars twinkle
			if fmod(t * 0.7 + k * 0.37, 1.0) < 0.16:
				var p := Vector2(fmod(k * 73.0 + 21.0, 300.0) + 8.0, fmod(k * 31.0, 92.0) + 6.0)
				draw_rect(Rect2(p - Vector2(1, 0), Vector2(3, 1)), Color("#f4f8ff"))
				draw_rect(Rect2(p - Vector2(0, 1), Vector2(1, 3)), Color("#f4f8ff"))
		for k in SMOKE.size():   # smoke off the chimneys, bending with the wind
			for n in 14:
				var a := fmod(t * 0.16 + n / 14.0 + k * 0.13, 1.0)
				draw_circle((SMOKE[k] + Vector2(a * a * 22.0 + sin(a * 7.0 + k) * 2.0, -a * 40.0)).round(), roundf(1.0 + a * 5.0), Color(0.78, 0.76, 0.92, 0.2 * (1.0 - a)))
		_snow(34, 14.0, 1.0, Color(0.68, 0.74, 0.93))
		for it in items:
			var p := Vector2(it[0], it[1]) * X2
			var turn := int(t * 7.0 + it[0])
			match int(it[2]):
				0: _spr("marsh", 4, turn, p)
				1: _spr("cane", 8, turn, p)
				_: _spr("ice", 4, turn, p)
		if hurt == 0.0 or int(t * 14.0) % 2 == 0:
			var q := bump / BUMP
			var squash := -sin(q * PI * 2.0) * q * 0.22
			_spr("mug", 8, 7 if hurt > 0.0 else caught % 7, Vector2(mx * X2, 231), Vector2(28, 50), Vector2(1.0 + squash, 1.0 - squash), lean)
			for k in 3:   # steam
				var a := fmod(t * 0.7 + k / 3.0, 1.0)
				var s := Vector2(mx * X2 - 10 + k * 9 + sin(a * 5.0 + k * 2.0) * 3.0 - lean * 60.0 * a, 194 - a * 22.0).round()
				draw_rect(Rect2(s, Vector2(2, 4)), Color(1, 1, 1, 0.45 * sin(a * PI)))
		_paint_fx()
		_snow(16, 34.0, 2.0, Color("#f4f8ff"))
		for k in lives if playing else 0:
			draw_texture(_tex("life"), Vector2(292 - k * 23, 4))

	## Snow drifting down: `n` flakes at `speed`.
	func _snow(n: int, speed: float, size: float, c: Color) -> void:
		for k in n:
			var y := fposmod(k * 53.7 + t * speed * (1.0 + (k % 5) * 0.12), 250.0) - 5.0
			var x := fposmod(k * 87.3 + sin(t * 0.8 + k) * 8.0 + t * speed * 0.3, 330.0) - 5.0
			draw_rect(Rect2(roundf(x), roundf(y), size, size), c)


## Hop the rocks and logs on the way down the hill; stars in the air are 2 more.
class SledGame extends Game:
	const GY := 98.0
	var y := 0.0
	var vy := 0.0
	var obs: Array = []   # [x, kind (0 rock, 1 log, 2 star), height above the snow]
	var speed := 60.0
	var dist := 0.0
	var stars := 0
	var next := 1.2

	func _reset() -> void:
		y = 0.0
		vy = 0.0
		obs = []
		speed = 60.0
		dist = 0.0
		stars = 0
		next = 1.2

	func tickets() -> int:
		return score / 3 + (1 if score > 0 else 0)

	func _step(dt: float, inp: Dictionary) -> void:
		speed = minf(60.0 + t * 2.0, 135.0)
		dist += speed * dt
		score = int(dist / 50.0) + stars * 2
		if inp.a and y <= 0.0:
			vy = 150.0
			_sound("hop")
		vy -= 430.0 * dt
		y += vy * dt
		if y <= 0.0:
			y = 0.0
			vy = 0.0
		next -= dt
		if next <= 0.0:
			next = rng.randf_range(.9, 1.7) * 70.0 / speed
			var r := rng.randf()
			obs.append([W + 10.0, 0 if r < .45 else (1 if r < .8 else 2), rng.randf_range(22.0, 38.0) if r >= .8 else 0.0])
		for o in obs.duplicate():
			o[0] -= speed * dt
			if o[0] < -16.0:
				obs.erase(o)
				continue
			if o[1] == 2:
				if absf(o[0] - 32.0) < 8.0 and absf(o[2] - (y + 5.0)) < 9.0:
					obs.erase(o)
					stars += 1
					_sound("blip")
			elif o[0] < 40.0 and o[0] + (10.0 if o[1] == 0 else 14.0) > 24.0 and y < (8.0 if o[1] == 0 else 6.0):
				end()

	func _bot() -> Dictionary:
		for o in obs:
			if o[1] != 2 and o[0] - 40.0 > 0.0 and o[0] - 40.0 < speed * .2:
				return {"x": 0.0, "y": 0.0, "a": rng.randf() < .9}
		return {"x": 0.0, "y": 0.0, "a": false}

	func _paint() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(X2, X2))   # TEMP until redrawn
		draw_rect(Rect2(0, 0, W, H), Color("#10203a"))
		draw_circle(Vector2(128, 22), 9, Color("#f3ecd6"))
		draw_circle(Vector2(132, 19), 8, Color("#10203a"))
		for k in 9:   # far pines, drifting past
			var px := fposmod(k * 22.0 - dist * .25, W + 20.0) - 10.0
			draw_colored_polygon(PackedVector2Array([Vector2(px - 7, GY - 6), Vector2(px + 7, GY - 6), Vector2(px, GY - 30 - (k % 3) * 5)]), Color("#1f4a3a"))
		draw_rect(Rect2(0, GY, W, H - GY), Color("#e8eef6"))
		for k in 12:
			draw_rect(Rect2(fposmod(k * 17.0 - dist, W), GY + 4 + (k % 3) * 5, 5, 1), Color("#c8d4e2"))
		for o in obs:
			var x: float = o[0]
			match int(o[1]):
				0:
					draw_circle(Vector2(x + 5, GY - 3), 5, Color("#7a7c86"))
					draw_rect(Rect2(x + 2, GY - 7, 4, 2), Color("#f2f4f8"))
				1:
					draw_rect(Rect2(x, GY - 6, 14, 6), Color("#7a4a28"))
					draw_circle(Vector2(x + 14, GY - 3), 3, Color("#c9a06a"))
				_:
					_star(Vector2(x, GY - o[2]), 4.5, Color("#ffd040"))
		var sy := GY - y
		draw_rect(Rect2(23, sy - 2, 18, 2), Color("#8a5a34"))       # runners
		draw_rect(Rect2(25, sy - 6, 14, 4), Color("#c8382e"))       # the sled
		draw_rect(Rect2(29, sy - 13, 6, 7), Color("#2e5fb8"))       # the rider's coat
		draw_circle(Vector2(32, sy - 15), 3, Color("#f0c8a8"))
		draw_rect(Rect2(29, sy - 19, 6, 2), Color("#e8342c"))       # a bobble hat
		draw_rect(Rect2(W - 44, 3, 40, 8), Color(0, 0, 0, .4))
		_star(Vector2(W - 38, 7), 3, Color("#ffd040"))
		_text("x%d" % stars, Vector2(W - 32, 10), CREAM, HORIZONTAL_ALIGNMENT_LEFT)


## Drop each pancake on the stack: what hangs over is lost, a perfect drop keeps it whole (2 points).
class PancakeGame extends Game:
	const LH := 7.0
	const BASE_Y := 104.0
	var stack: Array = []   # [x, width], from the plate up
	var cx := 0.0
	var cw := 60.0
	var dir := 1.0
	var speed := 50.0
	var cam := 0.0
	var falling: Array = []   # trimmed bits: [x, y, width, vy]

	func _reset() -> void:
		stack = [[50.0, 60.0]]
		cw = 60.0
		cx = 0.0
		dir = 1.0
		speed = 50.0
		cam = 0.0
		falling = []

	func tickets() -> int:
		return score / 2 + (1 if score > 0 else 0)

	func _step(dt: float, inp: Dictionary) -> void:
		cx += dir * speed * dt
		if cx < 0.0 or cx + cw > W:
			dir = -dir
			cx = clampf(cx, 0.0, W - cw)
		for f in falling.duplicate():
			f[3] += 300.0 * dt
			f[1] += f[3] * dt
			if f[1] > H + 10.0:
				falling.erase(f)
		cam = lerpf(cam, maxf(0.0, (stack.size() - 8) * LH), minf(dt * 4.0, 1.0))
		if not inp.a:
			return
		var base: Array = stack.back()
		var l := maxf(cx, base[0])
		var r := minf(cx + cw, base[0] + base[1])
		var y := BASE_Y - LH * stack.size()
		if r - l < 1.0:
			falling.append([cx, y + cam, cw, 0.0])
			end()
			return
		if absf(cx - base[0]) < 2.0:
			stack.append([base[0], base[1]])
			score += 2
			_sound("jump")
		else:
			if cx < l:
				falling.append([cx, y + cam, l - cx, 0.0])
			if cx + cw > r:
				falling.append([r, y + cam, cx + cw - r, 0.0])
			stack.append([l, r - l])
			score += 1
			_sound("blip")
		cw = stack.back()[1]
		speed = minf(50.0 + stack.size() * 4.0, 150.0)
		dir = 1.0 if rng.randf() < .5 else -1.0
		cx = 0.0 if dir > 0.0 else W - cw

	func _bot() -> Dictionary:
		var base: Array = stack.back()
		return {"x": 0.0, "y": 0.0, "a": absf(cx - base[0]) < 2.5 and rng.randf() < .35 or (stack.size() > 14 and rng.randf() < .02)}

	func _cake(x: float, y: float, w: float) -> void:
		draw_rect(Rect2(x, y, w, LH - 1), Color("#d9a35a"))
		draw_rect(Rect2(x, y, w, 2), Color("#f0c27a"))
		draw_rect(Rect2(x, y + LH - 2, w, 1), Color("#9a6234"))

	func _paint() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(X2, X2))   # TEMP until redrawn
		draw_rect(Rect2(0, 0, W, H), Color("#3a2430"))
		draw_rect(Rect2(52, 10, 56, 34), Color("#1c2350"))             # a kitchen window with snow falling past
		for k in 10:
			draw_rect(Rect2(54 + fposmod(k * 13.0, 52.0), 12 + fposmod(t * 10.0 + k * 7.0, 30.0), 1, 1), Color.WHITE)
		draw_rect(Rect2(52, 26, 56, 2), Color("#6a4a3a"))
		draw_rect(Rect2(79, 10, 2, 34), Color("#6a4a3a"))
		draw_rect(Rect2(0, BASE_Y + 6 + cam, W, 20), Color("#7a4a28"))   # the counter
		draw_rect(Rect2(36, BASE_Y + 3 + cam, 88, 4), Color("#f2f0ea"))  # the plate
		for i in stack.size():
			_cake(stack[i][0], BASE_Y - LH * i + cam, stack[i][1])
		var top: Array = stack.back()
		draw_rect(Rect2(top[0] + top[1] * .3, BASE_Y - LH * (stack.size() - 1) + cam - 1, top[1] * .4, 2), Color("#a05a1a"))   # syrup
		draw_rect(Rect2(top[0] + top[1] * .5 - 3, BASE_Y - LH * (stack.size() - 1) + cam - 3, 6, 3), Color("#ffe39a"))         # butter
		if not over:
			_cake(cx, BASE_Y - LH * stack.size() + cam, cw)
		for f in falling:
			_cake(f[0], f[1], f[2])


## Gather the stars round the arena; every fourth one lets in another comet. Three saucers.
class StarGame extends Game:
	var p := Vector2(80, 64)
	var lives := 3
	var star := Vector2()
	var comets: Array = []   # [pos, vel]
	var hurt := 0.0

	func _reset() -> void:
		p = Vector2(80, 64)
		lives = 3
		hurt = 0.0
		comets = []
		_new_star()
		_add_comet()

	func tickets() -> int:
		return score / 2 + (1 if score > 0 else 0)

	func _new_star() -> void:
		star = Vector2(rng.randf_range(14, W - 14), rng.randf_range(22, H - 12))

	func _add_comet() -> void:
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(32.0, 48.0)
		comets.append([Vector2(rng.randf_range(10, W - 10), 18.0 if p.y > 64.0 else H - 10.0), v])

	func _step(dt: float, inp: Dictionary) -> void:
		p += Vector2(inp.x, inp.y).limit_length(1.0) * 72.0 * dt
		p = p.clamp(Vector2(8, 20), Vector2(W - 8, H - 8))
		if p.distance_to(star) < 8.0:
			score += 1
			_sound("blip")
			_new_star()
			if score % 4 == 0 and comets.size() < 8:
				_add_comet()
		hurt = maxf(hurt - dt, 0.0)
		for c in comets:
			c[0] += c[1] * dt
			if c[0].x < 6.0 or c[0].x > W - 6.0:
				c[1].x = -c[1].x
			if c[0].y < 18.0 or c[0].y > H - 6.0:
				c[1].y = -c[1].y
			c[0] = c[0].clamp(Vector2(6, 18), Vector2(W - 6, H - 6))
			if hurt == 0.0 and c[0].distance_to(p) < 7.0:
				lives -= 1
				hurt = 1.5
				_sound("hurt")
				if lives <= 0:
					end()

	func _bot() -> Dictionary:
		var d := (star - p).normalized()
		for c in comets:
			var off: Vector2 = p - c[0]
			if off.length() < 24.0:
				d += off.normalized() * 1.6
		d = d.normalized()
		return {"x": d.x, "y": d.y, "a": false}

	func _paint() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(X2, X2))   # TEMP until redrawn
		draw_rect(Rect2(0, 0, W, H), Color("#0a0a1e"))
		for k in 40:
			draw_rect(Rect2(fmod(k * 41.0, W), fmod(k * 29.0 + t * (2 + k % 3), H), 1, 1), Color(1, 1, 1, .3 + (k % 3) * .2))
		draw_rect(Rect2(3, 15, W - 6, H - 18), Color("#3ff0e0"), false, 1.0)
		_star(star, 5.0 + sin(t * 6.0), Color("#ffd040"))
		for c in comets:
			var v: Vector2 = c[1].normalized()
			for k in 4:
				draw_circle(c[0] - v * (k * 3 + 3), 3.0 - k * .6, Color(1, .55, .15, .5 - k * .1))
			draw_circle(c[0], 3.5, Color("#ff8a3a"))
			draw_circle(c[0] + Vector2(-1, -1), 1.5, Color("#ffd8a0"))
		if hurt == 0.0 or int(t * 12.0) % 2 == 0:
			draw_circle(p + Vector2(0, -2), 3.5, Color("#9fe0ff"))
			draw_rect(Rect2(p.x - 7, p.y - 1, 14, 4), Color("#b9bec4"))
			for k in 3:
				draw_rect(Rect2(p.x - 5 + k * 4, p.y + 1, 2, 1), [Color("#ff4fb0"), Color("#ffd040"), Color("#3ff0e0")][(k + int(t * 6.0)) % 3])
		for k in lives:
			draw_rect(Rect2(W - 10 - k * 9, 5, 7, 3), Color("#b9bec4"))
