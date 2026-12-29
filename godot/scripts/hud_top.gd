class_name HudTop
extends VBoxContainer
## The top-left block: moon + "Night N · 10:00 PM", the weather with its five snow dots, the coins, tonight's guests,
## all floating over the scene (ui/pixel_hud.gd).

const SNOW_ON := Color("#F7FBFF")
const SNOW_OFF := Color("#7A6258")
const WORDS := ["Light snow", "Steady snow", "Heavy snow", "Blowing snow", "Blizzard"]

var _night: PixelHud.Words
var _time: PixelHud.Words
var _weather_icon: TextureRect
var _weather: PixelHud.Words
var _dots: Dots
var _coins: PixelHud.Words
var _guests_row: Control
var _guests: PixelHud.Words
var _kind := ""
var _purse := -1.0   ## the coins as shown, rolling towards g.coins
var _had := 0        ## g.coins last frame
var _k := Vector2i.ZERO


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
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var p := PixelUi.px()
		for i in 5:   # a flake of 3x3 with its outline
			var x := i * 8 * p
			draw_rect(Rect2(x + 2 * p, 0, 3 * p, 7 * p), PixelHud.DARK)
			draw_rect(Rect2(x, 2 * p, 7 * p, 3 * p), PixelHud.DARK)
			draw_rect(Rect2(x + p, p, 5 * p, 5 * p), PixelHud.DARK)
			var col := HudTop.SNOW_ON if i < on else HudTop.SNOW_OFF
			draw_rect(Rect2(x + 3 * p, p, p, 5 * p), col)
			draw_rect(Rect2(x + p, 3 * p, 5 * p, p), col)
			draw_rect(Rect2(x + 2 * p, 2 * p, 3 * p, 3 * p), col)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build()
	PixelHud.backing(self)


func _build() -> void:
	_k = PixelHud.sizes()
	_kind = ""
	var p := PixelUi.px()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_theme_constant_override("separation", p)
	var t := _row()
	t.add_child(_cell("moon"))
	var tt := PixelHud.row(0)
	t.add_child(tt)
	_night = PixelHud.text("")
	_time = PixelHud.text("", PixelUi.GOLD)
	tt.add_child(_night)
	tt.add_child(_time)
	var w := _row()
	_weather_icon = _cell("w_snow")
	w.add_child(_weather_icon)
	_weather = PixelHud.text("")
	w.add_child(_weather)
	_dots = Dots.new()
	_dots.custom_minimum_size = Vector2(39, 7) * p
	w.add_child(_dots)
	var c := _row()
	c.add_child(_cell("coin"))
	_coins = PixelHud.text("", PixelUi.GOLD_HI)
	c.add_child(_coins)
	# 2.0 (Christian): how many of tonight's guests are still to come, under the coins, same style
	_guests_row = _row()
	_guests_row.add_child(_cell("house"))
	_guests = PixelHud.text("")
	_guests_row.add_child(_guests)


## A row's picture, all as wide as the weather's (21x19, tools/bake_weather_icons.py), so the words start on one line.
func _cell(name: String) -> TextureRect:
	var c := PixelHud.cell(name, 17)
	c.custom_minimum_size.x = 21 * PixelUi.px()
	return c


func _row() -> HBoxContainer:
	var h := PixelHud.row(3)
	add_child(h)
	return h


func _process(dt: float) -> void:
	if _k != PixelHud.sizes():
		_build()
	reset_size()
	position = Vector2(6, 6) * PixelUi.px()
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
		_weather_icon.texture = PixelUi.icon("w_%s" % kind if ResourceLoader.exists(p) else "w_snow")
		_weather.text = wd
	var on := int(ceil(st * 5.0))
	if on != _dots.on:
		_dots.on = on
		_dots.queue_redraw()
	var have := float(GameState.g.get("coins", 0))
	if _purse >= 0.0 and int(have) > _had and (get_parent() as CanvasItem).visible:   # the morning's money has the ledger's own sound
		Sfx.earn(int(have) - _had)
	_had = int(have)
	if _purse < 0.0:
		_purse = have
	elif is_visible_in_tree():   # what was spent in a menu rolls off once the HUD is back
		_purse = move_toward(_purse, have, dt * maxf(30.0, absf(have - _purse) * 5.0))
	_coins.text = "%d coins" % roundi(_purse)
	var gm := get_tree().get_first_node_in_group("guests_mgr") as Guests
	_guests_row.visible = gm != null and not gm.guests.is_empty()
	if _guests_row.visible:
		var all: int = gm.guests.size()
		var left: int = gm.guests.filter(func(g): return is_instance_valid(g) and (g.state == "none" or g.state == "knocking")).size()
		_guests.text = ("%d of %d guests to come" % [left, all]) if left > 0 else ("Your guest is in" if all == 1 else "All %d guests in" % all)
