class_name HudTop
extends Control
## Top left: the time in big letters, and under it the night, the weather's picture and five flakes for how hard it snows. Drawn straight on
## the scene (ui/pixel_hud.gd). The purse and the guests are at the other corner (hud_purse.gd).

const FLAKE_OFF := Color("#8D7F86")

var _sig := ""
var _clock := ""
var _night := ""
var _kind := "snow"
var _on := 0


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


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	var k := PixelUi.px()
	var st := Fire.storm()
	_clock = NightClock.clock_text()
	_on = int(ceil(st * 5.0))
	var night := int(GameState.g.get("night", 1))
	var kind := weather_kind(GameState.n.get("event", ""), st)
	var sig := "%s|%d|%s|%d|%d" % [_clock, night, kind, _on, k]
	if sig == _sig:   # measuring the words again every frame cost a quarter of a millisecond
		return
	_sig = sig
	_night = "Night %d" % night
	_kind = kind if ResourceLoader.exists("res://assets/px/w_%s.png" % kind) else "snow"
	position = Vector2(PixelHud.MARGIN, PixelHud.MARGIN) * k
	size = Vector2(maxi(PixelUi.width(_clock) * 2, PixelHud.wide(_night) + 72), 36) * k
	queue_redraw()


func _draw() -> void:
	PixelHud.big(self, Vector2.ZERO, _clock)
	var x := PixelHud.say(self, Vector2(0, 24), _night, PixelUi.GOLD_HI) + 9
	PixelHud.put(self, "w_" + _kind, Vector2(x + 9, 26))
	var k := PixelUi.px()
	for i in 5:
		var at := Vector2(x + 26 + i * 8, 25)
		var c := PixelUi.CREAM_HI if i < _on else FLAKE_OFF
		draw_rect(Rect2((at + Vector2(2, 0)) * k, Vector2(1, 5) * k), c)
		draw_rect(Rect2((at + Vector2(0, 2)) * k, Vector2(5, 1) * k), c)
		if i < _on:
			draw_rect(Rect2((at + Vector2(1, 1)) * k, Vector2(3, 3) * k), c)
