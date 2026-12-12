class_name SignBtn
extends Button
## The title's Continue: a pixel-art sign hung on two chains under the CABIN KEEPER logo, drawn on a pixel grid in the
## logo's own palette (its outline, wood, highlight, snow and lettering colours), so it reads as part of the logo.
## Two planks: the word in 5x7 pixel capitals on the top one, the run it continues (NIGHT n, a coin and the coins) in 3x5
## on the lower one, a cap of snow along the top. Drawn into a small Image and shown scaled up unsmoothed, like the logo.
## Animation: it sways on its chains like the logo. Selected (focus or hover) its word turns from CABIN's cream to KEEPER's gold, it swings out with a
## creak and shakes a few pixels of snow off; pressed, it is tugged down on its chains, bounces back and drops more snow.

const OUTLINE := Color("#2E1E1A")
const WOOD := Color("#8A5A3C")
const WOOD_HI := Color("#A87650")
const WOOD_LO := Color("#5E3A27")
const SHADOW := Color(0.07, 0.04, 0.03, 0.55)   # the logo's drop shadow, #120A08 at .55
const SNOW := Color("#F7FBFF")
const SNOW_LO := Color("#C9D6E6")
const IRON := Color("#4B3A35")
const IRON_HI := Color("#7A6560")
const CREAM := Color("#FFF1DC")      # CABIN's letters, and their top two rows
const CREAM_HI := Color("#FFFBF2")
const GOLD := Color("#FFC983")       # KEEPER's
const GOLD_HI := Color("#FFE7A8")
const COIN_LO := Color("#D9963F")

const ROPE := Color("#B88A5A")
const ROPE_HI := Color("#D9B27E")
const ROPE_LO := Color("#7E5A38")
const LEAF := Color("#3E6B3A")
const LEAF_HI := Color("#5E8F4A")
const BERRY := Color("#C8423A")
const BERRY_HI := Color("#F08A74")
# holly: two leaves and three berries, sitting on the snow
const HOLLY := [".##...##.", "#LL#.#Ll#", "#lll#llL#", ".#l#B#l#.", "..#bBb#..", "...###..."]

const CH := 12       ## rows of iron rod above the snow
const ROD_IN := 9    ## the rods' distance in from each end of the board

# The word in the logo's lettering: strokes two pixels thick, 7 rows, the top two lit (see CABIN and KEEPER in
# assets/cabin-logo.svg; C, A, N, I, E, K, P, R, B copied from it, the rest drawn to match).
const BIG := {
	"A": [".####.", "##..##", "##..##", "######", "##..##", "##..##", "##..##"],
	"B": ["#####.", "##..##", "##..##", "#####.", "##..##", "##..##", "#####."],
	"C": [".####.", "##..##", "##....", "##....", "##....", "##..##", ".####."],
	"E": ["######", "##....", "##....", "#####.", "##....", "##....", "######"],
	"G": [".####.", "##..##", "##....", "##.###", "##..##", "##..##", ".####."],
	"I": ["######", "..##..", "..##..", "..##..", "..##..", "..##..", "######"],
	"M": ["##...##", "###.###", "#######", "##.#.##", "##...##", "##...##", "##...##"],
	"N": ["##...##", "###..##", "####.##", "##.####", "##..###", "##...##", "##...##"],
	"O": [".####.", "##..##", "##..##", "##..##", "##..##", "##..##", ".####."],
	"T": ["######", "..##..", "..##..", "..##..", "..##..", "..##..", "..##.."],
	"U": ["##..##", "##..##", "##..##", "##..##", "##..##", "##..##", ".####."],
	"W": ["##...##", "##...##", "##...##", "##.#.##", "#######", "###.###", "##...##"],
	" ": ["..", "..", "..", "..", "..", "..", ".."],
}
# The lower line: a clean 4x6 with one-pixel strokes, its top row lit, a shade pixel under each stroke.
const SMALL := {
	"N": ["#..#", "##.#", "#.##", "#..#", "#..#", "#..#"], "I": ["###", ".#.", ".#.", ".#.", ".#.", "###"],
	"G": [".##.", "#...", "#.##", "#..#", "#..#", ".##."], "H": ["#..#", "#..#", "####", "#..#", "#..#", "#..#"],
	"T": ["###", ".#.", ".#.", ".#.", ".#.", ".#."], " ": ["..", "..", "..", "..", "..", ".."],
	"0": [".##.", "#..#", "#.##", "##.#", "#..#", ".##."], "1": [".#.", "##.", ".#.", ".#.", ".#.", "###"],
	"2": [".##.", "#..#", "..#.", ".#..", "#...", "####"], "3": ["###.", "...#", ".##.", "...#", "...#", "###."],
	"4": ["#..#", "#..#", "####", "...#", "...#", "...#"], "5": ["####", "#...", "###.", "...#", "...#", "###."],
	"6": [".##.", "#...", "###.", "#..#", "#..#", ".##."], "7": ["####", "...#", "..#.", ".#..", ".#..", ".#.."],
	"8": [".##.", "#..#", ".##.", "#..#", "#..#", ".##."], "9": [".##.", "#..#", "#..#", ".###", "...#", ".##."],
}
# a coin: dark rim, a lit upper left, a darker lower right
const COIN := ["..###..", ".#HHg#.", "#HHggo#", "#Hgggo#", "#ggggo#", ".#goo#.", "..###.."]

