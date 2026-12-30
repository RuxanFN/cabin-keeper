class_name CatMeter
extends VBoxContainer
## The pick-up bar, centred under the crosshair: the cat, a pixel bar filling while E is held, and what to do.

var _bar: Control
var _f := 0.0
var _k := Vector2i.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_build()


func _build() -> void:
	_k = PixelHud.sizes()
	var p := PixelUi.px()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_theme_constant_override("separation", 2 * p)
	var top := PixelHud.row(3)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(top)
	top.add_child(PixelHud.cell("cat", 17))
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size = Vector2(100, 13) * p
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.draw.connect(func(): PixelHud.log_bar(_bar, _bar.size.x, _f, Color("#E08A3C")))
	top.add_child(_bar)
	var row := PixelHud.row(2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	row.add_child(PixelHud.text("Keep holding"))
	row.add_child(PixelHud.key("E"))
	row.add_child(PixelHud.text("to pick her up"))


func _process(_dt: float) -> void:
	if _k != PixelHud.sizes():
		_build()
	if not visible:
		return
	reset_size()
	var p := PixelUi.px()
	var vp := PixelHud.area(self)
	var z := PixelHud.zoom()
	scale = Vector2(z, z)
	texture_filter = PixelHud.filter()
	get_parent().material.set_shader_parameter("art", float(PixelHud.pixel()))
	position = Vector2(roundf((vp.x - size.x) / 2.0 / p) * p, roundf(vp.y * 0.72 / p) * p) * z


## 0..1 of the hold.
func set_fill(f: float) -> void:
	_f = clampf(f, 0.0, 1.0)
	if _bar:
		_bar.queue_redraw()
