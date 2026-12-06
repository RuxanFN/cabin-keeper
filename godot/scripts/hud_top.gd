class_name HudTop
extends VBoxContainer
## The top-left block of 1.0's HUD (`.hud .clock`): moon + "Night N · 10:00 PM", the weather line with its five snow dots, the
## coin count, then the survival warning icons (`#chores`). CSS: `.clock` left/top 16; `.t` Silkscreen 20 (ls .02em, gap 8, em #FFC98A);
## `.s` Nunito 700 12 #F3E3CC, margin-top 6, padding-left 26; `.snowdots i` 6px, gap 3; `.s.coins` #FFE3A3, 20px coin, gap 6; `.chores` margin-top 12 + 2.

const SNOW_ON := Color("#DDEBFA")
const SNOW_OFF := Color(1, 0.965, 0.91, 0.28)
const EMBER_LIGHT := Color("#FFC98A")
const COIN_TEXT := Color("#FFE3A3")
const WORDS := ["Light snow", "Steady snow", "Heavy snow", "Blowing snow", "Blizzard"]

var _night: Label
var _time: Label
var _weather_icon: TextureRect
var _weather: Label
var _dots: Dots
var _coins: Label
var _guests_row: Control
var _guests: Label
var _kind := ""


## 1.0 `word(v, words)`.
static func word(v: float, words: Array) -> String:
	return words[mini(words.size() - 1, int(floor(v / (100.0 / words.size()))))]


## 1.0 `weatherKind(event, storm)`: which w_*.png.
static func weather_kind(event: String, st: float) -> String:
	match event:
		"blizzard", "coldsnap", "fog", "late", "solstice":
			return event
		"calm", "clear":
			return "clear"
		"drift", "wind":
			return "drift"
	return "light" if st < 0.4 else ("blizzard" if st > 0.75 else "snow")


class Dots extends Control:
	var on := 0
	func _init() -> void:
		custom_minimum_size = Vector2(5 * 6 + 4 * 3, 6)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in 5:
			var c := Vector2(3 + i * 9, 3)
			draw_circle(c + Vector2(0, 1), 3.0, Color(0, 0, 0, 0.35))   # box-shadow 0 1px 2px rgba(0,0,0,.5)
			draw_circle(c, 3.0, SNOW_ON if i < on else SNOW_OFF)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(16, 16)
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# .t
	var t := HBoxContainer.new()
	t.add_theme_constant_override("separation", 8)
	add_child(t)
	var moon := TextureRect.new()
	moon.texture = load("res://assets/ui/moon.svg")
	moon.custom_minimum_size = Vector2(18, 18)
	moon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	moon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	moon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.add_child(moon)
	var tt := HBoxContainer.new()
	tt.add_theme_constant_override("separation", 0)
	t.add_child(tt)
	_night = UiStyle.label(UiStyle.PIXEL, 20, Color("#FFF6E8"), 0.02, HORIZONTAL_ALIGNMENT_LEFT)
	_time = UiStyle.label(UiStyle.PIXEL, 20, EMBER_LIGHT, 0.02, HORIZONTAL_ALIGNMENT_LEFT)
	tt.add_child(_night)
	tt.add_child(_time)
	# .s weather
	var s := _row()
	var w := HBoxContainer.new()
	w.add_theme_constant_override("separation", 6)
	s.add_child(w)
	_weather_icon = _icon(22)
	w.add_child(_weather_icon)
	_weather = UiStyle.label(UiStyle.UI_700, 12, UiStyle.CREAM_2, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	w.add_child(_weather)
	_dots = Dots.new()
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_child(_dots)
	# .s.coins
	var c := _row()
	var coin := _icon(20)
	coin.texture = load("res://assets/px/coin.png")
	c.add_child(coin)
	_coins = UiStyle.label(UiStyle.UI_700, 12, COIN_TEXT, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	c.add_child(_coins)
	# 2.0 (Christian): how many of tonight's guests are still to come, under the coins, same style
	var gr := _row()
	var gi := _icon(20)
	gi.texture = load("res://assets/px/house.png")
	gr.add_child(gi)
	_guests = UiStyle.label(UiStyle.UI_700, 12, Color("F3E3CC"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	gr.add_child(_guests)
	_guests_row = gr.get_parent()
	# #chores
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)
	add_child(ChoreIcons.new())


## A `.s` line: 6px under the one above, 26px in.
func _row() -> HBoxContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_left", 26)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	return h


func _icon(px: int) -> TextureRect:
	var r := TextureRect.new()
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _process(_dt: float) -> void:
	var h := NightClock.clock_text()
	_night.text = "Night %d · " % int(GameState.g.get("night", 1))
	_time.text = h
	var st := Fire.storm()
	var ev: String = GameState.n.get("event", "")
	var kind := weather_kind(ev, st)
	var wd := "Fog" if ev == "fog" else ("Clear and still" if ev in ["calm", "clear"] else word(st * 100.0, WORDS))
	if kind + wd != _kind:
		_kind = kind + wd
		var p := "res://assets/px/w_%s.png" % kind
		_weather_icon.texture = load(p if ResourceLoader.exists(p) else "res://assets/px/w_snow.png")
		_weather.text = wd
	var on := int(ceil(st * 5.0))
	if on != _dots.on:
		_dots.on = on
		_dots.queue_redraw()
	_coins.text = "%d coins" % int(GameState.g.get("coins", 0))
	var gm := get_tree().get_first_node_in_group("guests_mgr") as Guests
	_guests_row.visible = gm != null and not gm.guests.is_empty()
	if _guests_row.visible:
		var all: int = gm.guests.size()
		var left: int = gm.guests.filter(func(g): return is_instance_valid(g) and (g.state == "none" or g.state == "knocking")).size()
		_guests.text = ("%d of %d guests still to come" % [left, all]) if left > 0 else ("Your guest is in" if all == 1 else "All %d guests are in" % all)
