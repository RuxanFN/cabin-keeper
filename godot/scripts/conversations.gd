class_name Conversations
extends CanvasLayer
## Conversations with the unique residents (1.0 CONVO: convoStart, convoNext, convoAsk, convoAdvance, updateConvo): a paper
## page along the bottom of the screen (ui/pixel_ui.gd), the speaker's name on its board, instead of a speech bubble; the keeper's replies to pick from (1-3, or W/S then E), the view
## easing round to the speaker for the first moment, and their face following the mood of each line (`Guest.convo_mood`).
## Script steps: "text" (they say it), "(mood) text", {you: "text"} (the keeper says it), {ask: [[reply, [steps]], ...]}
## (a choice: the reply is said, then its steps follow), {do: Callable} (runs when reached; any steps it returns come next).
## While one is on, `GameState.ui_open` stops the keeper and `n.convoOn` freezes the guests' patience. Lives under Guests.

const CPS_THEM := 38.0
const CPS_YOU := 60.0
const WIDTH := 300     ## art pixels: the page's column, clear of the HUD's bars and hotbar at Largest text
const BOTTOM := 12     ## art pixels from the bottom edge to the frame

var on := false
var g: Guest = null
var _says := {}         ## the babble of whoever has the line (TalkType.voice)
var voice := {}         ## {name, role}: a speaker who is not a guest (Ada's note), 1.0 say(who, lines)
var q: Array = []
var cur = null          ## {who, text, mood} being typed
var shown := 0.0
var opts = null         ## the [[reply, steps], ...] being offered
var sel := 0
var ease := 0.0
var _done := Callable()
var _start_frame := -1
var _panel: PanelContainer   ## a paper page along the bottom, the speaker's name on its board
var _role: Label
var _line: Label
var _more: Label
var _opts: VBoxContainer
var _hint: Label
var _tw: Tween
var _dy := 0.0


func _ready() -> void:
	layer = 2
	visible = false
	name = "Conversations"
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = PixelUi.theme()
	add_child(root)
	_panel = PixelUi.panel(" ")
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.minimum_size_changed.connect(_place)
	root.add_child(_panel)
	root.resized.connect(_place)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(WIDTH, 0), 2) as VBoxContainer
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)
	_role = PixelUi.label("", "PxHead", HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_role)
	_line = PixelUi.label("", "PxSay", HORIZONTAL_ALIGNMENT_CENTER)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PixelUi.fit(_line, Vector2(0, 24))   # two lines' room, so the page does not jump as the words come
	col.add_child(_line)
	_opts = PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 1) as VBoxContainer
	_opts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_opts)
	var foot := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 9) as HBoxContainer
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more = PixelUi.label("CLICK OR E", "PxHead")
	_hint = PixelUi.label("", "PxHead")
	foot.add_child(_more)
	foot.add_child(_hint)
	col.add_child(foot)


## Centred along the bottom, on the art grid, `_dy` art pixels lower while it slides.
func _place() -> void:
	var k := PixelUi.px()
	var view := _panel.get_parent_control().size
	_panel.size = (_panel.get_combined_minimum_size() / k).ceil() * k   # whole art pixels, so its top edge is on the grid
	_panel.position = Vector2(floorf((view.x - _panel.size.x) * 0.5 / k) * k, view.y - _panel.size.y - roundi(BOTTOM - _dy) * k)


func _say_who(who: String) -> void:
	_panel.set_meta("title", who)
	_panel.accessibility_name = who
	_panel.queue_redraw()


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
	shown = 0.0
	if st.who == "them" and st.mood != "" and g != null:
		g.convo_mood = st.mood
	var you: bool = st.who == "you"
	_say_who("You" if you else String(g.data.name if g != null else voice.name))
	_says = TalkType.yours() if you else (TalkType.voice(String(g.data.name), g.data) if g != null else TalkType.voice(voice.name, voice))
	_role.text = "" if you else String(g.data.get("role", "") if g != null else voice.role).to_upper()
	_role.visible = _role.text != ""
	_line.theme_type_variation = "PxSayYou" if you else "PxSay"
	_clear_opts()
	_hint.text = ""
	_more.visible = true
	_hint.visible = false   # an empty label still takes the row's gap and pushes "CLICK OR E" off centre


func _ask(o: Array) -> void:
	opts = o
	sel = 0
	_clear_opts()
	for i in o.size():   # a key cap with its number, then the reply
		var box := PanelContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(PixelUi.key(str(i + 1)))
		var txt := PixelUi.label(String(o[i][0]), "PxReply")
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(txt)
		box.add_child(row)
		_opts.add_child(box)
	_paint_opts()
	_hint.text = ("1-%d or W/S, then E" % o.size()).to_upper()
	_hint.visible = true
	_more.visible = false   # its faded room would push the reply hint off centre


func _clear_opts() -> void:
	for c in _opts.get_children():
		_opts.remove_child(c)
		c.queue_free()


## The picked reply stands on lit wood in gold letters; the others are ink on the paper.
func _paint_opts() -> void:
	for i in _opts.get_child_count():
		var box: PanelContainer = _opts.get_child(i)
		var on_it := i == sel
		box.theme_type_variation = "PxRowOn" if on_it else "PxRow"
		box.get_child(0).get_child(1).theme_type_variation = "PxReplyOn" if on_it else "PxReply"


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
	_panel.modulate.a = from_a
	_set_y(from_y)
	_tw = create_tween().set_parallel()
	_tw.tween_property(_panel, "modulate:a", to_a, secs)
	_tw.tween_method(_set_y, from_y, to_y, secs)
	if hide:
		_tw.chain().tween_callback(func(): if not on: visible = false)


func _set_y(dy: float) -> void:
	_dy = dy / 2.0   # 1.0's slide was in screen pixels at 720p, two to an art pixel
	_place()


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
	if cur != null and shown < cur.text.length():
		shown = TalkType.step(cur.text, shown, dt, CPS_YOU if cur.who == "you" else CPS_THEM, null, _says)
	_line.text = "" if cur == null else (cur.text if opts != null else cur.text.substr(0, int(shown)))
	_more.modulate.a = 1.0 if opts == null and cur != null and shown >= cur.text.length() else 0.0   # CSS visibility: keeps its room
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
