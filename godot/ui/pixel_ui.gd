class_name PixelUi
extends RefCounted
## The 2.0 UI look: see-through smoke with cut corners, cream words with a dark edge and gold light on what is picked, like Biscuit's
## list (scripts/helper_list.gd; Kevin, 2026-12-29: every in-game screen like it, no more paper and planks). The art is placed by hand in
## tools/bake_ui_art.py (assets/ui/pixel/*.png), one pixel per art pixel, and scaled up here by `px()`, a whole number, so
## pixels are one size on every screen. The boxes and fonts live in one shared Theme (`theme()`) under type variations;
## `refresh()` refills it when the window or the text size changes, and open menus follow.
## Variations: Label PxHead, PxText, PxName, PxBody..., all Silkscreen; Button Plank,
## PlankSmall, PxTab, PxTabOn, PxCard; PanelContainer PxPaper, PxPhoto, PxTag, PxKey.

const PIXEL := "res://assets/fonts/keeper.ttf"   ## every word of the UI: Keeper, our own small letters with real lowercase (tools/bake_keeper_font.py; Kevin, 2026-12-29)
const SILK := "res://assets/fonts/silkscreen-latin-400-normal.woff2"   ## the guests' bubbles keep it

# the logo's palette of 1.0 (cabin-keeper/cabin-logo.svg), and the paper
const OUTLINE := Color("#2E1E1A")
const WOOD := Color("#8A5A3C")
const WOOD_HI := Color("#A87650")
const WOOD_LO := Color("#5E3A27")
const SHADOW := Color(0.07, 0.04, 0.03, 0.55)   # the logo's drop shadow, #120A08 at .55
const SNOW := Color("#F7FBFF")
const SNOW_LO := Color("#C9D6E6")
const CREAM := Color("#FFF1DC")      # CABIN's letters, and their top two rows
const CREAM_HI := Color("#FFFBF2")
const GOLD := Color("#E8B96B")       # every accent: picked, active, headings (Kevin, 2026-12-29: soft and buttery, never orange)
const GOLD_HI := Color("#F6DFAE")
const LEAF := Color("#3E6B3A")
const LEAF_HI := Color("#5E8F4A")
const BERRY := Color("#C8423A")
const BERRY_HI := Color("#F08A74")
const PAPER := Color("#FAECD0")
const PAPER_LINE := Color("#E8D0A8")
const INK := Color("#4A2E24")
const INK_SOFT := Color("#704A34")
const INK_BAD := Color("#A8452E")       # on paper: what a guest missed
const TEXT := CREAM_HI               # words on the see-through pages, dark-edged like Biscuit's list (helper_list.gd)
const TEXT_SOFT := Color("#D2C4B0")
const TEXT_OFF := Color("#AFA393")   # what cannot be pressed or bought
const EDGE := Color(0.08, 0.05, 0.08, 0.85)
const DONE := Color("#B4CB9F")       # owned, earned: the sage of a switch that is on (#91AE78), lighter for words
const KEEPER := "res://assets/fonts/keeper.fnt"   ## small letters with real lowercase, for the shop's panel (tools/bake_keeper_font.py)
const PAGE_EDGE := Color("#150C0B")      # the shade under Keeper's words
const PAGE_SOFT := Color("#E6D6C0")
const PAGE_OFF := Color("#B09C8A")       # too dear or locked: the name
const PAGE_OFF_SOFT := Color("#A08D7E")  # and what it does
const RULE := Color(1.0, 0.945, 0.863, 0.3)
# The logo's lettering: strokes two pixels thick, 7 rows, the top two lit (see CABIN and KEEPER in cabin-keeper/cabin-logo.svg;
# C, A, N, I, E, K, P, R, B copied from it, the rest drawn to match). The title's menu and every heading use it.
const BIG := {
	"A": [".####.", "##..##", "##..##", "######", "##..##", "##..##", "##..##"],
	"B": ["#####.", "##..##", "##..##", "#####.", "##..##", "##..##", "#####."],
	"C": [".####.", "##..##", "##....", "##....", "##....", "##..##", ".####."],
	"D": ["#####.", "##..##", "##..##", "##..##", "##..##", "##..##", "#####."],
	"E": ["######", "##....", "##....", "#####.", "##....", "##....", "######"],
	"F": ["######", "##....", "##....", "#####.", "##....", "##....", "##...."],
	"G": [".####.", "##..##", "##....", "##.###", "##..##", "##..##", ".####."],
	"H": ["##..##", "##..##", "##..##", "######", "##..##", "##..##", "##..##"],
	"I": ["######", "..##..", "..##..", "..##..", "..##..", "..##..", "######"],
	"J": ["..####", "....##", "....##", "....##", "....##", "##..##", ".####."],
	"K": ["##..##", "##..##", "##.##.", "####..", "##.##.", "##..##", "##..##"],
	"L": ["##....", "##....", "##....", "##....", "##....", "##....", "######"],
	"M": ["##...##", "###.###", "#######", "##.#.##", "##...##", "##...##", "##...##"],
	"N": ["##...##", "###..##", "####.##", "##.####", "##..###", "##...##", "##...##"],
	"O": [".####.", "##..##", "##..##", "##..##", "##..##", "##..##", ".####."],
	"P": ["#####.", "##..##", "##..##", "#####.", "##....", "##....", "##...."],
	"Q": [".####.", "##..##", "##..##", "##..##", "##..##", "##.##.", ".##.##"],
	"R": ["#####.", "##..##", "##..##", "#####.", "##.##.", "##..##", "##..##"],
	"S": [".####.", "##..##", "##....", ".####.", "....##", "##..##", ".####."],
	"T": ["######", "..##..", "..##..", "..##..", "..##..", "..##..", "..##.."],
	"U": ["##..##", "##..##", "##..##", "##..##", "##..##", "##..##", ".####."],
	"V": ["##..##", "##..##", "##..##", "##..##", "##..##", ".####.", "..##.."],
	"W": ["##...##", "##...##", "##...##", "##.#.##", "#######", "###.###", "##...##"],
	"X": ["##..##", "##..##", ".####.", "..##..", ".####.", "##..##", "##..##"],
	"Y": ["##..##", "##..##", "##..##", ".####.", "..##..", "..##..", "..##.."],
	"Z": ["######", "....##", "...##.", "..##..", ".##...", "##....", "######"],
	"0": [".####.", "##..##", "##.###", "##.###", "###.##", "##..##", ".####."],
	"1": ["..##..", ".###..", "..##..", "..##..", "..##..", "..##..", "######"],
	"2": [".####.", "##..##", "....##", "..###.", ".##...", "##....", "######"],
	"3": [".####.", "##..##", "....##", "..###.", "....##", "##..##", ".####."],
	"4": ["##..##", "##..##", "##..##", "######", "....##", "....##", "....##"],
	"5": ["######", "##....", "#####.", "....##", "....##", "##..##", ".####."],
	"6": [".####.", "##....", "##....", "#####.", "##..##", "##..##", ".####."],
	"7": ["######", "....##", "....##", "...##.", "..##..", "..##..", "..##.."],
	"8": [".####.", "##..##", "##..##", ".####.", "##..##", "##..##", ".####."],
	"9": [".####.", "##..##", "##..##", ".#####", "....##", "....##", ".####."],
	"&": [".###...", "##.##..", "##.##..", ".###...", "##.####", "##..##.", ".###.##"],
	"?": [".####.", "##..##", "....##", "..###.", "..##..", "......", "..##.."],
	"!": ["##", "##", "##", "##", "##", "..", "##"], ".": ["..", "..", "..", "..", "..", "..", "##"],
	",": ["..", "..", "..", "..", "..", "##", ".#"], "'": ["##", ".#", "..", "..", "..", "..", ".."],
	"+": ["......", "..##..", "..##..", "######", "..##..", "..##..", "......"], ":": ["..", "##", "##", "..", "##", "##", ".."],
	"-": ["....", "....", "....", "####", "....", "....", "...."], " ": ["..", "..", "..", "..", "..", "..", ".."],
}

