class_name TutorialCard
extends CanvasLayer
## The tutorial card and the edge arrow (1.0 `.tutcard`, `.tc-*`, `.tutarrow`, renderTutCard, tutEdgeArrow). The card is a
## paper note with a folded corner floating low in the middle of the screen (ui/pixel_ui.gd): a heading with progress pips,
## the goal in big letters, one line on how with the real keys on key caps, and the skip hint. When the thing to use is
## off screen a pixel arrow at the screen's edge points the way, turned in whole eighths so its pixels stay square.

const BOTTOM := 12   ## art pixels from the bottom edge
const WIDTH := 300   ## art pixels: the note's column
const ARROW := 24    ## art pixels: the arrow's square

var _root: Control
var _card: PanelContainer
var _head: Label
var _dots: Control
var _goal: Label
var _hint: KbdLine
var _lost: Label
var _skip: KbdLine
var _arrow: Control
var _key := ""
var _dot_state := [0, 0, false]
var _fresh_t := 1.0
var _turn := 0     ## the arrow's way, in eighths of a turn from pointing right


func _ready() -> void:
	layer = 2
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = PixelUi.theme()
	add_child(_root)
	_card = PanelContainer.new()
	_card.theme_type_variation = "PxNoteCard"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	_card.minimum_size_changed.connect(_place)
	_root.add_child(_card)
	_root.resized.connect(_place)
	var v := PixelUi.fit(VBoxContainer.new(), Vector2(WIDTH, 0), 3) as VBoxContainer
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(v)
	var hb := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6) as HBoxContainer
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hb)
	_head = PixelUi.label("", "PxHead")
	hb.add_child(_head)
	_dots = Control.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dots.draw.connect(_draw_dots)
	hb.add_child(_dots)
	_goal = PixelUi.label("", "PxGoal", HORIZONTAL_ALIGNMENT_CENTER)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_goal)
	_hint = KbdLine.new("PxBody")
	v.add_child(_hint)
	_lost = PixelUi.label("Lost? Follow the glowing marker, or the arrow at the edge of the screen", "PxBody", HORIZONTAL_ALIGNMENT_CENTER)
	_lost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lost.add_theme_color_override("font_color", PixelUi.BERRY)
	v.add_child(_lost)
	_skip = KbdLine.new("PxHead")
	v.add_child(_skip)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	_arrow.visible = false
	_root.add_child(_arrow)


## Centred along the bottom on the art grid, a few pixels lower while it fades in.
func _place() -> void:
	var k := PixelUi.px()
	var view := _root.size
	_card.size = (_card.get_combined_minimum_size() / k).ceil() * k   # whole art pixels, so its top edge is on the grid
	var dy := roundi((1.0 - _fresh_t) * 5.0)   # 1.0's tutCardIn rose 10 screen pixels at 720p
	_card.position = Vector2(floorf((view.x - _card.size.x) * 0.5 / k) * k, view.y - _card.size.y - (BOTTOM - dy) * k)


## One pip a step: gold once done, cream ringed in gold for this one, pencilled for those to come.
func _draw_dots() -> void:
	var k := PixelUi.px()
	for i in int(_dot_state[1]):
		var at := Vector2(i * 7 * k, 0)
		var on: bool = i < int(_dot_state[0]) or (_dot_state[2] and i == int(_dot_state[0]))
		var cur: bool = i == int(_dot_state[0]) and not on
		var edge := PixelUi.OUTLINE if on or cur else PixelUi.PAPER_LINE.darkened(0.15)
		var fill := PixelUi.GOLD if on else (PixelUi.CREAM_HI if cur else PixelUi.PAPER_LINE)
		_dots.draw_rect(Rect2(at + Vector2(k, 0), Vector2(3 * k, 5 * k)), edge)   # a round pip, five pixels across
		_dots.draw_rect(Rect2(at + Vector2(0, k), Vector2(5 * k, 3 * k)), edge)
		_dots.draw_rect(Rect2(at + Vector2(k, k), Vector2(3 * k, 3 * k)), fill)
		if on:
			_dots.draw_rect(Rect2(at + Vector2(k, k), Vector2(k, k)), PixelUi.GOLD_HI)
		if cur:
			_dots.draw_rect(Rect2(at + Vector2(2 * k, 2 * k), Vector2(k, k)), PixelUi.GOLD)


