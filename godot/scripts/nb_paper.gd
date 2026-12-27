class_name NbPaper
extends Control
## The paper itself, drawn once per side: a sketchbook's unruled grey cream, mottling, fibre and speckle, worn toward the
## edges, falling into shadow at the gutter. Sits under the writing in each page's SubViewport.

var side := 0
var _keep: Array = []   ## the gradients of the one draw: freed any sooner, they never reach the page
static var _blob: GradientTexture2D


func _init(s := 0) -> void:
	side = s
	size = Vector2(NbInk.W, NbInk.H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func _radial(inner: Color, outer: Color, from: Vector2, to: Vector2) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([inner, outer])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = from
	t.fill_to = to
	t.width = 64
	t.height = 64
	return t


static func _linear(stops: Array, from: Vector2, to: Vector2) -> GradientTexture2D:   ## stops: [[offset, Color], ...]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s): return s[0]))
	g.colors = PackedColorArray(stops.map(func(s): return s[1]))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = from
	t.fill_to = to
	t.width = 256
	t.height = 4
	return t


func _draw() -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 31 + side
	var full := Rect2(0, 0, NbInk.W, NbInk.H)
	draw_rect(full, Color("E6DFCB"))
	if _blob == null:
		_blob = _radial(Color.WHITE, Color(1, 1, 1, 0), Vector2(0.5, 0.5), Vector2(1.0, 0.5))
	for i in 46:   # soft, uneven mottling, the way old paper takes the light
		var p := Vector2(rr.randf() * NbInk.W, rr.randf() * NbInk.H)
		var r := 60.0 + rr.randf() * 180.0
		var k := Color(0.5, 0.47, 0.36) if rr.randf() < 0.6 else Color(1, 0.99, 0.94)
		k.a = 0.03 + rr.randf() * 0.03
		draw_texture_rect(_blob, Rect2(p - Vector2(r, r), Vector2(r, r) * 2), false, k)
	# the page curving down into the gutter, and a little worn at the outer edge
	var gx := _linear([[0.0, Color(0.2, 0.18, 0.14, 0.62)], [0.04, Color(0.2, 0.18, 0.14, 0.32)], [0.2, Color(0.2, 0.18, 0.14, 0.0)], [1.0, Color(0, 0, 0, 0)]],
		Vector2(0, 0.5) if side == 1 else Vector2(1, 0.5), Vector2(1, 0.5) if side == 1 else Vector2(0, 0.5))
	_keep = [gx]
	draw_texture_rect(gx, full, false)
	var ox := _linear([[0.0, Color(0.38, 0.35, 0.27, 0.2)], [40.0 / NbInk.W, Color(0.38, 0.35, 0.27, 0.0)], [1.0, Color(0, 0, 0, 0)]],
		Vector2(1, 0.5) if side == 1 else Vector2(0, 0.5), Vector2(0, 0.5) if side == 1 else Vector2(1, 0.5))
	_keep.append(ox)
	draw_texture_rect(ox, full, false)
	var v := _radial(Color(0.42, 0.39, 0.29, 0.0), Color(0.42, 0.39, 0.29, 0.22), Vector2(0.5, 0.5), Vector2(1.0, 1.0))   # age at the corners
	_keep.append(v)
	draw_texture_rect(v, full, false)
	for i in 2600:   # fibre and speckle
		var k := Color(120 / 255.0, 95 / 255.0, 60 / 255.0) if rr.randf() < 0.5 else Color(1, 0.98, 0.94)
		k.a = 0.04 + rr.randf() * 0.07
		draw_rect(Rect2(rr.randf() * NbInk.W, rr.randf() * NbInk.H, 1 + rr.randf() * 2, 1 + rr.randf() * 2), k)
	for i in 160:
		var p := Vector2(rr.randf() * NbInk.W, rr.randf() * NbInk.H)
		var a := rr.randf() * PI
		draw_line(p, p + Vector2(cos(a), sin(a)) * (6 + rr.randf() * 18), Color(140 / 255.0, 110 / 255.0, 70 / 255.0, 0.07), 1.0)
	for i in 4:   # a few foxing spots
		draw_circle(Vector2(rr.randf() * NbInk.W, rr.randf() * NbInk.H), 1.5 + rr.randf() * 3.0, Color(150 / 255.0, 100 / 255.0, 50 / 255.0, 0.09))
