class_name HudKeys
extends HBoxContainer
## The key caps top right: "J notebook", "M map", "B shop", "H hide UI", or the car's set.

const CAR := [["E", "get out"], ["V", "view"], ["Q", "wipers"], ["F", "headlights"], ["Z C", "signal"], ["RMB", "wipe glass"], ["H", "horn"], ["R", "radio"], ["L", "cabin lamp"]]   ## in the car, first person: the only UI
const CAR_CHASE := [["E", "get out"], ["V", "view"], ["Q", "wipers"], ["F", "headlights"], ["H", "horn"], ["R", "radio"]]   ## the chase view: shorter, so it clears the clock at the top left

var _pairs: Array
var _k := Vector2i.ZERO
var _hidden := false
var _map := false     ## the keeper has the town map


func _init(pairs: Array = []) -> void:
	_pairs = pairs
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build()
	PixelHud.backing(self)


func _build() -> void:
	_k = PixelHud.sizes()
	_map = GameState.g.hasMap
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_theme_constant_override("separation", 5 * PixelUi.px())
	var home := _pairs.is_empty()
	for pr in ([["J", "notebook"]] + ([["M", "map"]] if _map else []) + [["B", "shop"], ["P", "photo"], ["H", "show UI" if _hidden else "hide UI"]] if home else _pairs):
		var pair := PixelHud.row(2)
		add_child(pair)
		pair.add_child(PixelHud.key(pr[0]))
		pair.add_child(PixelHud.text(pr[1]))
	modulate.a = 0.8 if home and _hidden else (0.85 if home else 1.0)


func _process(_dt: float) -> void:
	if _k != PixelHud.sizes() or _map != GameState.g.hasMap:
		_build()
	reset_size()
	var p := PixelUi.px()
	position = Vector2(floorf((get_viewport_rect().size.x - size.x) / p) * p - 6 * p, 6 * p)


func set_hidden_ui(off: bool) -> void:
	_hidden = off
	_build()
