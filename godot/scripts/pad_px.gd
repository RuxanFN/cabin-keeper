class_name PadPx
extends RefCounted
## A 112x80 pixel canvas like 1.0's pad `<canvas>`: whole-pixel rects, ellipses, rings and lines with alpha blending
## (pRect, pEll, pRing, pLine), drawn to the screen scaled with nearest-neighbour so the art stays crisp.

var img := Image.create(112, 80, false, Image.FORMAT_RGBA8)
var _tex: ImageTexture


func clear() -> void:
	img.fill(Color(0, 0, 0, 0))


func _px(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= 112 or y >= 80:
		return
	if c.a >= 1.0:
		img.set_pixel(x, y, c)
		return
	var d := img.get_pixel(x, y)
	var a := c.a + d.a * (1.0 - c.a)
	img.set_pixel(x, y, Color((c.r * c.a + d.r * d.a * (1.0 - c.a)) / a, (c.g * c.a + d.g * d.a * (1.0 - c.a)) / a, (c.b * c.a + d.b * d.a * (1.0 - c.a)) / a, a))


func rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	var x0 := roundi(x)
	var y0 := roundi(y)
	for j in roundi(h):
		for i in roundi(w):
			_px(x0 + i, y0 + j, c)


func ell(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(floori(cy - ry), int(cy + ry) + 1):
		var k := 1.0 - pow((y + 0.5 - cy) / ry, 2.0)
		if k <= 0.0:
			continue
		var hw := rx * sqrt(k)
		for x in range(roundi(cx - hw), roundi(cx + hw)):
			_px(x, y, c)


func ring(cx: float, cy: float, r0: float, r1: float, c: Color) -> void:
	for y in range(floori(cy - r1), int(cy + r1) + 1):
		for x in range(floori(cx - r1), int(cx + r1) + 1):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			if d >= r0 and d <= r1:
				_px(x, y, c)


func line(x0: float, y0: float, x1: float, y1: float, c: Color, w := 1) -> void:
	var n := int(maxf(maxf(absf(x1 - x0), absf(y1 - y0)), 1.0))
	for i in n + 1:
		var t := float(i) / n
		rect(x0 + (x1 - x0) * t - (w - 1) / 2.0, y0 + (y1 - y0) * t - (w - 1) / 2.0, w, w, c)


## 1.0 `drawImage(pxCanvas(name), x, y, w, h)` with an optional mirror, from `assets/px/<name>.png`.
func sprite(name: String, x: int, y: int, w: int, h: int, flip := false) -> void:
	var src: Image = (load("res://assets/px/%s.png" % name) as Texture2D).get_image()
	src.convert(Image.FORMAT_RGBA8)
	for j in h:
		for i in w:
			_px(x + (w - 1 - i if flip else i), y + j, src.get_pixel(i * src.get_width() / w, j * src.get_height() / h))


## `padOpen`'s card: a soft dark panel, a cream pixel border, nipped corners.
func card() -> void:
	var dark := Color(0.102, 0.067, 0.051, 0.8)
	rect(1, 0, 110, 80, dark)
	rect(0, 1, 112, 78, dark)
	var rim := Color(1, 0.941, 0.847, 0.3)
	rect(2, 0, 108, 1, rim)
	rect(2, 79, 108, 1, rim)
	rect(0, 2, 1, 76, rim)
	rect(111, 2, 1, 76, rim)
	for p in [Vector2(1, 1), Vector2(110, 1), Vector2(1, 78), Vector2(110, 78)]:
		rect(p.x, p.y, 1, 1, rim)


func draw(ci: CanvasItem, o: Vector2, k: float) -> void:
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
	else:
		_tex.update(img.duplicate())   # a copy: the render thread reads it while this one is painted on
	ci.draw_texture_rect(_tex, Rect2(o, Vector2(112, 80) * k), false)
