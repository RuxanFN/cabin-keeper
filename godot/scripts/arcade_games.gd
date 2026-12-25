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
			var n := mini(tickets(), int(maxf(over_t - 1.1, 0.0) * maxf(14.0, tickets())))
			if n != _told:
				_told = n
				_sound("tick")
			if not playing and over_t > 2.0:
				reset()   # the attract mode starts again
		else:
			_step(dt, inp if playing else _bot())
		_drift(dt)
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
		var k := clampf((over_t - 0.5) / 0.35, 0.0, 1.0)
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

	func _reset() -> void:
		pass

	func _step(_dt: float, _inp: Dictionary) -> void:
		pass

	## What keeps moving once the game is over too.
	func _drift(_dt: float) -> void:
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
	var land := 0.0       # s left of the squash after a landing
	var hops: Array = []  # dist at each take-off and landing, in turn: gaps in the trail
	var spray := 0.0
	const LAND := 0.18
	const SNOWY := ["#fff6ee", "#fbdfe4", "#e2bcdc"]

	func _reset() -> void:
		y = 0.0
		vy = 0.0
		obs = []
		speed = 60.0
		dist = 0.0
		stars = 0
		next = 1.2
		land = 0.0
		hops = []

	func tickets() -> int:
		return score / 3 + (1 if score > 0 else 0)

	func _step(dt: float, inp: Dictionary) -> void:
		speed = minf(60.0 + t * 2.0, 135.0)
		dist += speed * dt
		score = int(dist / 50.0) + stars * 2
		if inp.a and y <= 0.0:
			vy = 150.0
			_sound("hop")
			hops.append(dist)
			_burst(Vector2(50, 197), 8, SNOWY, 60.0, 260.0, 40.0, 0.4)
		vy -= 430.0 * dt
		y += vy * dt
		land = maxf(land - dt, 0.0)
		if y <= 0.0:
			if hops.size() % 2 == 1 and vy < 0.0:   # back on the snow
				hops.append(dist)
				land = LAND
				_burst(Vector2(60, 197), 14, SNOWY, 85.0, 280.0, 50.0, 0.45)
				_sound("land")
			while hops.size() > 1 and dist - hops[1] > 40.0:
				hops = hops.slice(2)
			spray -= dt
			if spray <= 0.0:   # snow off the runners
				spray = 0.045
				bits.append([Vector2(46, 196), Vector2(-speed * randf_range(0.5, 1.1), -randf_range(15.0, 60.0)), 0.4, 0.4, Color(SNOWY[randi() % 3]), 2 + randi() % 2, 260.0])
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
					_burst(Vector2(o[0] * X2, 196 - o[2] * X2), 14, ["#ffdc5a", "#fff6b8", "#ffb83c"], 100.0, 120.0, 20.0)
					_pop(Vector2(o[0] * X2, 184 - o[2] * X2), "+2", Color("#ffe08a"))
					_sound("star")
			elif o[0] < 40.0 and o[0] + (10.0 if o[1] == 0 else 14.0) > 24.0 and y < (8.0 if o[1] == 0 else 6.0):
				shake = 0.4
				_burst(Vector2(76, 190), 26, SNOWY, 130.0, 300.0, 60.0, 0.7)
				_sound("crash")
				end()

	func _bot() -> Dictionary:
		for o in obs:
			if o[1] != 2 and o[0] - 40.0 > 0.0 and o[0] - 40.0 < speed * .2:
				return {"x": 0.0, "y": 0.0, "a": rng.randf() < .9}
		return {"x": 0.0, "y": 0.0, "a": false}

	func _paint() -> void:
		var run := dist * X2
		draw_texture(_tex("bg"), Vector2.ZERO)
		_strip("far", run * 0.08, 0.0)
		_strip("near", run * 0.35, 0.0)
		_strip("ground", run, 193.0)
		var marks: Array = [dist - 40.0] + hops   # the runners' trail, broken where the sled was in the air
		if marks.size() % 2 == 1:
			marks.append(dist)
		for k in range(0, marks.size(), 2):
			var x0 := roundf(maxf(50.0 - (dist - marks[k]) * X2, 0.0))
			var x1 := roundf(50.0 - (dist - marks[k + 1]) * X2)
			if x1 > x0:
				draw_rect(Rect2(x0, 198, x1 - x0, 1), Color("#b994cc"))
				draw_rect(Rect2(x0, 202, x1 - x0, 1), Color("#b994cc"))
		for o in obs:
			var x: float = o[0] * X2
			match int(o[1]):
				0: _spr("rock", 1, 0, Vector2(x + 10, 199), Vector2(14, 23))
				1: _spr("log", 1, 0, Vector2(x + 15, 199), Vector2(18, 19))
				_: _spr("star", 6, int(t * 9.0), Vector2(x, 196 - o[2] * X2 + sin(t * 4.0 + o[2]) * 2.0))
		var foot := Vector2(64, 197 - y * X2)
		if over:   # the sled stops dead, the rider flies on and lands in the snow
			var a := minf(over_t / 0.75, 1.0)
			_spr("apart", 2, 0, foot + Vector2(-6.0 * a, 0), Vector2(29, 48), Vector2.ONE, -0.12)
			_spr("apart", 2, 1, Vector2(66 + 84 * a, lerpf(foot.y - 24, 188, a) - sin(a * PI) * 52.0), Vector2(29, 26), Vector2.ONE, a * TAU * 1.25)
		else:
			var f := int(t * 8.0) % 2 if y <= 0.0 else (2 if vy > 0.0 else 3)
			var sq := land / LAND * 0.16
			_spr("rider", 4, f, foot, Vector2(29, 48), Vector2(1.0 + sq, 1.0 - sq), clampf(-vy * 0.0016, -0.2, 0.2) if y > 0.0 else 0.0)
		_paint_fx()
		if playing:
			_spr("star", 6, 0, Vector2(268, 14))
			_text("x%d" % stars, Vector2(282, 20), Color("#ffe08a"), HORIZONTAL_ALIGNMENT_LEFT)

	## A layer that repeats every 640 pixels, `off` along.
	func _strip(part: String, off: float, at_y: float) -> void:
		var x := -roundf(fposmod(off, 640.0))
		draw_texture(_tex(part), Vector2(x, at_y))
		if x < -320.0:
			draw_texture(_tex(part), Vector2(x + 640.0, at_y))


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
	var drop := 0.0   # s until the last pancake has settled on the stack
	var wob := 0.0    # 1..0, how much the tower sways
	const DROP := 0.1

	func _reset() -> void:
		stack = [[50.0, 60.0]]
		cw = 60.0
		cx = 0.0
		dir = 1.0
		speed = 50.0
		cam = 0.0
		falling = []
		drop = 0.0
		wob = 0.0

	func tickets() -> int:
		return score / 2 + (1 if score > 0 else 0)

	func _step(dt: float, inp: Dictionary) -> void:
		cx += dir * speed * dt
		if cx < 0.0 or cx + cw > W:
			dir = -dir
			cx = clampf(cx, 0.0, W - cw)
		cam = lerpf(cam, maxf(0.0, (stack.size() - 8) * LH), minf(dt * 4.0, 1.0))
		if not inp.a:
			return
		var base: Array = stack.back()
		var l := maxf(cx, base[0])
		var r := minf(cx + cw, base[0] + base[1])
		var y := BASE_Y - LH * stack.size()
		if r - l < 1.0:
			falling.append([cx, y + cam, cw, 0.0])
			_sound("slip")
			end()
			return
		drop = DROP
		var land_at := Vector2((l + r) / 2.0, y + cam + 4.0) * X2
		if absf(cx - base[0]) < 2.0:
			stack.append([base[0], base[1]])
			score += 2
			_sound("perfect")
			_burst(land_at, 24, ["#ffe08a", "#fff6b8", "#ffb648"], 120.0, 120.0, 30.0, 0.7)
			_pop(land_at - Vector2(0, 22), "PERFECT", Color("#ffe08a"))
		else:
			if cx < l:
				falling.append([cx, y + cam, l - cx, 0.0])
			if cx + cw > r:
				falling.append([r, y + cam, cx + cw - r, 0.0])
			stack.append([l, r - l])
			score += 1
			wob = 1.0
			_sound("stack")
			_burst(land_at, 8, ["#ffdf9c", "#eeb25c", "#ee9430"], 60.0, 260.0, 30.0, 0.4)
		cw = stack.back()[1]
		speed = minf(50.0 + stack.size() * 4.0, 150.0)
		dir = 1.0 if rng.randf() < .5 else -1.0
		cx = 0.0 if dir > 0.0 else W - cw

	func _drift(dt: float) -> void:
		drop = maxf(drop - dt, 0.0)
		wob = move_toward(wob, 0.0, dt * 1.6)
		for f in falling.duplicate():
			f[3] += 300.0 * dt
			f[1] += f[3] * dt
			if f[1] > H + 10.0:
				falling.erase(f)

	func _bot() -> Dictionary:
		var base: Array = stack.back()
		return {"x": 0.0, "y": 0.0, "a": absf(cx - base[0]) < 2.5 and rng.randf() < .35 or (stack.size() > 14 and rng.randf() < .02)}

	func _paint() -> void:
		var up := cam * X2
		draw_texture(_tex("bg"), Vector2(0, -200 + roundf(minf(up * 0.4, 200.0))))
		var win := 18.0 + roundf(minf(up * 0.4, 200.0))   # snow past the window
		for k in 14:
			var fall := Vector2(fposmod(k * 23.0 + sin(t + k) * 4.0, 90.0), fposmod(t * (9.0 + k % 4 * 2.0) + k * 17.0, 64.0))
			if absf(fall.x - 45.0) > 3.0 and absf(fall.y - 33.0) > 3.0 and absf(fall.x - 45.0) < 34.0:
				draw_rect(Rect2((Vector2(115, win + 8) + fall).round(), Vector2(1 + k % 2, 1 + k % 2)), Color("#f4f8ff"))
		for k in 3:   # the kettle's steam
			var a := fmod(t * 0.5 + k / 3.0, 1.0)
			draw_circle(Vector2(63 + a * 8.0 + sin(a * 6.0 + k) * 2.0, win + 82 - a * 26.0).round(), roundf(1.0 + a * 4.0), Color(1, 0.95, 0.9, 0.28 * (1.0 - a)))
		draw_texture(_tex("counter"), Vector2(0, roundf(208 + up)))
		var n := stack.size()
		for i in n:
			var yy := (BASE_Y - LH * i) * X2 + up
			if yy > 250.0:
				continue
			_cake(_mid(i), yy - (drop / DROP * 9.0 if i == n - 1 else 0.0), stack[i][1], i == n - 1)
		var top := Vector2(_mid(n - 1), (BASE_Y - LH * (n - 1)) * X2 + up - drop / DROP * 9.0)
		if stack.back()[1] > 11.0:
			_spr("butter", 1, 0, top + Vector2(0, 2 - sin(drop / DROP * PI) * 4.0), Vector2(11, 11))
		for k in 3:
			var a := fmod(t * 0.6 + k / 3.0, 1.0)
			draw_rect(Rect2((top + Vector2(-14 + k * 13 + sin(a * 5.0 + k * 2.0) * 3.0, -8 - a * 22.0)).round(), Vector2(2, 4)), Color(1, 1, 1, 0.4 * sin(a * PI)))
		if not over:
			_cake((cx + cw / 2.0) * X2, (BASE_Y - LH * n) * X2 + up - 10.0 + sin(t * 6.0) * 1.5, cw)
		for f in falling:
			_cake((f[0] + f[2] / 2.0) * X2, f[1] * X2, f[2], false, f[3] * 0.004 * (1.0 if f[0] + f[2] / 2.0 > 80.0 else -1.0))
		_paint_fx()

	## The middle of pancake `i` on the screen: the tower sways after a landing, the top most.
	func _mid(i: int) -> float:
		return (stack[i][0] + stack[i][1] / 2.0) * X2 + sin(t * 16.0 - i * 0.35) * wob * 7.0 * minf(i / 8.0, 1.0)

	## A pancake `w` wide with its middle at `x`; its art is a row of pancake_cakes.png, two pixels wider each row.
	func _cake(x: float, at_y: float, w: float, syrup := false, rot := 0.0) -> void:
		var row := clampi(roundi(w), 1, 60)
		_at(Vector2(x, at_y + 4), Vector2(64, 12), Vector2.ONE, rot)
		draw_texture_rect_region(_tex("cakes"), Rect2(0, 0, 128, 24), Rect2(0, row * 24, 128, 24))
		if syrup:
			draw_texture_rect_region(_tex("cakes"), Rect2(0, 0, 128, 24), Rect2(128, row * 24, 128, 24))
		_at()


