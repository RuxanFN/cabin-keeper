class_name CarParts
extends Node3D
## The keeper's car's working parts (PR 147), a child of drive_car made in its `_ready`: headlights that come on at dusk,
## snow settling on the glass and the wipers clearing it, the hood (the engine under it is `car_engine.py`), the firewood
## crate rocking on the springs, supply crates on the roof rack, the name on the plates, and the paint (Decor's `car` and
## `cartrim` categories). The horn, rattles, radio, sticky door and breakdowns are car_trip.gd.

const HOOD_OPEN := 1.05          ## rad, Hood opens with +X rotation
const HOOD_TIME := 0.7
const STROKE := 1.5              ## s for one wiper stroke, up and back
const FRONT_SPAN := 1.5          ## rad the front blades sweep (their pivots turn the negative way)
const REAR_SPAN := 2.5
const SNOW_RATE := 0.02          ## glass snow per second at Snowfall.amt 1
const CARGO_MAX := 2
const PLATE_W := 0.36            ## m of plate the name may fill
const PLATE_H := 0.07
const NAME_MAX := 10
const GLASS := preload("res://shaders/car_glass.gdshader")

var car: VehicleBody3D
var model: Node3D
var hood: Node3D
var hood_open := false
var glass_snow := 0.0            ## on the panes outside the wiper fans, 0..1
var fresh := 0.0                 ## fallen inside the fans since the blade last passed
var old := 0.0                   ## what the blade has not reached yet this stroke
var wiping := false
var strokes := 0                 ## for the check
var _phase := 0.0                ## 0..1 through a stroke
var _wipers: Array = []          ## {node, rest, sign, span}
var _mats: Array[ShaderMaterial] = []
var _cargo: Node3D
var _tilt := Vector2.ZERO        ## the cargo crate's pitch, roll (rad)
var _tilt_v := Vector2.ZERO
var _last_v := Vector3.ZERO
var _slot: Node3D
var _roof: Array[Node3D] = []
var _plates: Array[Label3D] = []
var _light_t := 0.0
var _name_panel: CanvasLayer


func _ready() -> void:
	car = get_parent()
	model = car.get_node("Model")
	hood = model.find_child("Hood")
	_cargo = model.find_child("Cargo")
	_slot = model.find_child("CargoSlot")
	var front := [["WiperL", -1.0, FRONT_SPAN], ["WiperR", -1.0, FRONT_SPAN], ["WiperRear", 1.0, REAR_SPAN]]
	for w in front:
		var n: Node3D = model.find_child(w[0])
		if n:
			_wipers.append({"node": n, "rest": n.basis, "sign": w[1], "span": w[2]})
	_glass("Windshield", Vector2(1.28, 0.577), Vector2(0.08, 0.079), Vector2(0.61, 0.079), 2, 0.41, FRONT_SPAN)
	_glass("RearGlass", Vector2(1.2, 0.354), Vector2(0.6, 0.02), Vector2.ZERO, 1, 0.36, REAR_SPAN)
	_use(Vector3(0, 0.85, -2.05), 1.6, 0.3, _hood_label, func(_p): toggle_hood())
	_use(Vector3(0, 1.75, 1.95), 1.8, 0.0, _rack_label, func(_p): rack())
	_use(Vector3(0, 0.45, 2.0), 1.4, 0.0, func(): return "" if car.driving or GameState.ui_open else "E: name the car", func(_p): ask_name())
	for k in ["PlateTextF", "PlateTextR"]:
		var m: Node3D = model.find_child(k)
		if m:
			_plate(m, k == "PlateTextF")
	set_plate()
	place_roof()
	get_tree().call_group.call_deferred("decor", "apply")   # the paint, now the car is in its group


func _use(at: Vector3, r: float, h: float, label: Callable, fn: Callable) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = r
	u.pick_radius = 0.45
	u.pick_height = h
	u.label = label
	u.used.connect(fn)
	add_child(u)
	return u


# --- lights -------------------------------------------------------------------------------------------------------

## Dusk, the night, or weather you can't see through.
static func want_lights() -> bool:
	return NightClock.sky_hour() >= 19.4 or GameState.n.get("event", "") in ["fog", "blizzard"]


# --- glass and wipers ---------------------------------------------------------------------------------------------

func _glass(mesh: String, size: Vector2, p0: Vector2, p1: Vector2, wipers: int, blade: float, span: float) -> void:
	var mi := model.find_child(mesh) as MeshInstance3D
	if mi == null:
		return
	var m := ShaderMaterial.new()
	m.shader = GLASS
	for kv in [["size", size], ["pivot0", p0], ["pivot1", p1], ["wipers", wipers], ["blade", blade], ["span", span]]:
		m.set_shader_parameter(kv[0], kv[1])
	mi.material_override = m
	_mats.append(m)


