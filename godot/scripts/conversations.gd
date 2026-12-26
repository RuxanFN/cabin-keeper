class_name Conversations
extends CanvasLayer
## Conversations with the unique residents (1.0 CONVO: convoStart, convoNext, convoAsk, convoAdvance, updateConvo): plain
## words along the bottom of the screen with the speaker's name over them (subtitle.gd), no page or box; the keeper's replies to pick from (1-3, or W/S then E), the view
## easing round to the speaker for the first moment, and their face following the mood of each line (`Guest.convo_mood`).
## Script steps: "text" (they say it), "(mood) text", {you: "text"} (the keeper says it), {ask: [[reply, [steps]], ...]}
## (a choice: the reply is said, then its steps follow), {do: Callable} (runs when reached; any steps it returns come next).
## While one is on, `GameState.ui_open` stops the keeper and `n.convoOn` freezes the guests' patience. Lives under Guests.

const CPS_THEM := 38.0
const CPS_YOU := 60.0
const PATIENCE := 4.0  ## s a finished line waits before a small hint says how to go on

var on := false
var g: Guest = null
var _says := {}         ## the babble of whoever has the line (TalkType.voice)
var voice := {}         ## {name, role}: a speaker who is not a guest (Ada's note), 1.0 say(who, lines)
var q: Array = []
var cur = null          ## {who, text, mood} being typed
var shown: float:       ## letters of it typed so far
	get: return _sub.shown
var opts = null         ## the [[reply, steps], ...] being offered
var sel := 0
var ease := 0.0
var _done := Callable()
var _start_frame := -1
var _sub: Subtitle      ## who and what; the replies and the hint stand under it
var _more: Label
var _opts: VBoxContainer
var _waited := 0.0
var _tw: Tween


func _ready() -> void:
	layer = 2
	visible = false
	name = "Conversations"
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = PixelUi.theme()
	add_child(root)
	_sub = Subtitle.new()
	root.add_child(_sub)
	_opts = PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 1) as VBoxContainer
	_opts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.add_child(_opts)
	_more = PixelUi.label("CLICK OR E", "PxSubName", HORIZONTAL_ALIGNMENT_CENTER)
	_sub.add_child(_more)


## A modal line or two from someone who is not in the room (1.0 `say(ADA, lines)`).
func start_voice(name: String, role: String, script: Array, done := Callable()) -> bool:
	if on:
		return false
	on = true
	g = null
	voice = {"name": name, "role": role}
	q = script.duplicate()
	opts = null
	_done = done
	ease = 0.0
	_start_frame = Engine.get_process_frames()
	GameState.ui_open = true
	GameState.n["convoOn"] = true
	visible = true
	_slide(10.0, 0.0, 0.0, 1.0, 0.3)
	_next()
	return true


func start(guest: Guest, script: Array, done := Callable()) -> bool:
	if on or guest == null:
		return false
	on = true
	g = guest
	voice = {}
	q = script.duplicate()
	opts = null
	_done = done
	ease = 1.4
	_start_frame = Engine.get_process_frames()
	GameState.ui_open = true
	GameState.n["convoOn"] = true
	g.bubble.hide_all()
	visible = true
	_slide(10.0, 0.0, 0.0, 1.0, 0.3)   # 1.0 cvIn
	_next()
	return true


static func parse(s) -> Dictionary:
	if s is String:
		var m := RegEx.create_from_string("^\\((\\w+)\\)\\s*").search(s)
		return {"who": "them", "text": s.substr(m.get_end()) if m else s, "mood": m.get_string(1) if m else ""}
	if s is Dictionary:
		if s.has("you"):
			return {"who": "you", "text": s.you}
		if s.has("ask"):
			return {"who": "ask", "ask": s.ask}
		if s.has("do"):
			return {"who": "do", "fn": s.do}
	return {"who": "them", "text": "", "mood": ""}


func _next() -> void:
	if q.is_empty():
		end()
		return
	var st := parse(q.pop_front())
	if st.who == "ask":
		_ask(st.ask)
		return
	if st.who == "do":
		var more = st.fn.call()
		if more is Array and not more.is_empty():
			q = more + q
		_next()
		return
	cur = st
	if st.who == "them" and st.mood != "" and g != null:
		g.convo_mood = st.mood
	var you: bool = st.who == "you"
	_sub.say("You" if you else String(g.data.name if g != null else voice.name), st.text, "" if you else String(g.data.get("role", "") if g != null else voice.role), you)
	_says = TalkType.yours() if you else (TalkType.voice(String(g.data.name), g.data) if g != null else TalkType.voice(voice.name, voice))
	_clear_opts()
	_waited = 0.0
	_more.visible = true


