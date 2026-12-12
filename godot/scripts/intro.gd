extends CanvasLayer
## The pixel opening: four scenes (mountain, cabin, Grandma Ada's letter, Biscuit by the hearth), same lines and timing as
## 1.0's intro.js. The scenes are stills baked from it by tools/bake_intro.mjs (assets/intro/<scene>_<n>.png) that fade into
## each other, with the typed lines and the letter drawn here. Space: next scene. Esc: skip. Click or E at the letter's end: go on.
## Emits `done` when it ends; the caller decides what comes next. Music is winter-morning.mp3 (1.0 synthesises its own piece).

signal done

const FONT := preload("res://assets/fonts/silkscreen-latin-400-normal.woff2")
const SCENES := [
	{"name": "mountain", "frames": 5, "dur": 12.0, "line": "Somewhere beyond the mountain pass, there was a little cabin..."},
	{"name": "cabin", "frames": 5, "dur": 12.0, "line": "For forty winters, your Grandma Ada kept its fire lit for any traveler the snow sent her way."},
	{"name": "letter", "frames": 4, "dur": 24.0, "line": ""},
	{"name": "hearth", "frames": 5, "dur": 19.0, "line": "You won't be alone up here."},
]
const LETTER := [
	"My dear,",
	"If you're reading this, then the cabin is yours now. I always hoped it would stay in the family, and there's no one I'd rather leave it to than you.",
	"I spent forty winters up here, keeping the fire going for whoever the snow sent my way. They were the happiest years of my life, and I hope the place brings you as much happiness as it brought me.",
	"There's always room for one more by the fire. Keep a pot on, keep the woodpile high, and always open the door.",
	"Take good care of the place. And look after Biscuit for me. She'll pretend she doesn't need you. She does.",
]
const SIGNOFF := "All my love,\nGrandma Ada"
const CREAM := UiStyle.CREAM
const INK := Color("#3A2A22")
const FADE := 0.7
const TYPE_CPS := 32.0

var scene := 0
var lt := 0.0                # seconds into this scene
var finished := false
var textures: Array = []     ## per scene, its frames
var _a: TextureRect
var _b: TextureRect
var _black: ColorRect
var _dim: ColorRect
var _say: RichTextLabel
var _paper: PanelContainer
var _paras: Array = []
var _sign: Label
var _more: Label
var _music: AudioStreamPlayer
var _letter_t := 0.0
var _letter_done := false
var _ending := -1.0          ## when set, fading to black before `done`


func _ready() -> void:
	for s in SCENES:
		var frames := []
		for i in s.frames:
			frames.append(load("res://assets/intro/%s_%d.png" % [s.name, i]))
		textures.append(frames)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	_a = _frame_rect(root)
	_b = _frame_rect(root)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.02, 0.06, 0.0)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_dim)
	_say = _rich(root, 18)
	_say.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_say.offset_top = -120
	_say.offset_bottom = -50
	_say.offset_left = 140
	_say.offset_right = -140
	_say.add_theme_color_override("default_color", CREAM)
	_say.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.05, 0.95))
	_say.add_theme_constant_override("outline_size", 8)
	_build_letter(root)
	var skip := Label.new()
	skip.text = "Space next   Esc skip"
	skip.modulate = Color(1, 1, 1, 0.45)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position += Vector2(-230, -34)
	root.add_child(skip)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_black)
	_music = AudioStreamPlayer.new()
	var m = load("res://assets/music/winter-morning.mp3")
	if m:
		_music.stream = m
		var vol: float = GameState.settings.get("music", 0.55)
		_music.volume_db = -80.0 if vol <= 0.0 else linear_to_db(vol)
		add_child(_music)
		_music.play()
	_enter(0)


