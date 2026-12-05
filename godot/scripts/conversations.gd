class_name Conversations
extends CanvasLayer
## Conversations with the unique residents (1.0 CONVO: convoStart, convoNext, convoAsk, convoAdvance, updateConvo): subtitles
## along the bottom of the screen instead of a speech bubble, the keeper's replies to pick from (1-3, or W/S then E), the view
## easing round to the speaker for the first moment, and their face following the mood of each line (`Guest.convo_mood`).
## Script steps: "text" (they say it), "(mood) text", {you: "text"} (the keeper says it), {ask: [[reply, [steps]], ...]}
## (a choice: the reply is said, then its steps follow), {do: Callable} (runs when reached; any steps it returns come next).
## While one is on, `GameState.ui_open` stops the keeper and `n.convoOn` freezes the guests' patience. Lives under Guests.

const CPS_THEM := 38.0
const CPS_YOU := 60.0
const CREAM := Color("#FFF6E8")
const GOLD := Color("#F2C14E")

var on := false
var g: Guest = null
var q: Array = []
var cur = null          ## {who, text, mood} being typed
var shown := 0.0
var opts = null         ## the [[reply, steps], ...] being offered
var sel := 0
var ease := 0.0
var _done := Callable()
var _start_frame := -1
var _who: Label
var _line: Label
var _more: Label
var _opts: VBoxContainer
var _hint: Label


func _ready() -> void:
	layer = 2
	visible = false
	name = "Conversations"
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = load("res://ui/theme.tres")
	add_child(root)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	col.custom_minimum_size = Vector2(900, 0)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.offset_left = -450
	col.offset_right = 450
	col.offset_bottom = -48
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 6)
	root.add_child(col)
	_who = _label(16, GOLD)
	_line = _label(22, CREAM)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opts = VBoxContainer.new()
	_opts.add_theme_constant_override("separation", 4)
	_more = _label(14, GOLD)
	_more.text = "E"
	_hint = _label(12, Color(CREAM, 0.7))
	for c in [_who, _line, _opts, _more, _hint]:
		col.add_child(c)


func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	_glow(l)
	return l


## The house look: cream pixel text with a soft dark glow.
static func _glow(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.07, 0.85))
	l.add_theme_constant_override("outline_size", 8)


func start(guest: Guest, script: Array, done := Callable()) -> bool:
	if on or guest == null:
		return false
	on = true
	g = guest
	q = script.duplicate()
	opts = null
	_done = done
	ease = 1.4
	_start_frame = Engine.get_process_frames()
	GameState.ui_open = true
	GameState.n["convoOn"] = true
	g.bubble.hide_all()
	visible = true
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
	shown = 0.0
	if st.who == "them" and st.mood != "":
		g.convo_mood = st.mood
	_who.text = "You" if st.who == "you" else "%s  ·  %s" % [g.data.name, g.data.get("role", "")]
	_who.add_theme_color_override("font_color", CREAM if st.who == "you" else GOLD)
	_clear_opts()
	_hint.text = ""


func _ask(o: Array) -> void:
	opts = o
	sel = 0
	_clear_opts()
	for i in o.size():
		var b := Label.new()
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 18)
		_glow(b)
		_opts.add_child(b)
	_paint_opts()
	_hint.text = "1-%d or W/S, then E" % o.size()


func _clear_opts() -> void:
	for c in _opts.get_children():
		_opts.remove_child(c)
		c.queue_free()


func _paint_opts() -> void:
	for i in _opts.get_child_count():
		var b: Label = _opts.get_child(i)
		b.text = ("> %d  %s <" if i == sel else "%d  %s") % [i + 1, opts[i][0]]
		b.add_theme_color_override("font_color", GOLD if i == sel else CREAM)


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
	elif cur != null and shown < cur.text.length():
		shown = cur.text.length()
	else:
		_next()


func end() -> void:
	if not on:
		return
	on = false
	opts = null
	cur = null
	visible = false
	GameState.ui_open = false
	GameState.n["convoOn"] = false
	if is_instance_valid(g):
		g.convo_mood = ""
	g = null
	var done := _done
	_done = Callable()
	if done.is_valid():
		done.call()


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
	if not is_instance_valid(g) or g.state == "none":   # they left mid-sentence
		q.clear()
		end()
		return
	if cur != null and shown < cur.text.length():
		shown = minf(cur.text.length(), shown + dt * (CPS_YOU if cur.who == "you" else CPS_THEM))
	_line.text = "" if cur == null else (cur.text if opts != null else cur.text.substr(0, int(shown)))
	_more.visible = opts == null and cur != null and shown >= cur.text.length()
	if ease > 0.0:   # the view eases round to their face for the first moment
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
