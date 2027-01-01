class_name RankPic
extends Control
## The cabin as its name has it (Rank), moving: smoke, lights, snow. assets/ui/rank/cabin_1..8.png are 32 frames of 384 x 176, four to a row, and loop
## (tools/cabin_art/art.py). This one is for the ledger: 192 x 84 art pixels in a cream frame, twice as fine as the page.

const SIZE := Vector2(384, 176)
const FRAMES := 32
const FPS := 10.0

var rank := 0
var _at := -1


static func path(r: int) -> String:
	return "res://assets/ui/rank/cabin_%d.png" % (r + 1)


## Reads the pictures on another thread, ahead of the morning.
static func ahead(ranks: Array) -> void:
	for r in ranks:
		if r >= 0 and r < Rank.LIST.size() and not ResourceLoader.has_cached(path(r)):
			ResourceLoader.load_threaded_request(path(r))


static func sheet(r: int) -> Texture2D:
	if ResourceLoader.load_threaded_get_status(path(r)) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
		return ResourceLoader.load_threaded_get(path(r))
	return load(path(r))


static func frame_at(t: float) -> Rect2:
	var f := int(t * FPS) % FRAMES
	return Rect2(Vector2(f % 4, f / 4) * SIZE, SIZE)


func _init(r: int) -> void:
	rank = r
	mouse_filter = MOUSE_FILTER_IGNORE
	PixelUi.fit(self, Vector2(196, 88))
	draw.connect(func():
		var k := PixelUi.px()
		draw_rect(Rect2(0, 0, 196 * k, 88 * k), PixelUi.WOOD)
		draw_rect(Rect2(k, k, 194 * k, 86 * k), Color("#FFF8E6")))
	var pic := ColorRect.new()
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	pic.set_anchors_preset(PRESET_FULL_RECT)
	add_child(pic)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """shader_type canvas_item;
uniform sampler2D sheet : filter_linear;
uniform vec4 part;   // x, y, width and height in the sheet's pixels
void fragment() {   // hard pixels, and even ones where they are not a whole number of the screen's
	vec2 at = part.xy + UV * part.zw;
	vec2 near = floor(at + 0.5);
	at = near + clamp((at - near) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5);
	at = clamp(at, part.xy + 0.5, part.xy + part.zw - 0.5);
	COLOR = texture(sheet, at / vec2(textureSize(sheet, 0)));
}"""
	m.set_shader_parameter("sheet", sheet(r))
	pic.material = m
	resized.connect(func():
		var k := PixelUi.px()
		pic.offset_left = 2 * k
		pic.offset_top = 2 * k
		pic.offset_right = 194 * k - size.x
		pic.offset_bottom = 86 * k - size.y)
	_step(m)


func _process(_dt: float) -> void:
	_step(get_child(0).material)


func _step(m: ShaderMaterial) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var f := int(t * FPS)
	if f != _at:
		_at = f
		var r := frame_at(t)
		m.set_shader_parameter("part", Vector4(r.position.x, r.position.y + 4, 384, 168))


## The bar to the next name, `w` x 14 art pixels at `at`, drawn on `ci`: gold up to `was`, brighter on to `share`, in eight parts.
static func bar(ci: CanvasItem, at: Vector2, w: int, was: float, share: float, hot := false) -> void:
	var k := PixelUi.px()
	var rows := func(x: int, y: int, wide: int, tall: int, c: Color, hi: Color, lo: Color):
		for j in tall:
			var cut: int = [2, 1][mini(j, tall - 1 - j)] if mini(j, tall - 1 - j) < 2 else 0
			if wide > cut * 2:
				ci.draw_rect(Rect2(at + Vector2(x + cut, y + j) * k, Vector2(wide - cut * 2, 1) * k), hi if j == 0 else lo if j == tall - 1 else c)
	rows.call(0, 0, w, 14, Color("#6B3B26"), Color("#6B3B26"), Color("#6B3B26"))
	rows.call(1, 1, w - 2, 12, Color("#D9BF92"), Color("#BFA070"), Color("#D9BF92"))
	var full := roundi((w - 2) * share)
	if hot:
		rows.call(1, 1, full, 12, Color("#FFE9A8"), Color("#FFF6DC"), Color("#E8B96B"))
	else:
		rows.call(1, 1, full, 12, Color("#F6D08A"), Color("#FFF6DC"), Color("#C98A3E"))
		rows.call(1, 1, mini(full, roundi((w - 2) * was)), 12, Color("#E8A23C"), Color("#F6DFAE"), Color("#A86F38"))
	for i in range(1, 8):
		ci.draw_rect(Rect2(at + Vector2(1 + i * (w - 2) / 8, 2) * k, Vector2(1, 10) * k), Color(0.35, 0.2, 0.12, 0.28))