const TEXT_SIZES := ["Normal", "Large", "Largest"]
const TEXT_K := [1.0, 1.2, 1.4]
const ART := "res://assets/ui/pixel/%s.png"

const FADE := 9        ## art pixels a list fades over

static var _theme: Theme
static var _font: FontFile
static var _silk: FontFile
static var _icons := {}
static var _icon_px := 0
static var _cursor_px := 0
static var _art := {}
static var _fixed := {}   ## box_at's, kept whatever the window does


## Screen pixels per art pixel: 2 at 720p and on Steam Deck, 3 at 1080p and 1440p, 5 at 4K. Every menu fits in 640x360 art pixels, and has air round it on a big screen. Words,
## pictures and boxes all share it, so no two pixels on a page differ in size (with larger text only the words' grow).
static func step_for(size: Vector2i) -> int:
	return maxi(2, roundi(minf(size.x / 768.0, size.y / 432.0)))


## The title's logo and menu, smaller: 2 up to 1080p, 3 at 1440p, 4 at 4K. They are laid out at `px()` and drawn `title_zoom()` times as large.
static func title_step(size: Vector2i) -> int:
	return maxi(2, mini(size.x / 850, size.y / 480))


static func title_zoom() -> float:
	return float(title_step(win_size())) / px()


static var window: Window   ## the window the UI is drawn in, if not the main one (curtain_show.gd)


static func win_size() -> Vector2i:
	return (window if window else (Engine.get_main_loop() as SceneTree).root).size


static func px() -> int:
	return step_for(win_size())   # not DisplayServer.window_get_size(): asked about 200 times a frame, Windows takes about 0.06 ms a call in fullscreen


static func _text_k() -> float:
	return TEXT_K[clampi(int(GameState.settings.get("text", 0)), 0, TEXT_K.size() - 1)]


## Screen pixels per pixel of the words: `px()`, a step or so more with larger text.
static func text_px() -> int:
	return roundi(px() * _text_k())


## A button that opens a list to pick from.
static func drop_down() -> OptionButton:
	var b := OptionButton.new()
	b.theme_type_variation = "PlankSmall"
	b.add_theme_icon_override("arrow", ImageTexture.new())   # Godot's is off the art grid
	b.draw.connect(func():
		var p := px()
		var at := Vector2(floorf(b.size.x / p) - 14.0, floorf(b.size.y / p / 2.0) - 2.0)
		for i in 4:
			b.draw_rect(Rect2((at + Vector2(i, i)) * p, Vector2(7 - 2 * i, 1) * p), GOLD_HI if b.has_focus() else TEXT))
	wire(b)
	var pop := b.get_popup()
	pop.about_to_popup.connect(func():   # each time: the letters follow the window's size
		pop.theme = theme()
		pop.add_theme_stylebox_override("panel", theme().get_stylebox("panel", "PxPop"))
		pop.add_theme_stylebox_override("hover", theme().get_stylebox("panel", "PxRowOn"))
		pop.add_theme_font_override("font", pixel_font())
		pop.add_theme_font_size_override("font_size", theme().get_font_size("font_size", "PxReply"))
		pop.add_theme_color_override("font_color", TEXT)
		pop.add_theme_color_override("font_hover_color", GOLD_HI))
	return b