var px := 4          ## screen pixels per sign pixel
var lift := 0.0      ## how far (screen px) the art rides up out of the button's box, so the rods reach behind the logo
var night := -1      ## the run under the word; -1 leaves the lower plank bare
var coins := 0
var _img_off: ImageTexture
var _img_on: ImageTexture
var _art: TextureRect
var _snow: CPUParticles2D
var _sel := false
var _t := randf() * 10.0
var _swing := 0.0    ## sideways swing (radians) and its speed: a damped spring, kicked by select and press
var _swing_v := 0.0
var _drop := 0.0     ## how far the tug has pulled it down (screen px), with its spring
var _drop_v := 0.0
var _drawn := ""     ## what the images show, so they are only redrawn when it changes


## `w`: the logo's width on screen (the logo is 58 of its pixels wide). `up`: how far
## above the button's box the sign should reach, past the gap under the logo, so its rods go up behind it.
func _init(word: String, w: float, up := 0.0) -> void:
	px = maxi(2, roundi(w / 140.0))   # about 0.4 of a logo pixel: the board comes out about half the logo's width
	lift = up
	text = word   # kept for focus, accessibility and the checks; the sign paints it
	flat = true
	focus_mode = Control.FOCUS_ALL
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_art = TextureRect.new()
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_snow = CPUParticles2D.new()   # pixels of snow shaken off the top edge
	_snow.emitting = false
	_snow.one_shot = true
	_snow.amount = 24
	_snow.lifetime = 1.1
	_snow.explosiveness = 0.9
	_snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_snow.direction = Vector2(0, -1)
	_snow.spread = 70.0
	_snow.initial_velocity_min = 20.0 * px
	_snow.initial_velocity_max = 45.0 * px
	_snow.gravity = Vector2(0, 160.0 * px)
	_snow.scale_amount_min = px
	_snow.scale_amount_max = px
	_snow.color = SNOW
	_snow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.add_child(_snow)
	_repaint()
	focus_entered.connect(_set_sel.bind(true))
	focus_exited.connect(_set_sel.bind(false))
	mouse_entered.connect(grab_focus)
	pressed.connect(tug)


func _set_sel(on: bool) -> void:
	if on and not _sel and is_visible_in_tree():
		Sfx.play("creak_small", null, 0.25, 1.15, "UI" if AudioServer.get_bus_index("UI") >= 0 else "SFX")
		_swing_v += 0.16 * (1.0 if randf() < 0.5 else -1.0)
		_puff(8)
	_sel = on


## Pressed: pulled down on its chains, then it springs back up and swings, and snow falls off.
func tug() -> void:
	_drop_v += 70.0 * px
	_swing_v += 0.08
	_puff(24)


