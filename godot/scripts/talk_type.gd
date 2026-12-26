class_name TalkType
## How everybody's words type out, and the babble under them (Kevin, 2026-12-25: like Animal Crossing's): a short spoken syllable for
## the letter being typed, high and quick, with a rest after each sentence and a shorter one after a comma, as people talk.
## Everybody has their own voice, recorded with Codex's Sound generator (tools/pad_sounds/cast.py, voices.py). Used by Conversations,
## GuestBubble, Visitors.Say and TownIdle.say. What is written *between stars* is done, not said: no sound.

const STOP := 0.45     ## seconds after . ! ? before the next sentence
const COMMA := 0.2     ## after , ; :
const TITLES := ["Mr.", "Mrs.", "Ms.", "Dr.", "St."]   ## a full stop that does not end a sentence
const GAP := 75          ## ms between one speaker's syllables at the least: "you" types too fast to say it all
const TALKERS := 2       ## how many over-the-head talkers are heard at once: the nearest
const FAR := 14.0        ## m from the view: beyond it a bubble is silent
const HUSH := ["shy", "quiet", "sleepy", "tired", "dreamy"]   ## these talk softer
## Everybody has a voice of their own, theirs alone (Kevin, 2026-12-25): name -> [file, how fast it plays, "m" or "f"]. Who has which,
## and why it fits: tools/pad_sounds/cast.py.
static var _people := {}
static var _said := {}   ## who -> [ms of their last syllable, m from the view]


## `shown` letters of `text`, `dt` seconds later. `at`: where the speaker is (null: in your ear, the conversation page). `who`: their `voice`; none is silent.
static func step(text: String, shown: float, dt: float, cps: float, at = null, who := {}) -> float:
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
			syllable(text, i, at, who)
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


## The voice of `name`, from a guest's `data` if there is any. A walker in town has no name: the body they wear is who they are.
static func voice(name: String, data := {}) -> Dictionary:
	if _people.is_empty():
		_people = JSON.parse_string(FileAccess.get_file_as_string(Sfx.VOICES + "index.json"))
	var who := name if name != "" else String(data.get("look", {}).get("tripo", ""))
	if data.get("role", "") == "Sledding" and _people.has("kid " + name):   # a child with a grown-up's name
		who = "kid " + name
	var known := _people.has(who)
	var p: Array = _people[who] if known else _people.values()[absi(hash(who)) % _people.size()]
	return {"name": name if name != "" else who, "file": p[0], "pitch": float(p[1]), "sex": p[2], "vol": 0.7 if data.get("trait", "") in HUSH else 1.0, "known": known}


## The keeper's own words: the grandson's or the granddaughter's, under everybody else's.
static func yours() -> Dictionary:
	return voice("You m" if GameState.g.get("keeper", "f") == "m" else "You f").merged({"vol": 0.5}, true)


## The syllable for letter `i`. It rises over the last word of a question, sinks a little at a full stop and lifts for a shout.
static func syllable(text: String, i: int, at, who: Dictionary) -> void:
	if who.is_empty() or text.substr(0, i).count("*") % 2 == 1:
		return
	var now := Time.get_ticks_msec()
	if now - int(_said.get(who.name, [-GAP, 0.0])[0]) < GAP:
		return
	var d := 0.0
	if at is Vector3:
		var cam: Camera3D = (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
		d = cam.global_position.distance_to(at) if cam else 0.0
		if d > FAR or GameState.n.get("convoOn", false):
			return
		var nearer := 0
		for k in _said:
			nearer += int(k != who.name and now - int(_said[k][0]) < 400 and float(_said[k][1]) <= d)
		if nearer >= TALKERS:
			return
	_said[who.name] = [now, d]
	var c := text[i].to_lower()
	if c < "a" or c > "z":
		c = "aeiou"[text.unicode_at(i) % 5]   # a digit, or a letter with an accent
	var end := i
	while end < text.length() - 1 and not text[end] in ".!?…":
		end += 1
	var k := clampf(1.0 - (end - i) / 9.0, 0.0, 1.0)
	var bend: float = 1.0 + (0.16 * k if text[end] == "?" else (0.05 if text[end] == "!" else -0.06 * k))
	Sfx.say(String(who.file), c.unicode_at(0) - 97, at, float(who.vol) * randf_range(0.85, 1.0) * (1.1 if text[end] == "!" else 1.0), float(who.pitch) * bend)


## A short line said at once over someone's head (a hello in the street): its syllables, one after another.
static func aloud(n: Node3D, text: String, who: Dictionary) -> void:
	var beat := 0
	for i in text.length():
		if taps(text, i):
			n.get_tree().create_timer(beat * 0.09).timeout.connect(func():
				if is_instance_valid(n) and n.is_inside_tree():
					syllable(text, i, n.global_position + Vector3.UP * 1.6, who))
			beat += 1


## A syllable sounds on the first letter of a word and every third after it.
static func taps(text: String, i: int) -> bool:
	if text[i].to_upper() == text[i].to_lower() and not text[i].is_valid_int():
		return false
	return (i - text.rfind(" ", i) - 1) % 3 == 0
