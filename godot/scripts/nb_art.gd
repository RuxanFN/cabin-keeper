class_name NbArt
extends Control
## The little pieces of art on the notebook that are not pages: a tab (a card divider: its paper colour, a little grain, a
## crease where it tucks into the pages, and its name in ink: 1.0 nbDrawTab) and the label on the cover (nbDrawLabel).

var kind := "tab"
var text := ""
var base := Color.WHITE
var _shade: GradientTexture2D   ## held, or it is freed before the tab is rendered


func _init(k := "tab", t := "", col := Color.WHITE) -> void:
	kind = k
	text = t
	base = col
	size = Vector2(112, 100) if k == "tab" else Vector2(256, 128)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	var f := NbInk.font(true)
	if kind == "label":
		draw_rect(Rect2(0, 0, w, h), Color("EFE2C4"))
		draw_rect(Rect2(9, 9, 238, 110), Color(91 / 255.0, 58 / 255.0, 39 / 255.0, 0.55), false, 3.0)
		draw_string(f, Vector2(0, 54 + 12), "Cabin Log", HORIZONTAL_ALIGNMENT_CENTER, w, 34, NbInk.BROWN)
		draw_string(NbInk.font(false), Vector2(0, 92 + 7), "the keeper", HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(91 / 255.0, 58 / 255.0, 39 / 255.0, 0.8))
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = text.length() * 7
	draw_rect(Rect2(0, 0, w, h), base)
	for i in 420:
		var k := Color(60 / 255.0, 40 / 255.0, 20 / 255.0) if rr.randf() < 0.5 else Color(1, 0.98, 0.92)
		k.a = 0.04 + rr.randf() * 0.07
		draw_rect(Rect2(rr.randf() * w, rr.randf() * h, 2, 2), k)
	var g := Gradient.new()   # lighter along the top edge, shaded where it goes in behind the pages
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.72, 1.0])
	g.colors = PackedColorArray([Color(1, 0.97, 0.9, 0.28), Color(1, 0.97, 0.9, 0.0), Color(0.27, 0.16, 0.08, 0.0), Color(0.27, 0.16, 0.08, 0.32)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	_shade = gt
	draw_texture_rect(gt, Rect2(0, 0, w, h), false)
	draw_line(Vector2(0, h * 0.8), Vector2(w, h * 0.8), Color(0.27, 0.16, 0.08, 0.28), 2.0)   # the crease
	var fs := 28
	while NbInk.tw(text, fs, true) > w - 10 and fs > 14:
		fs -= 1
	draw_string(f, Vector2(0, h * 0.42 + fs * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(40 / 255.0, 26 / 255.0, 18 / 255.0, 0.92))