func _puff(n: int) -> void:
	_snow.amount = n
	_snow.restart()


## Redraws the sign when its word, night or coins change, and fits the button and the art to the new size: the button's
## box is the board (snow down), the rods hang above it.
func _repaint() -> void:
	var key := "%s|%d|%d" % [text, night, coins]
	if key == _drawn:
		return
	_drawn = key
	var off := _paint(false)
	_img_off = ImageTexture.create_from_image(off)
	_img_on = ImageTexture.create_from_image(_paint(true))
	var sz := Vector2(off.get_size()) * px
	_art.size = sz
	_art.pivot_offset = Vector2(sz.x * 0.5, 0)   # it hangs from the middle of its rods' tops
	custom_minimum_size = Vector2(sz.x, sz.y - CH * px - lift)
	_snow.emission_rect_extents = Vector2(sz.x * 0.42, px)
	_snow.position = Vector2(sz.x * 0.5, (CH + 1) * px)


func _top() -> float:
	return CH * px + lift


func _process(dt: float) -> void:
	_repaint()
	_art.texture = _img_on if _sel else _img_off
	_t += dt
	dt = minf(dt, 0.05)
	_swing_v += (-_swing * 15.0 - _swing_v * 1.4) * dt   # a pendulum about 1.6 s long: it settles in a few swings
	_swing += _swing_v * dt
	_drop_v += (-_drop * 140.0 - _drop_v * 9.0) * dt
	_drop += _drop_v * dt
	_art.rotation = sin(_t * 0.63) * 0.012 + _swing   # the logo's own sway, plus the swing
	_art.position.y = -_top() + roundf(_drop / px) * px   # moves in whole sign pixels


# --- the pixel art ----------------------------------------------------------------------------------

func _width(s: String, font: Dictionary) -> int:
	var w := -1
	for ch in s:
		w += (font[ch][0] as String).length() + 1 if font.has(ch) else 0
	return w


