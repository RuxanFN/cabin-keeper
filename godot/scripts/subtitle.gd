class_name Subtitle
extends VBoxContainer
## What somebody says, along the bottom of the screen: their name in gold and the words in cream, on the picture itself with only a soft dark
## glow behind them (Christian, 2026-12-25: no box). Conversations and the opening (arrival.gd) use it.

const WIDTH := 330     ## art pixels: the longest line before it wraps
const BOTTOM := 14     ## art pixels from the screen's bottom edge

var who: Label
var line: Label
var text := ""         ## all of it; `line` shows the part typed so far
var shown := 0.0
var dy := 0.0          ## art pixels lower, while it slides


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(self, Vector2(WIDTH, 0), 2)
	who = PixelUi.label("", "PxSubName", HORIZONTAL_ALIGNMENT_CENTER)
	add_child(who)
	line = PixelUi.label("", "PxSub", HORIZONTAL_ALIGNMENT_CENTER)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PixelUi.fit(line, Vector2(0, 24))   # two lines' room, so the name does not jump as the words come
	add_child(line)
	minimum_size_changed.connect(place)


func _ready() -> void:
	get_parent_control().resized.connect(place)
	place()


## Centred along the bottom, on the art grid.
func place() -> void:
	if not is_inside_tree():
		return
	var k := PixelUi.px()
	var view := get_parent_control().size
	size = (get_combined_minimum_size() / k).ceil() * k
	position = Vector2(floorf((view.x - size.x) * 0.5 / k) * k, view.y - size.y - roundi(BOTTOM - dy) * k)


## Somebody new, or a new line. `role`: what they are, after the name; `own`: the keeper's own words.
func say(name_: String, words: String, role := "", own := false) -> void:
	who.text = name_ + (" · " + role if role != "" else "")
	line.theme_type_variation = "PxSubOwn" if own else "PxSub"
	text = words
	shown = 0.0
	line.text = ""


func typed() -> bool:
	return shown >= text.length()


## `voice`: the speaker's babble (TalkType.voice); none is silent.
func type(dt: float, cps: float, voice := {}) -> void:
	if not typed():
		shown = TalkType.step(text, shown, dt, cps, null, voice)
	line.text = text.substr(0, int(shown))
