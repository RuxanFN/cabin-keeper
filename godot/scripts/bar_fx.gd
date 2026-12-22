class_name BarFx
extends RefCounted
## What the fire and the cabin are doing, played on their meters an art pixel at a time (hud_bars.gd; the frame is
## PixelHud.log_bar: rim top at row 4, the fill in rows 5-9, its foot at row 11). A state is the meter's word, 0-4:
## Fire: smoke over a dead fire, winking embers, one small flame, flames along the log, a blaze throwing sparks.
## Cabin: long icicles and snowfall, short icicles, a cold draught sliding by, chimney smoke, the log's snow melting.

const ICE := Color("#D3ECFA")
const ICE_LO := Color("#8FC4EA")
const FLAME := [Color("#FFE7A8"), Color("#FFC04E"), Color("#F0882E"), Color("#DB5547"), Color("#DB5547")]


static func state(v: float) -> int:
	return clampi(int(v / 20.0), 0, 4)


static func _px(ci: CanvasItem, x: float, y: float, c: Color, w := 1, h := 1) -> void:
	var p := PixelUi.px()
	ci.draw_rect(Rect2(roundf(x) * p, roundf(y) * p, w * p, h * p), c)


static func _rnd(i: int, k: int) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


## `f` the shown fill 0-1, `icon` the picture's 17x17 cell and `w` the frame's width, in art pixels from the frame's corner.
static func draw(ci: CanvasItem, meter: String, st: int, f: float, w: int, icon: Vector2, t: float) -> void:
	var fill := roundi((w - 10) * f)
	if meter == "fire":
		_fire(ci, st, fill, icon, t)
	elif meter == "cabin":
		_cabin(ci, st, fill, w, icon, t)


static func _fire(ci: CanvasItem, st: int, fill: int, icon: Vector2, t: float) -> void:
	var beat := int(t * 8.0)
	match st:
		0:
			_smoke(ci, icon + Vector2(8, 3), Color("#A9A3A6"), t)
		1:
			for x in range(1, fill - 1, 3):
				var glow := _rnd(x, int(t * 2.5 + x * 0.37))
				if glow > 0.45:
					_px(ci, 5 + x, 6 + int(_rnd(x, 7) * 3.0), FLAME[1] if glow > 0.75 else FLAME[2])
		2:
			_flames(ci, maxi(0, fill - 5), fill, 2.0, 1.5, beat)
		3:
			_flames(ci, 0, fill, 0.5, 3.5, beat)
			_sparks(ci, fill, 2, t)
		4:
			_flames(ci, 0, fill, 2.5, 3.5, beat)
			_sparks(ci, fill, 6, t)


## Tongues of flame on the rim over the fill from `a` to `b`, `low` pixels high and up to `more` higher, pointed as they rise.
static func _flames(ci: CanvasItem, a: int, b: int, low: float, more: float, beat: int) -> void:
	for x in range(a, b):
		var tongue := (x - a) / 5
		var tall := low + more * _rnd(tongue, beat / 2 + tongue)
		var high := roundi(tall * (1.0 - absf((x - a) % 5 - 2.0) / 3.0) + 0.2)
		for y in high:   # gold at the root, red at the tip
			_px(ci, 5 + x, 4 - y, FLAME[y * 4 / high])


static func _sparks(ci: CanvasItem, fill: int, n: int, t: float) -> void:
	for i in n:
		var life := t * 0.9 + i / float(n)
		var k := fmod(life, 1.0)
		var at := _rnd(i, int(life)) * fill
		_px(ci, 5 + at + sin(k * 5.0 + i) * 1.5, 1.0 - k * 9.0, Color(FLAME[1 if k < 0.5 else 2], 1.0 - k * k))


static func _smoke(ci: CanvasItem, at: Vector2, c: Color, t: float) -> void:
	for i in 2:   # slow and faint: it must not pull the eye
		var k := fmod(t * 0.14 + i / 2.0, 1.0)
		_px(ci, at.x + sin(k * 3.0 + i), at.y - k * 7.0, Color(c, 0.55 * (1.0 - k)))


static func _cabin(ci: CanvasItem, st: int, fill: int, w: int, icon: Vector2, t: float) -> void:
	match st:
		0:
			_icicles(ci, w, 5, 2, 5)
			_snowfall(ci, w, 7, t)
			for x in range(0, w - 10, 4):   # frost creeping up the hollow
				_px(ci, 5 + x, 9, ICE)
				if _rnd(x, 3) > 0.4:
					_px(ci, 5 + x + 1, 8, ICE_LO)
				if _rnd(x, int(t * 1.5)) > 0.85:
					_px(ci, 5 + x, 7, Color.WHITE)
		1:
			_icicles(ci, w, 9, 1, 3)
			_snowfall(ci, w, 2, t)
		2:
			var k := fmod(t / 3.2, 1.0) * (w + 24.0) - 12.0
			for i in 12:
				if k - i >= 5.0 and k - i < w - 5.0:
					_px(ci, k - i, 7 if i % 7 < 4 else 6, Color(ICE, 0.85 * (1.0 - i / 12.0)))
		3:
			_smoke(ci, icon + Vector2(12, 1), Color("#F3E3CC"), t)
			var k := fmod(t / 2.8, 1.0) * (fill + 20.0) - 6.0   # a slow gleam along the fill
			for y in 5:
				for i in 2:
					if k + i - y >= 0.0 and k + i - y < fill:
						_px(ci, 5 + k + i - y, 5 + y, Color(1.0, 0.97, 0.85, 0.45))
		4:
			_smoke(ci, icon + Vector2(12, 1), Color("#FFFBF2"), t)
			for i in 4:   # the snow on the log drips, and warmth curls off the wood
				var x: int = [3, 9, w - 11, w - 5][i]
				var k := fmod(t * 0.7 + i * 0.29, 1.0)
				_px(ci, x, 5.0 + maxf(0.0, k - 0.35) * 14.0, Color(ICE_LO, 1.0 if k < 0.85 else 0.5))
			for i in 3:
				var k := fmod(t * 0.45 + i / 3.0, 1.0)
				var x := 14.0 + (w - 32.0) * (i + 0.5) / 3.0
				for y in 3:
					_px(ci, x + roundf(sin((k * 7.0 - y) * 1.6)), 2.0 - k * 5.0 + y, Color("#FFD9A0", 0.8 * (1.0 - k)))


static func _icicles(ci: CanvasItem, w: int, gap: int, short: int, long: int) -> void:
	for at in range(4, w - 5, gap):
		var x := at + int(_rnd(at, 9) * 3.0)   # never evenly spaced
		var n := short + int(_rnd(x, 1) * (long - short + 1))
		for y in n:
			_px(ci, x, 12 + y, Color.WHITE if y == 0 else (ICE if y < n - 1 else ICE_LO))
			if y == 0 and n > 2:
				_px(ci, x + 1, 12, ICE_LO)


static func _snowfall(ci: CanvasItem, w: int, n: int, t: float) -> void:
	for i in n:
		var life := t * (0.35 + 0.15 * _rnd(i, 2)) + _rnd(i, 5)
		var k := fmod(life, 1.0)
		_px(ci, 3 + _rnd(i, int(life)) * (w - 6) + sin(k * 6.0 + i), k * 13.0 - 2.0, Color(1, 1, 1, 1.0 if k < 0.8 else 0.5))