func _wipe(dt: float) -> void:
	var gain := Snowfall.amt * SNOW_RATE * dt
	glass_snow = minf(1.0, glass_snow + gain)
	fresh = minf(1.0, fresh + gain)
	if not wiping and car.driving and (fresh > 0.04 or old > 0.04):
		wiping = true
		_phase = 0.0
		_stroke()
	if wiping:
		var was := _phase
		_phase += dt / STROKE
		if was < 0.5 and _phase >= 0.5:
			old = 0.0   # the blade is at the top: the whole fan is cleared
		if _phase >= 1.0:
			_phase = 0.0
			if car.driving and fresh > 0.04:
				_stroke()
			else:
				wiping = false
	var up := 0.5 - 0.5 * cos(_phase * TAU) if wiping else 0.0   # 0 at rest, 1 at the top
	var sweep := 0.0
	for w in _wipers:
		var a: float = w.span * up
		w.node.basis = w.rest * Basis(Vector3.UP, w.sign * a)
	sweep = up if _phase < 0.5 else 1.0   # how far round the blade has been this stroke, as a share of its span
	for m in _mats:
		m.set_shader_parameter("snow", glass_snow)
		m.set_shader_parameter("fresh", fresh)
		m.set_shader_parameter("old", old)
		m.set_shader_parameter("sweep", (sweep if wiping else 1.0) * float(m.get_shader_parameter("span")))   # parked: the whole fan has fresh snow


func _stroke() -> void:
	old = fresh
	fresh = 0.0
	strokes += 1
	Sfx.play("wiper", car.global_position + car.global_basis.z * -0.4 + Vector3.UP, 0.45, randf_range(0.95, 1.05))


# --- hood -------------------------------------------------------------------------------------------------------

func _hood_label() -> String:
	if car.driving or GameState.ui_open:
		return ""
	var t: String = car.trip.hood_label() if car.trip else ""
	if t != "":
		return t
	return "E: shut the hood" if hood_open else "E: open the hood"


func toggle_hood() -> void:
	if car.trip and car.trip.hood_use():
		return
	set_hood(not hood_open)