func _frame_rect(parent: Control) -> TextureRect:
	var r := TextureRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _rich(parent: Control, size: int) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = false
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("normal_font", UiStyle.font(UiStyle.UI_800))
	l.add_theme_font_size_override("normal_font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _build_letter(root: Control) -> void:
	_paper = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#EBDDB8")
	sb.border_color = Color("#B79A68")
	sb.set_border_width_all(3)
	sb.set_content_margin_all(26)
	_paper.add_theme_stylebox_override("panel", sb)
	_paper.set_anchors_preset(Control.PRESET_CENTER)
	_paper.custom_minimum_size = Vector2(700, 0)
	_paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_paper.grow_vertical = Control.GROW_DIRECTION_BOTH
	_paper.visible = false
	root.add_child(_paper)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_paper.add_child(box)
	for txt in LETTER:
		var p := _rich(box, 14)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		p.add_theme_color_override("default_color", INK)
		p.text = txt
		p.visible_characters = 0
		_paras.append(p)
	_sign = Label.new()
	_sign.text = SIGNOFF
	_sign.add_theme_font_override("font", UiStyle.font(UiStyle.UI_800))
	_sign.add_theme_color_override("font_color", INK)
	_sign.add_theme_font_size_override("font_size", 14)
	_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sign.modulate.a = 0.0
	box.add_child(_sign)
	_more = Label.new()
	_more.text = "CLICK OR E"
	_more.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 11))
	_more.add_theme_color_override("font_color", Color("#8A6A3A"))
	_more.add_theme_font_size_override("font_size", 11)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_more.modulate.a = 0.0
	box.add_child(_more)


func _enter(i: int) -> void:
	scene = i
	lt = 0.0
	_paper.visible = false
	_letter_t = 0.0
	_letter_done = false
	_say.text = SCENES[i].line
	_say.visible_characters = 0


func _process(dt: float) -> void:
	if finished:
		return
	if _ending >= 0.0:
		_ending += dt
		_black.color.a = clampf(_ending / FADE, 0.0, 1.0)
		if _music.playing:
			_music.volume_db -= dt * 30.0
		if _ending >= FADE:
			finished = true
			_music.stop()
			done.emit()
		return
	lt += dt
	var s: Dictionary = SCENES[scene]
	var n: int = s.frames
	var f := clampf(lt / s.dur, 0.0, 1.0) * (n - 1)
	var i := mini(int(f), n - 2)
	_a.texture = textures[scene][i]
	_b.texture = textures[scene][i + 1]
	_b.modulate.a = f - i
	# fade up from black at the start, down to black at the end of a scene
	var fade := clampf(lt / FADE, 0.0, 1.0) * clampf((s.dur - lt) / FADE, 0.0, 1.0) if s.name != "letter" else clampf(lt / FADE, 0.0, 1.0)
	_black.color.a = 1.0 - fade
	if s.line != "" and lt > 1.0:
		_say.visible_characters = int((lt - 1.0) * TYPE_CPS)
	if s.name == "letter":
		_tick_letter(dt)
	elif lt >= s.dur:
		_next()


func _tick_letter(dt: float) -> void:
	if lt < 2.0:
		return
	_paper.visible = true
	_dim.color.a = lerpf(_dim.color.a, 0.55, minf(1.0, dt * 3.0))
	if _letter_done:
		return
	_letter_t += dt * TYPE_CPS
	var left := _letter_t
	var all := true
	for p in _paras:
		var n := (p.text as String).length()
		p.visible_characters = clampi(int(left), 0, n)
		if left < n:
			all = false
		left = maxf(0.0, left - n - 12.0)   # a short pause between paragraphs
	if all:
		_letter_complete()


func _letter_complete() -> void:
	_letter_done = true
	for p in _paras:
		p.visible_characters = -1
	_sign.modulate.a = 1.0
	_more.modulate.a = 1.0


func _next() -> void:
	if scene >= SCENES.size() - 1:
		skip()
		return
	_dim.color.a = 0.0
	_enter(scene + 1)


## End the opening: fade to black, then `done`.
func skip() -> void:
	if _ending < 0.0 and not finished:
		_ending = 0.0


func _input(e: InputEvent) -> void:
	if finished or _ending >= 0.0:
		return
	var pressed: bool = (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if e is InputEventKey:
		if e.keycode == KEY_ESCAPE:
			skip()
			return
		if e.keycode == KEY_SPACE:
			_next()
			return
	if SCENES[scene].name == "letter":
		if _letter_done:
			_next()
		elif lt > 1.0:
			_letter_complete()
