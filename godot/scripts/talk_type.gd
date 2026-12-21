class_name TalkType
## How everybody's words type out: a faint typewriter (`talk_*.wav`, tools/bake_talk_sfx.py) under the letters, a rest after
## each sentence and a shorter one after a comma, as people talk. Used by Conversations, GuestBubble and Visitors.Say.

const STOP := 0.45     ## seconds after . ! ? before the next sentence
const COMMA := 0.2     ## after , ; :
const TITLES := ["Mr.", "Mrs.", "Ms.", "Dr.", "St."]   ## a full stop that does not end a sentence


## `shown` letters of `text`, `dt` seconds later. `at`: where the speaker is (null: in your ear, the conversation page).
static func step(text: String, shown: float, dt: float, cps: float, at = null) -> float:
	var was := int(shown)
	while dt > 0.0 and shown < text.length():
		var i := int(shown)
		var per := 1.0 / cps + rest(text, i)
		var left := (i + 1 - shown) * per
		if dt < left:
			shown += dt / per
			break
		dt -= left
		shown = i + 1
	for i in range(was, int(shown)):
		if taps(text, i):
			Sfx.play("talk", at, randf_range(0.75, 1.0), randf_range(0.96, 1.04), "Voice", 2.5)
			break
	return shown


## How long the whole of `text` takes to type.
static func secs(text: String, cps: float) -> float:
	var t := text.length() / cps
	for i in text.length():
		t += rest(text, i)
	return t


## The rest taken at letter `i`: on the space after a stop or a comma (closing quotes and brackets between them don't matter).
static func rest(text: String, i: int) -> float:
	if text[i] != " " or i == 0:
		return 0.0
	var said := text.substr(0, i).rstrip("\"')”’*")
	if said == "":
		return 0.0
	if said[-1] in ".!?…":
		return 0.0 if said.get_slice(" ", said.get_slice_count(" ") - 1) in TITLES else STOP
	return COMMA if said[-1] in ",;:" else 0.0


## A key taps on the first letter of a word and every third after it.
static func taps(text: String, i: int) -> bool:
	if text[i].to_upper() == text[i].to_lower() and not text[i].is_valid_int():
		return false
	return (i - text.rfind(" ", i) - 1) % 3 == 0
