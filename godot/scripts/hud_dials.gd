class_name HudDials
extends HBoxContainer
## The car's HUD in the chase view, bottom left: a snowy wooden speedometer (0-80 mph, the reading under it) and a small
## fuel gauge (E to F, how full under it). The faces are baked (`dial_speed`, `dial_fuel`, `dial_fuel_low`,
## tools/bake_ui_art.py); the needles are drawn here. The speedometer's trembles over FAST mph; under FUEL_WARN % the can
## blinks red and its needle shivers.

const MPH := 80.0        ## the last mark: car_cockpit.gd's DIAL_MPH
const FAST := 50.0
const FUEL_WARN := 20.0
const FACE := 61         ## art pixels across; the fuel gauge's is 41. Both have 3 rows of snow over them and 1 of shadow
const FUEL_FACE := 41
const NEEDLE := Color("#C8423A")
const NEEDLE_LO := Color("#8A2A2C")

var speed_word: PixelHud.Words
var fuel_word: PixelHud.Words
var _speed: Control
var _fuel: Control
var _k := Vector2i.ZERO
var _mph := 0.0
var _tank := 100.0
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build()
	PixelHud.backing(self)


func _build() -> void:
	_k = PixelHud.sizes()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_theme_constant_override("separation", 4 * PixelUi.px())
	var a := _dial(FACE, _draw_speed)
	_speed = a[0]
	speed_word = a[1]
	var b := _dial(FUEL_FACE, _draw_fuel)
	_fuel = b[0]
	fuel_word = b[1]


func _dial(face: int, painter: Callable) -> Array:
	var p := PixelUi.px()
	var col := PixelHud.column(2)
	col.alignment = BoxContainer.ALIGNMENT_END
	add_child(col)
	var d := Control.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.custom_minimum_size = Vector2(face, face + 4) * p
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	d.draw.connect(painter)
	col.add_child(d)
	var w := PixelHud.text("")
	w.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(w)
	return [d, w]


func _process(dt: float) -> void:
	if modulate.a <= 0.0:
		return
	for car in get_tree().get_nodes_in_group("player_car"):
		if car.driving:
			show_at(absf(car.forward_speed()) * 2.23694, float(GameState.g.get("carFuel", 1.0)) * 100.0, dt)
	reset_size()
	var p := PixelUi.px()
	position = Vector2(6 * p, floorf((get_viewport_rect().size.y - size.y) / p) * p - 6 * p)


## The car's speed and how full its tank is (%); the needles ease to them.
func show_at(mph: float, tank: float, dt: float) -> void:
	_t += dt
	if _k != PixelHud.sizes():
		_build()
	_mph = lerpf(_mph, mph, minf(1.0, dt * 6.0))
	_tank = lerpf(_tank, tank, minf(1.0, dt * 6.0))
	speed_word.text = "%d mph" % roundi(mph)
	fuel_word.text = "%d%%" % roundi(tank)
	fuel_word.color = PixelUi.BERRY_HI if tank < FUEL_WARN else PixelUi.CREAM
	_speed.queue_redraw()
	_fuel.queue_redraw()


static func _dot(ci: Control, x: int, y: int, c: Color, w := 1, h := 1) -> void:
	var p := PixelUi.px()
	ci.draw_rect(Rect2(x * p, y * p, w * p, h * p), c)


func _draw_speed() -> void:
	_speed.draw_texture(PixelUi.icon("dial_speed"), Vector2.ZERO)
	var c := FACE / 2
	var shake := 0.012 * signf(sin(_t * 40.0)) if _mph > FAST else 0.0
	_needle(_speed, c, 3 + c, deg_to_rad(225.0 - 270.0 * clampf(_mph / MPH + shake, 0.0, 1.0)), 19)


func _draw_fuel() -> void:
	var low := _tank < FUEL_WARN
	_fuel.draw_texture(PixelUi.icon("dial_fuel_low" if low and fmod(_t, 0.9) < 0.5 else "dial_fuel"), Vector2.ZERO)
	var c := FUEL_FACE / 2
	var shake := 0.02 * signf(sin(_t * 22.0)) if low else 0.0
	_needle(_fuel, c, 3 + c, deg_to_rad(200.0 - 220.0 * clampf(_tank / 100.0 + shake, 0.0, 1.0)), 11)


## A red needle on a brass hub at (cx, cy), `a` anticlockwise from the right, `n` art pixels long: three wide by the hub,
## then two, then a point.
static func _needle(ci: Control, cx: int, cy: int, a: float, n: int) -> void:
	var d := Vector2(cos(a), -sin(a))
	var side := Vector2i(0, 1) if absf(d.x) > absf(d.y) else Vector2i(1, 0)
	for i in range(-3, n):
		var at := Vector2i((d * i).round()) + Vector2i(cx, cy)
		if i < n - 4:   # tapers to one pixel
			_dot(ci, at.x + side.x, at.y + side.y, NEEDLE_LO)
		if i < n / 2:
			_dot(ci, at.x - side.x, at.y - side.y, PixelUi.BERRY_HI)
		_dot(ci, at.x, at.y, NEEDLE)
	_dot(ci, cx - 2, cy - 1, PixelUi.OUTLINE, 5, 3)
	_dot(ci, cx - 1, cy - 2, PixelUi.OUTLINE, 3, 5)
	_dot(ci, cx - 1, cy - 1, Color("#D9963F"), 3, 3)
	_dot(ci, cx - 1, cy - 1, PixelUi.GOLD_HI)