static func page_px() -> int:
	return text_px()


static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_fill()
		(Engine.get_main_loop() as SceneTree).root.size_changed.connect(_on_resize)
	return _theme


## The mouse in the same pixel art, at the same whole-number scale: the arrow, and the hand over anything to press. Called once at boot.
static func cursors() -> void:
	(Engine.get_main_loop() as SceneTree).root.size_changed.connect(_cursors)
	_cursors()


static func _cursors() -> void:
	if px() == _cursor_px or not DisplayServer.has_feature(DisplayServer.FEATURE_CUSTOM_CURSOR_SHAPE):
		return
	_cursor_px = px()
	for c in [["cursor", Input.CURSOR_ARROW, Vector2.ZERO], ["cursor_hand", Input.CURSOR_POINTING_HAND, Vector2(3, 0)]]:
		var img: Image = load(ART % c[0]).get_image()
		img.resize(img.get_width() * _cursor_px, img.get_height() * _cursor_px, Image.INTERPOLATE_NEAREST)
		Input.set_custom_mouse_cursor(img, c[1], c[2] * _cursor_px)


static func _on_resize() -> void:
	if px() != _icon_px:
		refresh()


## The window or the text size changed: new boxes and fonts, and every `fit` control sized again.
static func refresh() -> void:
	theme()
	_fill()
	for c in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("px_fit"):
		_apply(c)


static func _fill() -> void:
	var t := Theme.new()
	var p := px()
	_icon_px = p
	_icons.clear()
	_art.clear()
	var tp := page_px()
	var pix := pixel_font()
	_label_type(t, "PxHead", pix, 8 * tp, GOLD)
	_label_type(t, "PxText", pix, 8 * tp, TEXT)
	_label_type(t, "PxBig", pix, 16 * tp, TEXT)   # a station's name, a name being typed
	_label_type(t, "PxName", pix, 8 * tp, TEXT)
	_label_type(t, "PxBody", pix, 8 * tp, TEXT_SOFT)
	_label_type(t, "PxSay", pix, 8 * tp, TEXT)   # a spoken line
	_label_type(t, "PxGoal", pix, 16 * tp, TEXT)   # the tutorial's goal, big
	_label_type(t, "PxSayYou", pix, 8 * tp, TEXT_SOFT)
	_label_type(t, "PxReply", pix, 8 * tp, TEXT)
	_label_type(t, "PxReplyOn", pix, 8 * tp, GOLD_HI)
	for n in ["PxHead", "PxText", "PxBig", "PxName", "PxBody", "PxSay", "PxGoal", "PxSayYou", "PxReply", "PxReplyOn"]:
		_edge(t, n)
	_label_type(t, "PxCap", pix, 8 * tp, INK)   # on a key cap, which stays cream
	for ink in [["PxInk", INK], ["PxInkSoft", INK_SOFT], ["PxInkBad", INK_BAD]]:   # written on paper (the ledger)
		_label_type(t, ink[0], pix, 8 * tp, ink[1])
	for sub in [["PxSubName", pix, 8 * tp, UiStyle.GOLD], ["PxSub", pix, 8 * tp, UiStyle.CREAM], ["PxSubOwn", pix, 8 * tp, UiStyle.CREAM_2],
			["PxStation", pix, 16 * tp, UiStyle.CREAM], ["PxSubReply", pix, 8 * tp, UiStyle.CREAM_DIM], ["PxSubReplyOn", pix, 8 * tp, UiStyle.GOLD]]:
		_label_type(t, sub[0], sub[1], sub[2], sub[3])   # subtitles, on the picture itself (subtitle.gd): a soft dark glow behind the letters
		t.set_color("font_outline_color", sub[0], Color(0.12, 0.07, 0.05, 0.75))
		t.set_constant("outline_size", sub[0], maxi(2, 2 * p))
		t.set_color("font_shadow_color", sub[0], Color(0.05, 0.03, 0.02, 0.35))
		t.set_constant("shadow_offset_x", sub[0], 0)
		t.set_constant("shadow_offset_y", sub[0], p)
		t.set_constant("shadow_outline_size", sub[0], 7 * p)
	_panel_type(t, "PxNote", _box("glass_card", 5, 5, 6, 6, Vector4(7, 5, 8, 6)))   # a lighter pane on the page
	_panel_type(t, "PxNoteCard", _box("glass", 10, 10, 10, 10, Vector4(12, 9, 12, 9)))   # a note floating over the scene
	_panel_type(t, "PxRowOn", _box("glass_btn_lit", 5, 5, 6, 6, Vector4(6, 3, 7, 4)))   # picked: gold light under gold words
	_panel_type(t, "PxPop", _box("glass_pop", 5, 5, 5, 5, Vector4(7, 5, 7, 5)))
	var row := StyleBoxEmpty.new()   # the same room round it, so picking a row moves nothing
	for s in [[SIDE_LEFT, 6], [SIDE_TOP, 3], [SIDE_RIGHT, 7], [SIDE_BOTTOM, 4]]:
		row.set_content_margin(s[0], s[1] * p)
	_panel_type(t, "PxRow", row)
	for pic in ["", "Pic"]:   # with a picture before the word, or without
		_thick_type(t, "Plank" + pic, "btn_dark", CREAM_HI, MenuBtn.PIC if pic else 0)
		_thick_type(t, "PlankGold" + pic, "btn_gold", INK, MenuBtn.PIC if pic else 0)
	_button_type(t, "PlankSmall", 6, 15)
	_button_type(t, "PlankDim", 6, 15)   # too dear, yet pressable: the disabled look until it is picked
	t.set_stylebox("normal", "PlankDim", t.get_stylebox("disabled", "PlankDim"))
	t.set_color("font_color", "PlankDim", TEXT_OFF)
	_button_type(t, "PxTab", 7, 15)
	_button_type(t, "PxTabOn", 7, 15)
	for s in ["normal", "hover"]:
		t.set_stylebox(s, "PxTabOn", t.get_stylebox("focus", "PxTabOn"))
		t.set_color("font_color", "PxTabOn", GOLD_HI)
		t.set_color("font_hover_color", "PxTabOn", GOLD_HI)
	t.set_type_variation("PxCard", "Button")
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		t.set_stylebox(s, "PxCard", _box("glass_card" if s == "normal" else "glass_btn_lit", 5, 5, 6, 6, Vector4(5, 5, 5, 5)))
	t.set_type_variation("PxSwatch", "Button")   # drawn by its owner (WardrobeScreen)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		t.set_stylebox(s, "PxSwatch", StyleBoxEmpty.new())
	for s in [["PxPaper", 13], ["PxPaperSign", 32]]:   # `frost` draws the glass itself; here is only the room inside it
		var room := StyleBoxEmpty.new()
		for m in [[SIDE_LEFT, 14], [SIDE_TOP, s[1]], [SIDE_RIGHT, 14], [SIDE_BOTTOM, 13]]:
			room.set_content_margin(m[0], m[1] * p)
		_panel_type(t, s[0], room)
	_panel_type(t, "PxBook", _box("ledger_open", 250, 24, 250, 24, Vector4(28, 20, 28, 20)))   # an open book, always 512 wide
	_panel_type(t, "PxPhoto", _box("photo", 5, 5, 4, 4, Vector4(6, 6, 5, 5)))
	_panel_type(t, "PxKey", _box("key", 3, 2, 3, 5, Vector4(4, 1, 4, 3)))
	_panel_type(t, "PxField", _box("glass_field", 4, 4, 4, 4, Vector4(4, 1, 4, 3)))
	_panel_type(t, "PxTag", _box("tag", 2, 2, 2, 2, Vector4(4, 0, 3, 2)))
	t.set_stylebox("scroll", "VScrollBar", _box("glass_slot", 3, 3, 3, 3, Vector4(3, 0, 4, 0)))
	for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(s, "VScrollBar", _box("glass_grip", 2, 4, 2, 4, Vector4(3, 8, 4, 8)))
	_theme.merge_with(t)


