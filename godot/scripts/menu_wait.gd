class_name MenuWait
extends Control
## Where the splash's dive comes out: the menu's own view, with its logo, while the real one loads behind it (curtain_show.gd draws it).
## A picture of the title for its weather (`-- --title --menu-picture`, tools/menu_picture.gd) with live snow over it, and "Loading" where
## the menu's first word will be. The live title then comes through from the same spot. It must not name a heavy script.

const PICTURE := "res://assets/splash/menu_%s.webp"
const LENS := 62.0           ## the picture's height, degrees: wider than the menu's, for the dive to come in from
const MENU_LENS := 52.0      ## title.gd _drift
const DIVE := 2.5            ## s the dive takes to come to rest
const SNOW := {"clear": Vector2(0.0, 0.0), "steady": Vector2(1.0, 12.0), "blizzard": Vector2(2.2, 260.0)}   ## how much, and the wind, px a second

var dive := -1.0             ## s since the splash let go of the picture; under 0 before
var _pic := TextureRect.new()
var _mat := ShaderMaterial.new()
var _logo := BiscuitLogo.new()
var _word := Control.new()
var _col := VBoxContainer.new()
var _tex: Texture2D
var _t := 0.0


static func name_of(weather: String) -> String:
	return PICTURE % (weather if weather else "steady")


## `saved`: there is a game to go on with, which makes the menu longer (title.gd _refresh_main).
func _init(weather: String, saved: bool) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.texture = load(name_of(weather)) if ResourceLoader.exists(name_of(weather)) else _plain()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mat.shader = load("res://shaders/menu_wait.gdshader")
	var snow: Vector2 = SNOW[weather if weather else "steady"]
	_mat.set_shader_parameter("snow", snow.x)
	_mat.set_shader_parameter("wind", snow.y)
	_pic.material = _mat
	add_child(_pic)
	add_child(UiStyle.title_shade())
	_col.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_col.add_theme_constant_override("separation", 0)
	add_child(_col)
	_col.add_child(_logo)
	_col.add_child(Control.new())
	var words := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 0) as VBoxContainer   # the menu's, unseen: they only keep its height
	words.self_modulate.a = 0.0
	_col.add_child(words)
	for i in 6 if saved else 5:
		var b := MenuWord.new("")
		b.note = "-" if saved and i == 0 else ""
		b.self_modulate.a = 0.0
		words.add_child(b)
	_word.draw.connect(_loading)
	_word.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	words.get_child(0).add_child(_word)
	_word.modulate.a = 0.0
	_logo.modulate.a = 0.0


## Only the night, where the picture is not there (the files were updated and Godot has not imported them yet).
static func _plain() -> Texture2D:
	var img := Image.create_empty(24, 10, false, Image.FORMAT_RGB8)
	img.fill(Boot.NIGHT)
	return ImageTexture.create_from_image(img)


func _process(dt: float) -> void:
	_t += dt
	_mat.set_shader_parameter("t", _t)
	if dive >= 0.0:
		dive += dt
		_logo.modulate.a = smoothstep(1.0, 1.6, dive)
		_word.modulate.a = smoothstep(1.3, 1.9, dive)
	var u := minf(1.0, maxf(0.0, dive) / DIVE)
	var near := tan(deg_to_rad(LENS / 2.0)) / tan(deg_to_rad(MENU_LENS / 2.0))
	var k := lerpf(1.0, near, 1.0 - pow(1.0 - u, 2.6))
	var art := _pic.texture.get_size()
	var s := art * maxf(size.y * k / art.y, size.x / art.x)   # a screen wider than the picture shows less of its height
	_pic.size = s
	_pic.position = (size - s) * 0.5
	BiscuitLogo.place(_col, _logo, _col.get_child(1), _col.get_child(2).get_children(), size)
	_word.queue_redraw()


## "Loading" and its dots, one after another.
func _loading() -> void:
	var p := PixelUi.px()
	if _tex == null:
		_tex = PixelUi.big_letters("Loading", PixelUi.CREAM, PixelUi.CREAM_HI, PixelUi.OUTLINE)
	var row := MenuWord.step(MenuWord.screen().y)
	var at := Vector2(floorf(BiscuitLogo.SIZE.x / 2.0), floorf(row / 2.0)) - Vector2(floorf((_tex.get_width() / p + 20) / 2.0), MenuWord.LETTERS / 2)
	_word.draw_texture(_tex, at * p)
	for i in 3:
		if fmod(_t, 2.0) > (i + 1) * 0.5:
			var d := at + Vector2(_tex.get_width() / p + 3 + i * 6, MenuWord.LETTERS - 5)
			_word.draw_rect(Rect2(d * p, Vector2(4, 4) * p), PixelUi.OUTLINE)
			_word.draw_rect(Rect2((d + Vector2.ONE) * p, Vector2(2, 2) * p), PixelUi.CREAM)