## The board in the logo's own way: a dark outline with a dark inner edge (`d`) down each side, a lit top row and a dark
## bottom row on each plank, flat wood between. Snow along the top as the logo has it: a white row with bumps poking up
## through a dark line. Hung on two ropes, a holly sprig on the snow, rounded bottom corners, a drop shadow down and right.
func _paint(lit: bool) -> Image:
	var word := text.to_upper()
	var low := "NIGHT %d" % night
	var cs := str(coins)
	var inner := maxi(_width(word, BIG) + 8, (_width(low, SMALL) + 4 + 7 + 2 + _width(cs, SMALL) + 6) if night >= 0 else 0)
	var w := inner + 4                    # outline and inner edge on each side
	var s0 := CH                          # snow: bump caps, bump row, full row
	var p1 := CH + 3                      # top plank: lit row, gap, 7 letter rows, two gaps, dark row
	var sep := p1 + 12                    # the outline between the planks
	var p2 := sep + 1                     # lower plank: lit row, gap, 6 rows, shade, dark row
	var bot := p2 + 10
	var img := Image.create(w + 1, bot + 2, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11   # the same snow every time
	_rect(img, 1, s0 + 2, w, bot - s0 - 1, SHADOW)   # the drop shadow, one pixel down and right
	var edge := OUTLINE   # dark always, like the logo's
	for pl in [[p1, sep - 1], [p2, bot - 1]]:
		_rect(img, 2, pl[0], w - 4, pl[1] - pl[0] + 1, WOOD)
		_rect(img, 2, pl[0], w - 4, 1, WOOD_HI)
		_rect(img, 2, pl[1], w - 4, 1, WOOD_LO)
		_rect(img, 1, pl[0], 1, pl[1] - pl[0] + 1, WOOD_LO)
		_rect(img, w - 2, pl[0], 1, pl[1] - pl[0] + 1, WOOD_LO)
	for x in range(3, w - 3):   # snow shading on the top plank's lit row, here and there, as on the logo
		if rng.randf() < 0.08:
			img.set_pixel(x, p1, SNOW_LO)
	_rect(img, 0, p1, 1, bot - p1, edge)
	_rect(img, w - 1, p1, 1, bot - p1, edge)
	_rect(img, 1, bot, w - 2, 1, edge)
	_rect(img, 1, sep, w - 2, 1, OUTLINE)
	# snow: a full white row on the board, a dark line over it with white bumps poking through, dark caps on the bumps
	_rect(img, 1, s0 + 2, w - 2, 1, SNOW)
	img.set_pixel(0, s0 + 2, edge)
	img.set_pixel(w - 1, s0 + 2, edge)
	_rect(img, 1, s0 + 1, w - 2, 1, OUTLINE)
	var x := 2 + rng.randi_range(0, 2)
	while x < w - 3:
		var bw := rng.randi_range(1, 2)
		_rect(img, x, s0 + 1, bw, 1, SNOW)
		_rect(img, x, s0, bw, 1, OUTLINE)
		x += bw + rng.randi_range(2, 5)
	# the word, centred on the top plank
	_glyphs(img, word, BIG, (w - _width(word, BIG)) / 2, p1 + 2, GOLD_HI if lit else CREAM_HI, GOLD if lit else CREAM, 2, false)   # selected: KEEPER's gold
	# the lower plank: NIGHT n on the left, a coin and the coins on the right
	if night >= 0:
		_glyphs(img, low, SMALL, 4, p2 + 2, GOLD_HI, GOLD, 1, true)
		var cx := w - 4 - _width(cs, SMALL)
		_glyphs(img, cs, SMALL, cx, p2 + 2, GOLD_HI, GOLD, 1, true)
		var ox := cx - 9
		for r in COIN.size():
			for c in (COIN[r] as String).length():
				var k: String = COIN[r][c]
				if k != ".":
					img.set_pixel(ox + c, p2 + 1 + r, {"#": OUTLINE, "H": GOLD_HI, "g": GOLD, "o": COIN_LO}[k])
	# rounded bottom corners
	for cx in [[0, 1], [w - 1, w - 2]]:
		img.set_pixel(cx[0], bot - 1, Color(0, 0, 0, 0))
		img.set_pixel(cx[1], bot, Color(0, 0, 0, 0))
		img.set_pixel(cx[1], bot - 1, edge)
	# two twisted ropes from above down to a knot on the snow
	for rx in [ROD_IN, w - 1 - ROD_IN]:
		for y in range(0, s0 + 1):
			img.set_pixel(rx - 1, y, ROPE_HI if y % 2 == 0 else ROPE)
			img.set_pixel(rx, y, ROPE if y % 2 == 0 else ROPE_LO)
			img.set_pixel(rx + 1, y, SHADOW)
		_rect(img, rx - 2, s0 + 1, 4, 1, ROPE_LO)   # the knot
		img.set_pixel(rx - 1, s0 + 1, ROPE)
	# a sprig of holly on the snow at the top left corner
	for r in HOLLY.size():
		for c in (HOLLY[r] as String).length():
			var k: String = HOLLY[r][c]
			if k != ".":
				img.set_pixel(2 + c, s0 - 2 + r, {"#": OUTLINE, "l": LEAF, "L": LEAF_HI, "b": BERRY, "B": BERRY_HI}[k])
	return img


## Letters from `font`, the top `hi_rows` rows in `hi`, the rest in `col`; `shade` puts a dark wood pixel under strokes.
func _glyphs(img: Image, s: String, font: Dictionary, x: int, y: int, hi: Color, col: Color, hi_rows: int, shade: bool) -> void:
	for ch in s:
		if not font.has(ch):
			continue
		var g: Array = font[ch]
		var gw := (g[0] as String).length()
		for r in g.size():
			for c in gw:
				if g[r][c] == "#":
					img.set_pixel(x + c, y + r, hi if r < hi_rows else col)
					if shade and (r + 1 >= g.size() or g[r + 1][c] != "#"):
						img.set_pixel(x + c, y + r + 1, WOOD_LO)
		x += gw + 1


func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), col)