static func _label_type(t: Theme, name: String, font: Font, size: int, col: Color) -> void:
	t.set_type_variation(name, "Label")
	t.set_font("font", name, font)
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, col)
	t.set_constant("line_spacing", name, 0)
	_flat(t, name)


## The dark edge that keeps words clear of whatever shows through the page.
static func _edge(t: Theme, name: String) -> void:
	t.set_color("font_outline_color", name, EDGE)
	t.set_constant("outline_size", name, 2 * page_px())


## No outline or shadow, whatever a theme further up (ui/theme.tres, the HUD's) gives its labels and buttons.
static func _flat(t: Theme, name: String) -> void:
	t.set_constant("outline_size", name, 0)
	t.set_color("font_shadow_color", name, Color.TRANSPARENT)


static func _panel_type(t: Theme, name: String, box: StyleBox) -> void:
	t.set_type_variation(name, "PanelContainer")
	t.set_stylebox("panel", name, box)


## A see-through button (art `glass_btn`, `_lit`, `_down`, `_off`) `rows` high, `pad` art pixels either side of the word. `focus` is the picked look. The capitals (7 rows) sit in the middle of the board, on
## the art's own pixel grid; larger text makes the board taller.
static func _button_type(t: Theme, name: String, pad: int, rows: int) -> void:
	t.set_type_variation(name, "Button")
	var p := px()
	var tp := page_px()
	var font := pixel_font()
	var cap := 7 * tp
	var board := maxi(rows, ceili(float(cap) / p) + rows - 7)
	var base := ((board - ceili(float(cap) / p)) / 2) * p + cap   # the letters' foot, from the top
	var above := base - roundi(font.get_ascent(8 * tp))
	var below := (board + 1) * p - above - roundi(font.get_height(8 * tp))
	var boxes := {}
	for s in [["normal", ""], ["focus", "_lit"], ["pressed", "_down"], ["disabled", "_off"]]:
		var dip := p if s[0] == "pressed" else 0   # pushed in: one art pixel lower
		var sb := _box("glass_btn" + s[1], 5, 5, 6, 6, Vector4(pad, 0, pad + 1, 0))
		sb.content_margin_top = above + dip
		sb.content_margin_bottom = below - dip
		boxes[s[0]] = sb
	boxes["hover"] = boxes["focus"]
	boxes["hover_pressed"] = boxes["pressed"]
	for s in boxes:
		t.set_stylebox(s, name, boxes[s])
	t.set_font("font", name, pixel_font())
	t.set_font_size("font_size", name, 8 * page_px())
	t.set_color("font_color", name, CREAM)
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, name, GOLD_HI)
	t.set_color("font_disabled_color", name, TEXT_OFF)
	t.set_constant("h_separation", name, 3 * px())
	_flat(t, name)
	_edge(t, name)