func _ask(o: Array) -> void:
	opts = o
	sel = 0
	_clear_opts()
	for i in o.size():
		var txt := PixelUi.label("%d.  %s" % [i + 1, o[i][0]], "PxSubReply", HORIZONTAL_ALIGNMENT_CENTER)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_opts.add_child(txt)
	_paint_opts()
	_more.visible = false


func _clear_opts() -> void:
	for c in _opts.get_children():
		_opts.remove_child(c)
		c.queue_free()


## The picked reply is gold, the others cream.
func _paint_opts() -> void:
	for i in _opts.get_child_count():
		(_opts.get_child(i) as Label).theme_type_variation = "PxSubReplyOn" if i == sel else "PxSubReply"


func select(i: int) -> void:
	if opts == null:
		return
	sel = posmod(i, opts.size())
	_paint_opts()


func choose(i: int) -> void:
	if opts == null or i < 0 or i >= opts.size():
		return
	var o: Array = opts[i]
	opts = null
	q = [{"you": o[0]}] + (o[1] if o.size() > 1 else []) + q
	_next()


## E, Space or a click: finish the line being typed, pick the reply, or go on.
func advance() -> void:
	if not on:
		return
	if opts != null:
		choose(sel)
	elif cur != null and not _sub.typed():
		_sub.shown = cur.text.length()
	else:
		_next()


func end() -> void:
	if not on:
		return
	on = false
	opts = null
	cur = null
	_slide(0.0, 8.0, 1.0, 0.0, 0.26, true)   # 1.0 cvOut
	GameState.ui_open = false
	GameState.n["convoOn"] = false
	if is_instance_valid(g):
		g.convo_mood = ""
	g = null
	voice = {}
	var done := _done
	_done = Callable()
	if done.is_valid():
		done.call()


## 1.0's cvIn / cvOut: a fade with a short slide, in whole art pixels.
func _slide(from_y: float, to_y: float, from_a: float, to_a: float, secs: float, hide := false) -> void:
	if _tw:
		_tw.kill()
	_sub.modulate.a = from_a
	_set_y(from_y)
	_tw = create_tween().set_parallel()
	_tw.tween_property(_sub, "modulate:a", to_a, secs)
	_tw.tween_method(_set_y, from_y, to_y, secs)
	if hide:
		_tw.chain().tween_callback(func(): if not on: visible = false)


func _set_y(dy: float) -> void:
	_sub.dy = dy / 2.0   # 1.0's slide was in screen pixels at 720p, two to an art pixel
	_sub.place()


func _unhandled_input(e: InputEvent) -> void:
	if not on or Engine.get_process_frames() == _start_frame:
		return
	var key := e as InputEventKey
	if key and key.pressed and not key.echo:
		var k := key.physical_keycode
		if opts != null and k >= KEY_1 and k <= KEY_9 and k - KEY_1 < opts.size():
			select(k - KEY_1)
			choose(k - KEY_1)
		elif opts != null and (k == KEY_W or k == KEY_UP):
			select(sel - 1)
		elif opts != null and (k == KEY_S or k == KEY_DOWN):
			select(sel + 1)
		elif e.is_action_pressed("interact") or k == KEY_SPACE or k == KEY_ENTER:
			advance()
		else:
			return
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		advance()
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not on:
		return
	if voice.is_empty() and (not is_instance_valid(g) or g.state == "none"):   # they left mid-sentence
		q.clear()
		end()
		return
	if cur != null:
		_sub.type(dt, CPS_YOU if cur.who == "you" else CPS_THEM, _says)
		_waited = _waited + dt if _sub.typed() else 0.0
	_more.modulate.a = clampf((_waited - PATIENCE) * 2.0, 0.0, 1.0) if opts == null else 0.0   # it keeps its room
	if ease > 0.0 and g != null:   # the view eases round to their face for the first moment
		ease -= dt
		var p = g.mgr.player()
		if p and g.head:
			var hp := g.head.global_position
			var cam: Camera3D = p.cam
			var d := hp - cam.global_position
			var yaw := atan2(-d.x, -d.z)
			var pitch := clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.9, 0.6)
			var k := 1.0 - pow(0.04, dt)
			p.rotation.y += angle_difference(p.rotation.y, yaw) * k
			cam.rotation.x += (pitch - cam.rotation.x) * k