## The arrow's art turned a whole number of quarter turns: diagonal art for the odd eighths.
func _draw_arrow() -> void:
	var t := PixelUi.icon("point_se" if _turn % 2 else "point_e")
	var c := _arrow.size * 0.5
	_arrow.draw_set_transform(c, (_turn / 2) * PI / 2.0, Vector2.ONE)
	_arrow.draw_texture(t, -t.get_size() * 0.5)


## `view` null hides the card. `marker` is the 3D marker (the arrow points at it when it is off screen).
func show_view(view, marker: Node3D, cam: Camera3D, t: float) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and (hud.drive_fp or hud.sledding) or LookoutBench.seated:   # driving in first person shows no UI but the car's keys (hud.gd); nor does the lookout bench
		view = null
	if view == null:
		_card.visible = false
		_key = ""
		_arrow.visible = false
		return
	var plain: Dictionary = view.duplicate()
	plain.erase("fresh")   # it is true for the first .6s of a step: only a change of text restarts the fade
	var key := JSON.stringify(plain)
	if key != _key:
		var new_step: bool = _key == "" or view.get("fresh", false) or view.get("ok", false)
		_key = key
		_apply(view)
		if new_step:
			_fresh_t = 0.0
	if _fresh_t < 1.0:   # .tutcard.fresh: tutCardIn .45s, fade in while rising
		_fresh_t = minf(1.0, _fresh_t + get_process_delta_time() / .45)
		_card.modulate.a = _fresh_t
		_place()
	_card.visible = true
	_edge_arrow(marker, cam, t)


func _apply(v: Dictionary) -> void:
	_head.text = String(v.head).to_upper()
	_dot_state = [int(v.dots[0]), int(v.dots[1]), v.get("ok", false)] if v.has("dots") else [0, 0, false]
	_dots.visible = v.has("dots")
	PixelUi.fit(_dots, Vector2(maxi(0, int(_dot_state[1]) * 7 - 2), 5))
	_dots.queue_redraw()
	var ok: bool = v.get("ok", false)
	_goal.text = ("✓  " if ok else "") + String(v.goal)
	_goal.add_theme_color_override("font_color", PixelUi.LEAF if ok else PixelUi.INK)
	var hint: String = v.get("hint", "")
	_hint.visible = hint != ""
	_hint.set_color(PixelUi.LEAF if ok else null)
	_hint.set_text(hint)
	_lost.visible = v.get("lost", false)
	_skip.visible = v.get("skip", false)
	_skip.set_text("{T} SKIP STEP · HOLD {T} SKIP TUTORIAL")


## When the thing to use is off screen (or behind you), an arrow at the edge of the screen points the way.
func _edge_arrow(marker: Node3D, cam: Camera3D, t: float) -> void:
	if marker == null or not marker.visible or cam == null:
		_arrow.visible = false
		return
	var view := _root.size
	var l := cam.global_transform.affine_inverse() * marker.global_position
	var th := tan(deg_to_rad(cam.fov) * .5)
	var behind := l.z > 0.0
	var dz := maxf(absf(l.z), 0.001)
	var x := l.x / (dz * th * view.x / view.y)
	var y := l.y / (dz * th)
	if not behind and absf(x) < .88 and absf(y) < .82:
		_arrow.visible = false
		return
	var a := atan2(-y * view.y, x * view.x)
	var turn := posmod(roundi(a / (PI / 4.0)), 8)
	if turn != _turn:
		_turn = turn
		_arrow.queue_redraw()
	var k := PixelUi.px()
	var m := 32.0 * k
	var r := minf((view.x / 2 - m) / maxf(absf(cos(a)), 1e-6), (view.y / 2 - m) / maxf(absf(sin(a)), 1e-6))
	var at := Vector2(clampf(view.x / 2 + cos(a) * r, m, view.x - m), clampf(view.y / 2 + sin(a) * r, view.y * .24, view.y * .7))   # kept off the corners, where the clock and meters sit
	_arrow.size = Vector2(ARROW, ARROW) * k
	_arrow.position = ((at - _arrow.size * 0.5) / k).floor() * k
	_arrow.modulate.a = .75 + .25 * (.5 + .5 * cos(t * TAU))   # arrowNudge 1s: 100% to 75%
	_arrow.visible = true