## A page's own button (MenuBtn): a solid face 18 rows high with 3 rows of front edge under it (bake_ui_art.py `thick_button`), which it sinks
## into when pressed. `ink` is the word's colour: dark letters have a light line under them instead of an edge. `room` is kept clear before the word.
static func _thick_type(t: Theme, name: String, art: String, ink: Color, room: int) -> void:
	t.set_type_variation(name, "Button")
	var gold := art == "btn_gold"
	for s in [["normal", art, 0], ["focus", art + "_lit", 0], ["hover", art + "_lit", 0], ["pressed", art + "_down", 2], ["hover_pressed", art + "_down", 2], ["disabled", "btn_dark_off", 0]]:
		t.set_stylebox(s[0], name, _box(s[1], 6, 7, 6, 8, Vector4(12 + room, 3 + s[2], 12, 6 - s[2])))
	t.set_font("font", name, pixel_font())
	t.set_font_size("font_size", name, 8 * page_px())
	_flat(t, name)
	t.set_color("font_color", name, ink)
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, name, ink if gold else GOLD_HI)
	t.set_color("font_disabled_color", name, TEXT_OFF)
	if gold:
		t.set_color("font_shadow_color", name, Color("#FBE9BE", 0.6))
		t.set_constant("shadow_offset_x", name, 0)
		t.set_constant("shadow_offset_y", name, page_px())
	else:
		_edge(t, name)


## The font with hard edges: no smoothing and no hinting, so at 8, 16, 24... px each of its pixels is a whole square.
static func pixel_font() -> FontFile:
	if _font == null:
		_font = _hard(PIXEL)
	return _font


static func silkscreen() -> FontFile:
	if _silk == null:
		_silk = _hard(SILK)
	return _silk


static func _hard(path: String) -> FontFile:
	var f := FontFile.new()
	f.data = (load(path) as FontFile).data
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return f


static func keeper_font() -> Font:
	return load(KEEPER)


## Screen pixels per art pixel on a page that is laid out in art pixels and scaled up whole (the shop): lettering, icons and boxes all
## share it, so no two pixels on the page differ in size.
static func whole_px() -> int:
	return page_px()


## The art as it is, one unit a pixel, for such a page.
static func plain(name: String) -> Texture2D:
	var id := "plain:" + name
	if not _fixed.has(id):   # kept, for a drawn texture let go of turns white
		var own := ART % name
		_fixed[id] = load(own if ResourceLoader.exists(own) else "res://assets/px/%s.png" % name)
	return _fixed[id]


## The same washed out: what cannot be bought yet.
static func faint(name: String) -> Texture2D:
	var id := "faint:" + name
	if not _fixed.has(id):
		var img := _image(plain(name).resource_path)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				var g := c.get_luminance()
				img.set_pixel(x, y, Color(Color(g, g, g).lerp(c, 0.35), c.a * 0.6))
		_fixed[id] = ImageTexture.create_from_image(img)
	return _fixed[id]


# --- building blocks for a screen ------------------------------------------------------------------

