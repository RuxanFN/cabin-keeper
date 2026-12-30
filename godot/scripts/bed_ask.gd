class_name BedAsk
extends CanvasLayer
## "Call it a night?" (Kevin, 2026-12-29: it must look like a final product): a card with the cabin outside under the moon, the
## night and the time, and two buttons. Say yes and its windows go dark one after the other, then `answered` tells NightFlow.
## The picture is `tools/bake_bed_ask.py`.

signal answered(yes: bool)

const OUT := 0.42        ## s between one side of the cabin going dark and the other
var going := false       ## yes was said, the lamps are going out

var _view: View


func _init() -> void:
	layer = 20
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = PixelUi.theme()
	add_child(root)
	root.add_child(UiStyle.veil())
	var cc := PixelUi.on_grid(CenterContainer.new())
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var card := PixelUi.panel("Call it a night?")
	cc.add_child(card)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 6)
	card.add_child(col)
	_view = View.new()
	PixelUi.fit(_view, Vector2(0, View.H))
	col.add_child(_view)
	col.add_child(PixelUi.label("Night %d, %s" % [int(GameState.g.get("night", 1)), NightClock.clock_text()], "PxText", HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(PixelUi.gap(0))
	var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	var yes := MenuBtn.main("Go to bed")
	yes.pressed.connect(say.bind(true))
	row.add_child(yes)
	var no := MenuBtn.quiet("Not yet")
	no.pressed.connect(say.bind(false))
	row.add_child(no)
	yes.grab_focus.call_deferred()
	root.modulate.a = 0.0
	ready.connect(func(): create_tween().tween_property(root, "modulate:a", 1.0, 0.16))


func say(yes: bool) -> void:
	if going:
		return
	if not yes:
		answered.emit(false)
		return
	going = true
	Sfx.play("ui_press")
	var tw := create_tween()
	for i in 2:
		tw.tween_interval(0.12 if i == 0 else OUT)
		tw.tween_callback(func():
			_view.lit[i] = false
			Sfx.play("lamp_on", null, 0.5, 0.9))
	tw.tween_interval(0.5)
	tw.tween_callback(func(): answered.emit(true))


## The cabin at night, as wide as the buttons under it, with snow coming down and smoke from the chimney: whole art pixels all of it.
class View extends Control:
	const W := 376
	const H := 76
	const CHIMNEY := Vector2i(208, 19)   ## in the picture
	var lit := [true, true]
	var _t := 0.0
	var _px := 0
	var _night: Texture2D
	var _lights: Texture2D

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var k := PixelUi.px()
		if k != _px:
			_px = k
			_night = PixelUi.whole("bed_night")
			_lights = PixelUi.whole("bed_lights")
		var w := mini(floori(size.x / k) - 1, W)   # a button's last column is its shadow
		var left := (W - w) / 2
		_picture(_night, left, w, k)
		for i in 2:
			if lit[i]:
				_picture(_lights, left + W * i, w, k)
		for i in 5:   # smoke: puffs that drift off to the right and thin out
			var age := fposmod(_t * 0.16 + i * 0.2, 1.0)
			var at := CHIMNEY + Vector2i(roundi(age * 13.0 + sin(age * 9.0 + i) * 1.5), -roundi(age * 17.0))
			var d := 2 + roundi(age * 3.0)
			if at.y >= 0:
				draw_rect(Rect2((at.x - left) * k, at.y * k, d * k, maxi(1, d - 1) * k), Color(0.66, 0.73, 0.86, 0.42 * (1.0 - age)))
		for i in 46:   # snow, the near flakes brighter and quicker
			var near := i % 3 == 0
			var y := fposmod(i * 29.7 + _t * (11.0 if near else 6.5), H)
			var x := fposmod(i * 61.3 + sin(_t * 0.7 + i) * 3.0 + _t * 1.5, w - 4) + 2.0
			draw_rect(Rect2(floori(x) * k, floori(y) * k, k, k), Color(0.97, 0.98, 1.0, 0.9 if near else 0.45))

	## `w` art pixels of it from `x`, its corners cut like every page's.
	func _picture(tex: Texture2D, x: int, w: int, k: int) -> void:
		for r: Array in [[0, 1, 2], [1, 1, 1], [2, H - 4, 0], [H - 2, 1, 1], [H - 1, 1, 2]]:   # row, rows, cut
			draw_texture_rect_region(tex, Rect2(r[2] * k, r[0] * k, (w - 2 * r[2]) * k, r[1] * k), Rect2((x + r[2]) * k, r[0] * k, (w - 2 * r[2]) * k, r[1] * k))
