class_name CozyBake
## The loaf and the pie as they lie in the Dutch oven's pad (CozyCookie.draw_oven), browning with the bake. Painted by their own
## pads' brushes, half size steps of doneness kept.

static var _kept := {}


## `k` "bread" or "pie", baked `b` (0 raw, 0.5 golden, over 1 burnt): a pad-sized picture with it in the middle of the oven.
static func picture(k: String, b: float) -> Image:
	var key := "%s%d" % [k, int(clampf(b, 0.0, 1.4) * 25.0)]
	if not _kept.has(key):
		_kept[key] = _paint(k, int(clampf(b, 0.0, 1.4) * 25.0) / 25.0)
	return _kept[key]


static func _raw(k: String) -> Image:
	if _kept.has(k):
		return _kept[k]
	var im: Image
	if k == "bread":
		var p := CozyBread.new(true)
		im = p.layer(func() -> void:
			p._loaf(false)
			for s in CozyBread.SLASH:
				for i in 60:
					var q: Vector2 = (s[0] as Vector2).lerp(s[1], i / 59.0)
					var w := 3.0 * sin(PI * (i + 1) / 61.0) + 0.6
					for x in range(int(q.x - w), int(q.x + w) + 1):
						p.px(x, int(q.y), CozyBread.DOUGH[2] if x <= int(q.x - w) else CozyBread.DOUGH[5]))
	else:
		var p := CozyPie.new()
		im = p.layer(func() -> void: p.whole())
	var box := im.get_used_rect()
	_kept[k] = im.get_region(box)
	return _kept[k]


static func _paint(k: String, b: float) -> Image:
	var raw := _raw(k)
	var size := Vector2(112, 58) if k == "bread" else Vector2(76, 62)
	var im: Image = raw.duplicate()
	im.resize(int(size.x), int(size.y), Image.INTERPOLATE_NEAREST)
	var tint := CozyTreat.browned(b * 1.05)
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			if c.a < 0.5:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
			elif c.r > c.b * 1.12 and c.g > 0.42 and c.s < 0.62:   # crust; the berries only darken when it burns
				var lit := c.v / 0.95
				var hold := 0.28 if k == "bread" and c.v > 0.97 else 0.0   # the cut stays paler
				im.set_pixel(x, y, Color(tint.r * lit, tint.g * lit, tint.b * lit).lerp(c, hold))
			elif b > 0.8:
				im.set_pixel(x, y, c.darkened((b - 0.8) * 0.9))
	var out := Image.create(CozyPad.W, CozyPad.H, false, Image.FORMAT_RGBA8)
	out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(100 - im.get_width() / 2, 85 - im.get_height() / 2))
	return out