static func label(text: String, variation: String, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Sizes `c` in art pixels, now and after every `refresh`: its minimum size, and `sep` between a box container's children.
## `with_text` grows the width with the text size too, for columns of words.
static func fit(c: Control, art: Vector2, sep := -1, with_text := false) -> Control:
	c.set_meta("px_fit", [art, sep, with_text])
	c.add_to_group("px_fit")
	_apply(c)
	if c is BaseButton and not c.item_rect_changed.is_connected(_snap.bind(c)):
		c.item_rect_changed.connect(_snap.bind(c))
	return c


## A plank a container set down between art pixels (centred in an odd width, or as wide as its words) back onto the grid:
## its corner floored, its size rounded up, so the board's edges are whole art pixels.
static func _snap(c: Control) -> void:
	var k := float(px())
	var g := c.global_position   # the grid is the window's: a parent between art pixels moves its children off it too
	var at := c.position + ((g / k).floor() * k - g)
	var sz := (c.size / k).ceil() * k
	if not at.is_equal_approx(c.position):
		c.position = at
	if sz != c.size:
		c.size = sz


static func _apply(c: Control) -> void:
	var f: Array = c.get_meta("px_fit")
	var p := px()
	var wide: float = minf(f[0].x * page_px(), maxf(f[0].x * p, (window if window else (Engine.get_main_loop() as SceneTree).root).size.x - 60.0 * p)) if f[2] else f[0].x * p
	c.custom_minimum_size = Vector2(wide, f[0].y * p)
	if f[1] >= 0:
		for k in ["separation", "h_separation", "v_separation"]:
			c.add_theme_constant_override(k, f[1] * (page_px() if f[2] else p))
	if c.has_meta("px_icon"):
		c.set("icon" if c is Button else "texture", icon(c.get_meta("px_icon")))


static func gap(h: float) -> Control:
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return fit(g, Vector2(0, h))


## Frosted glass behind `p` with round corners and a thin light edge, like the shop's (Kevin, 2026-12-29). It is no child you can count:
## `get_child(0)` is still the page's own. Not under a CanvasGroup, which has no picture of the scene to blur.
static func frost(p: Control, corner := 12) -> void:
	var back := BackBufferCopy.new()
	back.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	back.show_behind_parent = true
	var glass := ColorRect.new()
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.material = ShaderMaterial.new()
	glass.material.shader = preload("res://shaders/ui_frost.gdshader")
	glass.material.set_shader_parameter("corner", float(corner))
	back.add_child(glass)
	p.add_child(back, false, Node.INTERNAL_MODE_FRONT)
	p.draw.connect(func():
		var k := px()
		var art := (p.size / k).floor()
		glass.size = art * k
		glass.material.set_shader_parameter("size", art)
		glass.material.set_shader_parameter("reach", 26.0 * k * p.get_global_transform().get_scale().x)
		p.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		ShopRow.edge(p, Rect2(Vector2.ZERO, art), Color(1.0, 0.886, 0.745, 0.27), corner)
		p.draw_set_transform(Vector2.ZERO))


## A frosted page. `title` stands at its head, in the logo's lettering.
## Add one child to it.
static func panel(title := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme = theme()
	p.theme_type_variation = "PxPaper" if title == "" else "PxPaperSign"
	if title != "":
		signboard(p, title)
		fit(p, Vector2(width(title) + 60, 0))
	frost(p)
	return p


## Rolls the number in `l` (anything with a `text`) from `a` to `b`, `wait` seconds from now. A new roll replaces the last.
static func count(l: Control, a: int, b: int, fmt := "%d", wait := 0.0) -> void:
	var was: Tween = l.get_meta("count") if l.has_meta("count") else null
	if was:
		was.kill()
	l.set("text", fmt % a)
	if a == b:
		return
	var tw := l.create_tween()
	l.set_meta("count", tw)
	if wait > 0.0:
		tw.tween_interval(wait)
	tw.tween_method(func(v: float): l.set("text", fmt % roundi(v)), float(a), float(b), clampf(absf(b - a) * 0.03, 0.25, 0.9))


## A CenterContainer whose children land on the art grid: centring an odd size puts them between art pixels, so each is
## sized up to whole art pixels (what sits at its far edge is on the grid too) and set down on the grid.
static func on_grid(cc: CenterContainer) -> CenterContainer:
	cc.sort_children.connect(func():
		var k := px()
		for c in cc.get_children():
			if c is Control:
				c.size = (c.size / k).ceil() * k
				c.position = ((cc.size - c.size) / (2 * k)).floor() * k)
	return cc


## Letters `title` at the top left of `p` in the logo's lettering, or in the middle if it has the meta "centred". Change it later
## by setting the "title" meta and redrawing.
static func signboard(p: Control, title: String) -> void:
	p.set_meta("title", title)
	p.accessibility_name = title
	p.draw.connect(_draw_sign.bind(p))


static func _draw_sign(p: PanelContainer) -> void:
	var k := px()
	var title := ""
	for ch in String(p.get_meta("title")).to_upper():
		title += ch if BIG.has(ch) else ""
	if title.strip_edges() == "":
		return
	var x := (floori(p.size.x / k) - width(title)) / 2 if p.has_meta("centred") else 14
	p.draw_texture(letters(title), Vector2(x, 14) * k)


## How many art pixels wide `text` is in the logo's lettering.
static func width(text: String) -> int:
	var w := -1
	for ch in text.to_upper():
		w += (BIG[ch][0] as String).length() + 1 if BIG.has(ch) else 0
	return w


## True if the logo's alphabet has every letter of `text`.
static func spells(text: String) -> bool:
	for ch in text.to_upper():
		if not BIG.has(ch):
			return false
	return text != ""


## `text` in the logo's alphabet: cream, or gold when `lit`, its top two rows brighter, a dark pixel under every stroke.
## `k` screen pixels to a pixel. With a `rim`, a dark edge all round instead (one art pixel more on each side).
static func letters(text: String, lit := false, rim := false, k := px()) -> Texture2D:
	var id := "letters:%s:%s:%d:%s" % [lit, rim, k, text]
	if not _icons.has(id):
		var img := Image.create(maxi(1, width(text)), 8, false, Image.FORMAT_RGBA8)
		var x := 0
		for ch in text.to_upper():
			if not BIG.has(ch):
				continue
			var g: Array = BIG[ch]
			var gw := (g[0] as String).length()
			for y in 7:
				for c in gw:
					if g[y][c] == "#":
						img.set_pixel(x + c, y, (GOLD_HI if lit else CREAM_HI) if y < 2 else (GOLD if lit else CREAM))
						img.set_pixel(x + c, y + 1, WOOD_LO)   # the next row paints over it if the stroke goes on
			x += gw + 1
		_icons[id] = _scaled(_rimmed(img) if rim else img, k)
	return _icons[id]


## `img` with EDGE round every solid pixel of its lettering.
static func _rimmed(img: Image) -> Image:
	var out := Image.create(img.get_width() + 2, img.get_height() + 2, false, Image.FORMAT_RGBA8)
	for pass_ in 2:
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a == 0.0 or c == WOOD_LO:
					continue
				if pass_:
					out.set_pixel(x + 1, y + 1, c)
				else:
					for d in 9:
						out.set_pixel(x + d % 3, y + d / 3, EDGE)
	return out


## The logo's lettering twice as tall, its corners rounded on the art grid, `hi` on its top half, with an edge of `rim` all round.
static func big_letters(t: String, color: Color, hi: Color, rim: Color) -> Texture2D:
	t = t.to_upper().replace("0", "O")   # the logo's nought has a bar through it: at this size it reads as an 8
	var w := width(t)
	var src := []
	for y in 7:
		var row := ""
		for ch in t:
			row += (BIG[ch][y] as String) + "."
		src.append(row)
	var on := func(x: int, y: int) -> bool: return y >= 0 and y < 7 and x >= 0 and x < w and src[y][x] == "#"
	var img := Image.create(w * 2 + 2, 17, false, Image.FORMAT_RGBA8)
	var ink := {}
	for y in 7:
		for x in w:
			var e: bool = on.call(x, y)
			for q in 4:   # a corner is cut, or filled in, where both its neighbours differ from it
				var dx := 1 if q % 2 else -1
				var dy := 1 if q > 1 else -1
				var h: bool = on.call(x + dx, y)
				var v: bool = on.call(x, y + dy)
				if h if h == v and h != on.call(x - dx, y) and v != on.call(x, y - dy) else e:
					ink[Vector2i(1 + x * 2 + q % 2, 1 + y * 2 + q / 2)] = true
	for at: Vector2i in ink:
		for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 2)]:
			img.set_pixelv((at + d).clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE), rim)
	for at: Vector2i in ink:
		img.set_pixelv(at, hi if at.y < 8 else color)
	return _scaled(img)


