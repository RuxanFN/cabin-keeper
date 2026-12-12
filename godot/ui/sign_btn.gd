class_name SignBtn
extends Button
## The title's Continue: a pixel-art sign hung on two chains under the CABIN KEEPER logo, drawn on a pixel grid in the
## logo's own palette (its outline, wood, highlight, snow and lettering colours), so it reads as part of the logo.
## Two planks: the word in 5x7 pixel capitals on the top one, the run it continues (NIGHT n, a coin and the coins) in 3x5
## on the lower one, a cap of snow along the top. Drawn into a small Image and shown scaled up unsmoothed, like the logo.
## Animation: it sways on its chains like the logo. Selected (focus or hover) its outline goes amber, it swings out with a
## creak and shakes a few pixels of snow off; pressed, it is tugged down on its chains, bounces back and drops more snow.

const OUTLINE := Color("#2E1E1A")
const WOOD := Color("#8A5A3C")
const WOOD_HI := Color("#A87650")
const WOOD_LO := Color("#5E3A27")
const GRAIN := Color("#7A4E34")
const SHADOW := Color(0.07, 0.04, 0.03, 0.55)   # the logo's drop shadow, #120A08 at .55
const SNOW := Color("#F7FBFF")
const SNOW_LO := Color("#C9D6E6")
const IRON := Color("#4B3A35")
const IRON_HI := Color("#7A6560")
const CREAM := Color("#FFF1DC")
const GOLD := Color("#FFC983")
const LIT := Color("#FFC983")   # the outline when selected

const W := 66        ## board width in sign pixels (outline included)
const CH := 13       ## chain rows above the snow
const T0 := CH + 2   ## the board's top outline row
const H := T0 + 22   ## image height: board, bottom outline and the drop shadow
const CHAIN_X := [12, 53]

# 5x7 capitals for the word, 3x5 for the lower line: rows top-down, "#" is ink
const BIG := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###."],
	"I": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
	"N": ["#...#", "##..#", "#.#.#", "#.#.#", "#..##", "#...#", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
}
const SMALL := {
	"N": ["##.", "#.#", "#.#", "#.#", "#.#"], "I": ["###", ".#.", ".#.", ".#.", "###"], "G": [".##", "#..", "#.#", "#.#", ".##"],
	"H": ["#.#", "#.#", "###", "#.#", "#.#"], "T": ["###", ".#.", ".#.", ".#.", ".#."],
	"0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"], "2": ["##.", "..#", ".#.", "#..", "###"],
	"3": ["##.", "..#", ".#.", "..#", "##."], "4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "##.", "..#", "##."],
	"6": [".##", "#..", "###", "#.#", "###"], "7": ["###", "..#", ".#.", ".#.", ".#."], "8": ["###", "#.#", "###", "#.#", "###"],
	"9": ["###", "#.#", "###", "..#", "##."],
}
const COIN := [".###.", "#####", "##.##", "#####", ".###."]

var px := 4          ## screen pixels per sign pixel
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


## `w`: the logo's width on screen. A sign pixel is about half a logo pixel, so CONTINUE fits a board about half the
## logo's width.
func _init(word: String, w: float) -> void:
	px = maxi(2, floori(w / 128.0))
	text = word   # kept for focus, accessibility and the checks; the sign paints it
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(W * px, (H - CH) * px)   # the chains hang above the button's box
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_art = TextureRect.new()
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.size = Vector2(W + 1, H) * px
	_art.position = Vector2(0, -CH * px)
	_art.pivot_offset = Vector2((CHAIN_X[0] + CHAIN_X[1]) * 0.5 * px, 0)   # it hangs from the middle of its chains
	add_child(_art)
	_snow = CPUParticles2D.new()   # pixels of snow shaken off the top edge
	_snow.emitting = false
	_snow.one_shot = true
	_snow.amount = 24
	_snow.lifetime = 1.1
	_snow.explosiveness = 0.9
	_snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_snow.emission_rect_extents = Vector2(W * 0.45 * px, px)
	_snow.position = Vector2(W * 0.5 * px, (T0 - 1) * px)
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


func _process(dt: float) -> void:
	var key := "%s|%d|%d" % [text, night, coins]
	if key != _drawn:
		_drawn = key
		_img_off = ImageTexture.create_from_image(_paint(false))
		_img_on = ImageTexture.create_from_image(_paint(true))
	_art.texture = _img_on if _sel else _img_off
	_t += dt
	dt = minf(dt, 0.05)
	_swing_v += (-_swing * 15.0 - _swing_v * 1.4) * dt   # a pendulum about 1.6 s long: it settles in a few swings
	_swing += _swing_v * dt
	_drop_v += (-_drop * 140.0 - _drop_v * 9.0) * dt
	_drop += _drop_v * dt
	_art.rotation = sin(_t * 0.63) * 0.012 + _swing   # the logo's own sway, plus the swing
	_art.position.y = -CH * px + roundf(_drop / px) * px   # moves in whole sign pixels