## Gather the stars round the arena; every fourth one lets in another comet. Three saucers.
class StarGame extends Game:
	var p := Vector2(80, 64)
	var lives := 3
	var star := Vector2()
	var comets: Array = []   # [pos, vel]
	var hurt := 0.0
	var tilt := 0.0
	var born := 0.0   # when the star came
	const TAIL := [Color("#ffd05c"), Color("#ff8a2c"), Color("#b83a4c")]

	func _reset() -> void:
		p = Vector2(80, 64)
		lives = 3
		hurt = 0.0
		tilt = 0.0
		comets = []
		_new_star()
		_add_comet()

	func tickets() -> int:
		return score / 2 + (1 if score > 0 else 0)

	func _new_star() -> void:
		born = t
		star = Vector2(rng.randf_range(14, W - 14), rng.randf_range(22, H - 12))

	func _add_comet() -> void:
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(32.0, 48.0)
		comets.append([Vector2(rng.randf_range(10, W - 10), 18.0 if p.y > 64.0 else H - 10.0), v])

	func _step(dt: float, inp: Dictionary) -> void:
		p += Vector2(inp.x, inp.y).limit_length(1.0) * 72.0 * dt
		tilt = lerpf(tilt, float(inp.x) * 0.28, 1.0 - exp(-10.0 * dt))
		if (inp.x != 0.0 or inp.y != 0.0) and int(t * 30.0) % 2 == 0:   # its glow left behind
			bits.append([p * X2 + Vector2(randf_range(-7, 7), 8), Vector2(0, 22), 0.35, 0.35, Color("#ff9af0") if randf() < 0.5 else Color("#4cf0dc"), 2, 0.0])
		p = p.clamp(Vector2(8, 20), Vector2(W - 8, H - 8))
		if p.distance_to(star) < 8.0:
			score += 1
			_burst(star * X2, 20, ["#ffdc5a", "#fff6b8", "#ffb83c", "#ff9af0"], 120.0, 0.0, 0.0, 0.55)
			_pop(star * X2 - Vector2(0, 12), "+1", Color("#ffe08a"))
			_sound("star")
			_new_star()
			if score % 4 == 0 and comets.size() < 8:
				_add_comet()
				_sound("comet")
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
				shake = 0.35
				_burst(p * X2, 22, ["#ff8a2c", "#ffd05c", "#a6aad4", "#ffffff"], 140.0, 0.0)
				_sound("zap")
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
		draw_texture(_tex("bg"), Vector2.ZERO)
		for k in 14:   # dust drifting by
			var d := Vector2(fposmod(k * 71.0 - t * (4.0 + k % 3 * 5.0), 300.0) + 10.0, fposmod(k * 47.0, 194.0) + 34.0)
			draw_rect(Rect2(d.round(), Vector2.ONE * (1 + k % 2)), Color(0.8, 0.8, 1.0, 0.25 + 0.25 * sin(t * 3.0 + k * 2.0)))
		var at := star * X2
		var grow := minf((t - born) * 5.0, 1.0)
		for r in 3:
			draw_circle(at, 18.0 - r * 4.0 + sin(t * 5.0) * 1.5, Color(1.0, 0.8, 0.3, 0.1))
		_spr("star", 6, int(t * 9.0), at, Vector2.INF, Vector2(grow, grow))
		for c in comets:
			var v: Vector2 = (c[1] as Vector2).normalized()
			var side := v.orthogonal()
			for k in range(9, 0, -1):   # the tail: licks of fire, thinner and redder behind
				var w := sin(t * 18.0 + k * 1.3) * k * 0.35
				draw_circle((c[0] * X2 - v * (k * 4.0 + 2.0) + side * w).round(), 6.0 - k * 0.55, TAIL[(k - 1) / 3])
			_spr("comet", 4, int(t * 10.0), c[0] * X2)
		if hurt == 0.0 or int(t * 12.0) % 2 == 0:
			_spr("ship", 3, int(t * 6.0), p * X2 + Vector2(0, sin(t * 4.0) * 1.5), Vector2(22, 16), Vector2.ONE, tilt)
		_paint_fx()
		for k in lives if playing else 0:
			draw_texture(_tex("life"), Vector2(288 - k * 26, 6))