## The same lettering in one flat colour, no shade: names and headings written on paper (the ledger).
static func ink_letters(text: String, color: Color) -> Texture2D:
	var id := "ink:%s:%s" % [color.to_html(), text]
	if not _icons.has(id):
		var img := Image.create(maxi(1, width(text)), 7, false, Image.FORMAT_RGBA8)
		var x := 0
		for ch in text.to_upper():
			if not BIG.has(ch):
				continue
			var g: Array = BIG[ch]
			var gw := (g[0] as String).length()
			for y in 7:
				for c in gw:
					if g[y][c] == "#":
						img.set_pixel(x + c, y, color)
			x += gw + 1
		_icons[id] = _scaled(img)
	return _icons[id]


## `<name>.png` from assets/ui/pixel or assets/px, scaled to art pixels, its empty border trimmed.
static func icon(name: String) -> Texture2D:
	if px() != _icon_px:
		_icons.clear()
		_icon_px = px()
	if not _icons.has(name):
		var own := ART % name
		var img := _image(own if ResourceLoader.exists(own) else "res://assets/px/%s.png" % name)
		_icons[name] = _scaled(img.get_region(img.get_used_rect()))
	return _icons[name]


## The whole picture at art size, its empty border kept: a sheet of frames.
static func whole(name: String) -> Texture2D:
	return _scaled(_image(ART % name))


static func icon_rect(name: String) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.set_meta("px_icon", name)
	return fit(r, Vector2(16, 16))


## A shop row's picture, drawn straight on the paper (28x29 art from tools/bake_shop_icons.py).
static func tile(name: String) -> TextureRect:
	var r := icon_rect(name)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return fit(r, Vector2(28, 29))


