class_name FairHud
extends CanvasLayer
## What shows on the screen on a ride, at the water game and in a balloon, in place of the keeper's HUD: the keys that count just now,
## a line in large letters at the top (the game's score and clock), and the card at the end of a round.

var _root: Control
var _air: Control   ## the keys, straight on the scene under a dark edge (PixelHud.rimmed)
var _keys: HBoxContainer
var _top: Control
var _tex: Texture2D
var _line := ""
var _want: Array = []
var _k := Vector2i.ZERO
var _black: ColorRect
var _card: PanelContainer
var _on := false


func _ready() -> void:
	layer = 2
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = PixelUi.theme()
	_root.visible = false
	add_child(_root)
	_top = Control.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(func(): if _tex: _top.draw_texture(_tex, Vector2.ZERO))
	_root.add_child(_top)
	_keys = PixelHud.row(9)
	_air = Control.new()
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.theme = _root.theme
	PixelHud.rimmed(self).add_child(_air)
	_air.add_child(_keys)


## `keys`: [["E", "get off"], ...].
func open(keys: Array) -> void:
	_on = true
	_want = keys
	_k = Vector2i.ZERO
	line("")
	get_tree().set_group("hud", "sledding", true)


func close() -> void:
	_on = false
	drop_card()
	get_tree().set_group("hud", "sledding", false)


func _exit_tree() -> void:
	if _on:
		get_tree().set_group("hud", "sledding", false)


func line(t: String) -> void:
	if t == _line:
		return
	_line = t
	_tex = PixelUi.big_letters(t, PixelUi.GOLD_HI, PixelUi.CREAM_HI, PixelUi.OUTLINE) if t != "" else null
	_top.queue_redraw()


func blinking() -> bool:
	return _black != null


## Black for a moment while `then` moves you.
func blink(then: Callable) -> void:
	if _black:
		return
	_black = ColorRect.new()
	_black.color = Color(0.03, 0.03, 0.06, 0.0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.2)
	tw.tween_callback(then)
	tw.tween_interval(0.12)
	tw.tween_property(_black, "color:a", 0.0, 0.35)
	tw.tween_callback(func():
		_black.queue_free()
		_black = null)


## The card after a round: a signboard, lines on paper, the keys under them.
func card(title: String, lines: Array, keys: Array) -> void:
	drop_card()
	_card = PixelUi.panel(title)
	_root.add_child(_card)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(150, 0), 6) as VBoxContainer
	_card.add_child(col)
	for l: String in lines:
		col.add_child(PixelUi.label(l, "PxBody", HORIZONTAL_ALIGNMENT_CENTER))
	var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 12) as HBoxContainer
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for k in keys:
		var pair := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
		pair.add_child(PixelUi.key(k[0]))
		pair.add_child(PixelUi.label(k[1], "PxText"))
		row.add_child(pair)


func drop_card() -> void:
	if _card:
		_card.queue_free()
		_card = null


func has_card() -> bool:
	return _card != null


func _process(_dt: float) -> void:
	_root.visible = _on and not GameState.ui_open
	_air.visible = _root.visible
	if not _root.visible:
		return
	var p := PixelUi.px()
	PixelHud.fill(_root)
	PixelHud.fill(_air)
	var vp := (PixelHud.area(_root) / p).floor()
	if _k != PixelHud.sizes():
		_k = PixelHud.sizes()
		var t := _line
		_line = ""
		line(t)
		for c in _keys.get_children():
			_keys.remove_child(c)
			c.queue_free()
		_keys.add_theme_constant_override("separation", 9 * p)
		for k in _want:
			var pair := PixelHud.row(3)
			for one in String(k[0]).split(" "):
				pair.add_child(PixelHud.key(one))
			pair.add_child(PixelHud.text(k[1]))
			_keys.add_child(pair)
	_keys.visible = _card == null
	_keys.reset_size()
	_keys.position = Vector2(roundf((vp.x - _keys.size.x / p) / 2.0), vp.y - _keys.size.y / p - 10) * p
	if _tex:
		_top.size = _tex.get_size()
		_top.position = Vector2(roundf((vp.x - _tex.get_width() / float(p)) / 2.0), 10) * p
	if _card:
		_card.reset_size()
		_card.position = Vector2(roundf((vp.x - _card.size.x / p) / 2.0), roundf((vp.y - _card.size.y / p) * 0.42)) * p