func set_hood(open: bool, instant := false) -> void:
	if hood == null or open == hood_open:
		return
	hood_open = open
	if instant:
		hood.rotation.x = HOOD_OPEN if open else 0.0
		return
	var tw := create_tween()
	tw.tween_property(hood, "rotation:x", HOOD_OPEN if open else 0.0, HOOD_TIME * (1.0 if open else 0.6)) \
		.set_trans(Tween.TRANS_SINE if open else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	if open:
		Sfx.play("creak", hood.global_position, 0.6, 0.8)
	else:
		tw.tween_callback(func(): Sfx.play("thud", hood.global_position, 0.7, 0.9))


# --- the cargo crate on its springs -------------------------------------------------------------------------------

func _rock(dt: float) -> void:
	if _cargo == null or dt <= 0.0:
		return
	var v := car.linear_velocity
	var acc := car.global_basis.inverse() * ((v - _last_v) / dt)
	_last_v = v
	# the crate leans back as the car pulls away (+Z is back) and out of a turn; a stiff, well damped spring
	var want := Vector2(clampf(acc.z * 0.012, -0.08, 0.08), clampf(-acc.x * 0.012, -0.08, 0.08))
	_tilt_v += ((want - _tilt) * 140.0 - _tilt_v * 9.0) * dt
	_tilt += _tilt_v * dt
	_cargo.rotation = Vector3(_tilt.x, 0, _tilt.y)


# --- supply crates on the roof ------------------------------------------------------------------------------------

func cargo() -> int:
	return int(GameState.g.get("carCargo", 0))


func _visitors() -> Node:
	return get_tree().get_first_node_in_group("visitors")


func _rack_label() -> String:
	if car.driving or GameState.ui_open:
		return ""
	var holding: bool = GameState.n.get("crate", false) == true
	if holding:
		return "E: load the crate on the roof" if cargo() < CARGO_MAX else "The roof rack is full"
	if cargo() > 0:
		var v := _visitors()
		if v and v.carrying_anything():
			return "Crates on the roof · your hands are full"
		return "E: lift a crate down"
	return ""


## E at the back: a crate in your arms goes up on the rack, otherwise one comes down into them.
func rack() -> bool:
	var n := GameState.n
	if n.get("crate", false) == true:
		if cargo() >= CARGO_MAX:
			return false
		n["crate"] = false
		GameState.g["carCargo"] = cargo() + 1
		Sfx.play("wood", _slot.global_position if _slot else null, 0.7)
	elif cargo() > 0:
		var v := _visitors()
		if v and v.carrying_anything():
			return false
		GameState.g["carCargo"] = cargo() - 1
		n["crate"] = true
		Sfx.play("pickup", _slot.global_position if _slot else null, 0.7)
	else:
		return false
	GameState.save_game()
	place_roof()
	return true


func place_roof() -> void:
	for c in _roof:
		c.queue_free()
	_roof.clear()
	if _slot == null:
		return
	var y := 0.0
	for i in mini(cargo(), CARGO_MAX):
		var m := Hands.clone_item("Item_shipcrate")
		if m == null:
			return
		_slot.add_child(m)
		m.position = Vector3(0, y, 0)
		m.rotation.y = 0.12 * (1 - 2 * (i % 2))   # stacked a little askew, as you'd sling them up
		y += _height(m)
		_roof.append(m)


static func _height(n: Node3D) -> float:
	var top := 0.0
	for mi in InnDress.meshes(n):
		var b: AABB = mi.get_aabb()
		top = maxf(top, b.end.y * mi.scale.y)
	return top if top > 0.05 else 0.32


# --- the name on the plates ---------------------------------------------------------------------------------------

func _plate(marker: Node3D, front: bool) -> void:
	var l := Label3D.new()
	l.font = UiStyle.font(UiStyle.PIXEL, 64)
	l.font_size = 64
	l.outline_size = 0
	l.modulate = Color(0.16, 0.12, 0.1)
	l.shaded = true
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	marker.add_child(l)
	# face out of the plate: the front one looks along the car's -Z, the rear along +Z (a Label3D shows its +Z side)
	var want := Basis(Vector3.UP, PI) if front else Basis.IDENTITY
	l.basis = (marker.global_basis.orthonormalized().inverse() * car.global_basis.orthonormalized()) * want
	l.position = l.basis * Vector3(0, 0, 0.004)
	_plates.append(l)


func car_name() -> String:
	return String(GameState.g.get("carName", ""))


func set_plate() -> void:
	var t := car_name().to_upper()
	for l in _plates:
		l.text = t
		var w := l.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x if t != "" else 1.0
		l.pixel_size = minf(PLATE_W / maxf(w, 1.0), PLATE_H / float(l.font_size))


## A small cream-on-dark panel with one line to type the car's name into (10 letters, Enter keeps it, Esc leaves it).
func ask_name() -> void:
	if _name_panel or GameState.ui_open:
		return
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var bd := UiStyle.backdrop()
	bd.set_anchors_preset(Control.PRESET_CENTER)
	bd.custom_minimum_size = Vector2(520, 220)
	bd.position = -bd.custom_minimum_size / 2.0
	root.add_child(bd)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(360, 0)
	box.position = Vector2(-180, -60)
	root.add_child(box)
	var title := UiStyle.label(UiStyle.PIXEL, 15, UiStyle.GOLD, 0.1)
	title.text = "NAME THE CAR"
	box.add_child(title)
	var line := LineEdit.new()
	line.max_length = NAME_MAX
	line.text = car_name()
	line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 22))
	line.add_theme_font_size_override("font_size", 22)
	line.add_theme_color_override("font_color", UiStyle.CREAM)
	line.add_theme_color_override("caret_color", UiStyle.GOLD)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiStyle.BAR, 0.85)
	sb.border_color = Color(UiStyle.CREAM, 0.3)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	for s in ["normal", "focus"]:
		line.add_theme_stylebox_override(s, sb)
	box.add_child(line)
	var hint := UiStyle.label(UiStyle.PIXEL, 11, Color(UiStyle.CREAM, 0.7), 0.06)
	hint.text = "ENTER  KEEP IT    ESC  NEVER MIND"
	box.add_child(hint)
	_name_panel = layer
	line.text_submitted.connect(func(t: String): _close_name(t))
	line.gui_input.connect(func(e: InputEvent):
		if e.is_action_pressed("ui_cancel"):
			line.accept_event()
			_close_name.call_deferred(null))
	line.grab_focus.call_deferred()
	line.caret_column = line.text.length()


func _close_name(t) -> void:
	if _name_panel == null:
		return
	if t is String:
		name_car(t)
	_name_panel.queue_free()
	_name_panel = null
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func name_car(t: String) -> void:
	t = t.strip_edges().substr(0, NAME_MAX)
	GameState.g["carName"] = t
	GameState.save_game()
	set_plate()
	if t != "":
		get_tree().call_group("hud", "note", "The car is called %s now. It suits her." % t)


# --- every frame --------------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_rock(dt)


func _process(dt: float) -> void:
	_wipe(dt)
	_light_t -= dt
	if car.driving and _light_t <= 0.0:   # dusk can fall on the drive
		_light_t = 1.0
		if want_lights() != car.lights_on:
			car._set_lights(want_lights())