## A line of stitching that fills the width left beside a heading, its whole stitches starting (or, `to_right`, ending) at the outer edge. `to_edge` fills the whole width, cutting the last stitch.
static func stitches(to_right := false, to_edge := false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.draw.connect(func():
		var t := icon("glass_rule")
		if to_edge:
			c.draw_texture_rect(t, Rect2(0, 0, c.size.x, t.get_height()), true)
			return
		var n := int(c.size.x / (8 * px()))
		var x0 := c.size.x - n * 8 * px() + 2 * px() if to_right else 0.0   # the last stitch's own gap hangs past the edge
		for i in n:
			c.draw_texture(t, Vector2(x0 + i * 8 * px(), 0)))
	c.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	return fit(c, Vector2(0, 2))


## `scroll` with its list fading out at an edge that hides more of it, instead of cutting a row in half: what the box draws is
## the mask its list shows through. `k` is the size of an art pixel, if not the UI's.
static func faded(scroll: ScrollContainer, k := 0) -> Control:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	box.add_child(scroll)
	var bar := scroll.get_v_scroll_bar()
	box.draw.connect(func():
		var p := float(k if k else px())
		var w := box.size.x - (bar.size.x if bar.visible else 0.0)
		var top := FADE if bar.value > 0.0 else 0
		var foot := FADE if bar.value < bar.max_value - bar.page - 1.0 else 0
		for i in FADE:   # in steps one art pixel deep
			var a := Color(1, 1, 1, (i + 0.5) / FADE)
			if top:
				box.draw_rect(Rect2(0, i * p, w, p), a)
			if foot:
				box.draw_rect(Rect2(0, box.size.y - (i + 1) * p, w, p), a)
		box.draw_rect(Rect2(0, top * p, w, box.size.y - (top + foot) * p), Color.WHITE)
		box.draw_rect(Rect2(w, 0, box.size.x - w, box.size.y), Color.WHITE))
	bar.value_changed.connect(func(_v): box.queue_redraw())
	bar.changed.connect(box.queue_redraw)
	return box


## A key cap.
static func key(text: String) -> KeyCap:
	return KeyCap.new(text)


## A key cap. It shows the key the player really has for `cap`, or the button on their controller, and follows when either changes (Keys).
class KeyCap extends PanelContainer:
	const WAYS := ["W", "A", "S", "D"]
	var cap := ""
	var at := ""        ## where the player would be (a key of Keys.PAD), "" for where they are
	var small := false  ## on the HUD, whose words keep their own size
	var fixed := false  ## the keyboard's key, whatever is in hand

	func _init(text: String, place := "") -> void:
		cap = text
		at = place
		theme_type_variation = "PxKey"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		paint()

	func _enter_tree() -> void:
		Keys.changed.connect(paint)
		paint()

	func _exit_tree() -> void:
		Keys.changed.disconnect(paint)

	func paint() -> void:
		var word := cap
		var art := ""
		visible = true
		if cap == "Mouse":
			art = Keys.button_art(Keys.RS) if Keys.pad else ""
		elif cap == "WASD" or cap == "W A S D" or cap == "A D":
			if Keys.pad:
				art = Keys.button_art(Keys.LS)
			else:
				word = "".join(Array((cap if " " in cap else "W A S D").split(" ")).map(func(c): return Keys.key_name(Keys.from_cap(c))))
				if cap != "WASD" or word.length() > 4:
					word = " ".join(Array((cap if " " in cap else "W A S D").split(" ")).map(func(c): return Keys.key_name(Keys.from_cap(c))))
		else:
			var key := Keys.from_cap(cap)
			var b: int = Keys.button(key, at) if Keys.pad and not fixed and key != KEY_NONE else -1
			if b >= 0:
				art = Keys.button_art(b)
				word = Keys.button_name(b)
				if b == Keys.LS and get_parent() and get_index() > 0:   # W, A, S, D side by side are one stick
					var before := get_parent().get_child(get_index() - 1) as KeyCap
					visible = before == null or before.cap not in WAYS
			elif key > 0 and Keys.real(key) != key:
				word = Keys.key_name(key)
			elif key == Keys.LMB and cap != "DRAG":
				art = "mouse"
		for c in get_children():
			remove_child(c)
			c.queue_free()
		if art == "":
			remove_theme_stylebox_override("panel")
			var l := PixelUi.label(word.capitalize() if word in ["SPACE", "ESC", "TAB", "ENTER", "SHIFT"] else word, "PxCap", HORIZONTAL_ALIGNMENT_CENTER)
			if small:
				l.add_theme_font_size_override("font_size", 8 * PixelUi.text_px())
			add_child(l)
		else:
			add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			var r := PixelUi.icon_rect(art)
			add_child(PixelUi.fit(r, Vector2(11, 14) if art == "mouse" else Vector2(13, 13)))


## What every button does: the pointer picks it, it ticks when picked, and pressed it dips.
static func wire(b: Button) -> void:
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_entered.connect(func():
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
		if not b.disabled:
			b.grab_focus())
	b.focus_entered.connect(func():
		if b.is_visible_in_tree():
			Sfx.play("ui_hover", null, 1.0, 1.0, "UI" if AudioServer.get_bus_index("UI") >= 0 else "SFX"))
	b.button_down.connect(func():   # a Button draws its focus box over the pressed one
		if not b.has_theme_stylebox_override("focus"):   # a button that draws itself (MenuWord) has its own, and keeps it
			b.add_theme_stylebox_override("focus", b.get_theme_stylebox("pressed")))
	b.button_up.connect(func():
		if b.get_theme_stylebox("focus") == b.get_theme_stylebox("pressed"):
			b.remove_theme_stylebox_override("focus"))


## Gold light behind a picked row, with its line, as on Biscuit's list.
static func glow_row(c: Control) -> void:
	var p := px()
	c.draw_rect(Rect2(0, 0, c.size.x, c.size.y - p), Color(GOLD, 0.26))
	c.draw_rect(Rect2(0, c.size.y - p, c.size.x, p), Color(GOLD, 0.8))


## Draws a box from the art in `ci`, `r` in art pixels: for controls that draw themselves.
static func draw_art(ci: CanvasItem, art: String, r: Rect2, l: int, t: int, rt: int, b: int) -> void:
	_box(art, l, t, rt, b, Vector4.ZERO).draw(ci.get_canvas_item(), Rect2(r.position.round() * px(), r.size.round() * px()))


# --- the art ---------------------------------------------------------------------------------------

static func _image(path: String) -> Image:
	var img := (load(path) as Texture2D).get_image().duplicate() as Image   # headless, get_image() is the texture's own image, not a copy
	if img.is_compressed():
		img.decompress()
	return img


static func _scaled(img: Image, k := px()) -> ImageTexture:
	var i := img.duplicate() as Image
	i.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(i)


## A nine-patch from the art at `k` screen pixels an art pixel, for art drawn somewhere other than the window (a SubViewport).
static func box_at(art: String, l: int, t: int, r: int, b: int, k: int) -> StyleBoxTexture:
	var id := "%s@%d" % [art, k]
	if not _fixed.has(id):
		var img := _image(ART % art)
		img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
		var sb := StyleBoxTexture.new()
		sb.texture = ImageTexture.create_from_image(img)
		sb.texture_margin_left = l * k
		sb.texture_margin_top = t * k
		sb.texture_margin_right = r * k
		sb.texture_margin_bottom = b * k
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_fixed[id] = sb
	return _fixed[id]


## A nine-patch from the art: l, t, r, b art pixels stay whole, the middle repeats. `m` is the padding, left top right bottom.
static func _box(art: String, l: int, t: int, r: int, b: int, m: Vector4) -> StyleBoxTexture:
	var p := px()
	if p != _icon_px:
		_art.clear()
	if not _art.has(art):
		_art[art] = _scaled(_image(ART % art))
	var sb := StyleBoxTexture.new()
	sb.texture = _art[art]
	sb.texture_margin_left = l * p
	sb.texture_margin_top = t * p
	sb.texture_margin_right = r * p
	sb.texture_margin_bottom = b * p
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.content_margin_left = m.x * p
	sb.content_margin_top = m.y * p
	sb.content_margin_right = m.z * p
	sb.content_margin_bottom = m.w * p
	return sb
