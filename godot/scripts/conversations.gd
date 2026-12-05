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
## 1.0's `.convo` CSS, in px at the 1280x720 base size: width 820 (content-box, so 900 with the padding), padding 26 40 14,
## bottom max(7vh, 40px).
const WIDTH := 900.0
const PAD := [26.0, 40.0, 14.0]
const BOTTOM := 50.0
const YOU_WHO := Color("#BFD8EC")
const YOU_LINE := Color("#E8F0F8")

var on := false
var g: Guest = null
var voice := {}         ## {name, role}: a speaker who is not a guest (Ada's note), 1.0 say(who, lines)
var q: Array = []
var cur = null          ## {who, text, mood} being typed
var shown := 0.0
var opts = null         ## the [[reply, steps], ...] being offered
var sel := 0
var ease := 0.0
var _done := Callable()
var _start_frame := -1
var _panel: MarginContainer
var _back: TextureRect
var _who: Label
var _role: Label
var _line: Label
var _more: Label
var _opts: VBoxContainer
var _hint: Label
var _tw: Tween
var _opts_gap: Control


func _ready() -> void:
	layer = 2
	visible = false
	name = "Conversations"
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_back = UiStyle.backdrop()   # 1.0 .convo::before, inset -30 -80 -20 round the panel (kept there in _process)
	root.add_child(_back)
	_panel = MarginContainer.new()   # as tall as its text, growing up from 50px over the bottom edge
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -WIDTH / 2.0
	_panel.offset_right = WIDTH / 2.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = -BOTTOM
	_panel.offset_bottom = -BOTTOM
	_panel.add_theme_constant_override("margin_top", PAD[0])
	_panel.add_theme_constant_override("margin_left", PAD[1])
	_panel.add_theme_constant_override("margin_right", PAD[1])
	_panel.add_theme_constant_override("margin_bottom", PAD[2])
	root.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)
	# .cvwho: the name in Silkscreen 17px gold, the role beside it in Nunito 800 12px caps
	var who := HBoxContainer.new()
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_theme_constant_override("separation", 12)
	_who = UiStyle.label(UiStyle.PIXEL, 17, UiStyle.GOLD, 0.08)
	_role = UiStyle.label(UiStyle.UI_800, 12, Color(UiStyle.CREAM_2, 0.8), 0.06)
	who.add_child(_who)
	who.add_child(_role)
	col.add_child(who)
	col.add_child(_gap(8))
	# .cvline: Nunito 800 21px, line-height 1.5, at least 64px tall
	_line = UiStyle.label(UiStyle.UI_800, 21, UiStyle.CREAM)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_constant_override("line_spacing", 3)
	_line.custom_minimum_size.y = 64
	_line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	col.add_child(_line)
	# .cvopts: a column, 6px apart, 10px under the line
	_opts = VBoxContainer.new()
	_opts.add_theme_constant_override("separation", 6)
	_opts_gap = _gap(10)
	col.add_child(_opts_gap)
	col.add_child(_opts)
	col.add_child(_gap(8))
	# .cvfoot: Silkscreen 11px, .08em, at 60%, "Click or E" and the hint 18px apart
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 18)
	foot.modulate.a = 0.6
	_more = UiStyle.label(UiStyle.PIXEL, 11, UiStyle.CREAM, 0.08)
	_more.text = "Click or E"
	_hint = UiStyle.label(UiStyle.PIXEL, 11, UiStyle.CREAM, 0.08)
	foot.add_child(_more)
	foot.add_child(_hint)
	col.add_child(foot)


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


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
	_who.text = "You" if you else String(g.data.name if g != null else voice.name)
	_role.text = "" if you else String(g.data.get("role", "") if g != null else voice.role).to_upper()
	_role.visible = not you
	_who.add_theme_color_override("font_color", YOU_WHO if you else UiStyle.GOLD)
	_line.add_theme_font_override("font", UiStyle.font(UiStyle.UI_800_I if you else UiStyle.UI_800, 21))
	_line.add_theme_color_override("font_color", YOU_LINE if you else UiStyle.CREAM)
	_clear_opts()
	_hint.text = ""


func _ask(o: Array) -> void:
	opts = o
	sel = 0
	_clear_opts()
	for i in o.size():   # .cvopt: Nunito 800 17px, its number in Silkscreen 13px gold at 85%, 10px before the text
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var arrow := UiStyle.label(UiStyle.UI_800, 17, UiStyle.GOLD)
		arrow.text = "\u25B8  "
		var num := UiStyle.label(UiStyle.PIXEL, 13, Color(UiStyle.GOLD, 0.85))
		num.text = str(i + 1)
		num.custom_minimum_size.x = num.get_minimum_size().x + 10
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var txt := UiStyle.label(UiStyle.UI_800, 17, UiStyle.CREAM_2)
		txt.text = String(o[i][0])
		for c in [arrow, num, txt]:
			row.add_child(c)
		box.add_child(row)
		_opts.add_child(box)
	_opts_gap.visible = true
	_paint_opts()
	_hint.text = "1-%d or W/S, then E" % o.size()


func _clear_opts() -> void:
	_opts_gap.visible = false
	for c in _opts.get_children():
		_opts.remove_child(c)
		c.queue_free()


## .cvopt.sel: cream text, a faint gold pill (rgba(255,210,122,.1), radius 8, padding 3 14), the arrow, scaled 1.04.
func _paint_opts() -> void:
	for i in _opts.get_child_count():
		var box: PanelContainer = _opts.get_child(i)
		var on_it := i == sel
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.82, 0.48, 0.1 if on_it else 0.0)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		box.add_theme_stylebox_override("panel", sb)
		var row := box.get_child(0)
		row.get_child(0).visible = on_it
		(row.get_child(2) as Label).add_theme_color_override("font_color", UiStyle.CREAM if on_it else UiStyle.CREAM_2)
		box.pivot_offset = box.size / 2.0
		box.scale = Vector2.ONE * (1.04 if on_it else 1.0)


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


## 1.0's cvIn / cvOut: a fade with a short slide.
func _slide(from_y: float, to_y: float, from_a: float, to_a: float, secs: float, hide := false) -> void:
	if _tw:
		_tw.kill()
	_panel.modulate.a = from_a
	_back.modulate.a = from_a
	_set_y(from_y)
	_tw = create_tween().set_parallel()
	_tw.tween_property(_panel, "modulate:a", to_a, secs)
	_tw.tween_property(_back, "modulate:a", to_a, secs)
	_tw.tween_method(_set_y, from_y, to_y, secs)
	if hide:
		_tw.chain().tween_callback(func(): if not on: visible = false)


func _set_y(dy: float) -> void:
	_panel.offset_bottom = -BOTTOM + dy
	_panel.offset_top = _panel.offset_bottom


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
	_back.position = _panel.position + Vector2(-80, -30)
	_back.size = _panel.size + Vector2(160, 50)
	if not on:
		return
	if voice.is_empty() and (not is_instance_valid(g) or g.state == "none"):   # they left mid-sentence
		q.clear()
		end()
		return
	if cur != null and shown < cur.text.length():
		shown = minf(cur.text.length(), shown + dt * (CPS_YOU if cur.who == "you" else CPS_THEM))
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