# --- the pixel art ----------------------------------------------------------------------------------

func _paint(lit: bool) -> Image:
	var img := Image.create(W + 1, H, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7   # the same grain and snow every time
	var b0 := T0           # top outline
	var mid := T0 + 11     # outline between the planks
	var b1 := T0 + 20      # bottom outline
	_rect(img, 2, b0 + 1, W - 1, b1 - b0 + 1, SHADOW)   # drop shadow, one pixel down and right, like the logo's
	for p in [[b0 + 1, mid - 1], [mid + 1, b1 - 1]]:   # planks: wood, a highlight row on top, a dark row below, grain
		_rect(img, 1, p[0], W - 2, p[1] - p[0] + 1, WOOD)
		_rect(img, 1, p[0], W - 2, 1, WOOD_HI)
		_rect(img, 1, p[1], W - 2, 1, WOOD_LO)
		for k in 5:
			_rect(img, rng.randi_range(3, W - 16), rng.randi_range(p[0] + 2, p[1] - 2), rng.randi_range(4, 12), 1, GRAIN)
		for x in [3, W - 4]:   # nail heads near each end
			img.set_pixel(x, p[0] + 2, OUTLINE)
			img.set_pixel(x, p[1] - 2, OUTLINE)
	var edge := LIT if lit else OUTLINE   # outline round the board; amber when selected
	_rect(img, 1, b0, W - 2, 1, edge)
	_rect(img, 1, b1, W - 2, 1, edge)
	_rect(img, 0, b0 + 1, 1, b1 - b0 - 1, edge)
	_rect(img, W - 1, b0 + 1, 1, b1 - b0 - 1, edge)
	_rect(img, 1, mid, W - 2, 1, OUTLINE)
	var word := text.to_upper()   # the word, centred on the top plank
	_glyphs(img, word, BIG, 5, (W - (word.length() * 6 - 1)) / 2, b0 + 3, CREAM)
	if night >= 0:   # the lower plank: NIGHT n on the left, a coin and the coins on the right, in gold
		_glyphs(img, "NIGHT %d" % night, SMALL, 3, 5, mid + 2, GOLD)
		var cs := str(coins)
		var cx := W - 5 - (cs.length() * 4 - 1)
		_glyphs(img, cs, SMALL, 3, cx, mid + 2, GOLD)
		for r in 5:
			for c in 5:
				if COIN[r][c] == "#":
					img.set_pixel(cx - 7 + c, mid + 2 + r, GOLD)
		img.set_pixel(cx - 5, mid + 4, WOOD_LO)   # the coin's hole
	for x in range(1, W - 1):   # snow on top: lumpy, one to three deep, shaded where it meets the wood, a few drips
		var h := 1 + rng.randi_range(0, 2) if x > 3 and x < W - 4 else 1
		for k in h:
			img.set_pixel(x, b0 - 1 - k, SNOW)
		if rng.randf() < 0.5:
			img.set_pixel(x, b0 - 1, SNOW_LO)
		if rng.randf() < 0.12:
			img.set_pixel(x, b0, SNOW)
	for cx in CHAIN_X:   # the chains: an open link, then one seen edge-on, down to an eye on the board's top edge
		for y in range(0, b0 - 2):
			match y % 4:
				0, 2:
					_rect(img, cx - 1, y, 3, 1, IRON)
					img.set_pixel(cx - 1, y, IRON_HI)
				1:
					img.set_pixel(cx - 1, y, IRON_HI)
					img.set_pixel(cx + 1, y, IRON)
				3:
					img.set_pixel(cx, y, IRON)
		_rect(img, cx - 1, b0 - 2, 3, 1, IRON)   # the eye
		img.set_pixel(cx - 1, b0 - 1, IRON)
		img.set_pixel(cx + 1, b0 - 1, IRON)
	return img


## Pixel letters from `font` (rows of "#"), each with a dark pixel under its strokes, like the logo's lettering.
func _glyphs(img: Image, s: String, font: Dictionary, gw: int, x: int, y: int, col: Color) -> void:
	for ch in s:
		var g = font.get(ch)
		if g != null:
			for r in g.size():
				for c in gw:
					if g[r][c] == "#":
						img.set_pixel(x + c, y + r, col)
						if r + 1 >= g.size() or g[r + 1][c] != "#":
							img.set_pixel(x + c, y + r + 1, WOOD_LO)
		x += gw + 1


func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), col)
