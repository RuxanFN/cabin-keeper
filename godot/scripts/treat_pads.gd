class_name TreatPads
extends Control
## Shows the one CozyTreat pad that is up (skillet, bread, toast, pie, coffee, or the choice before one) and gives it the mouse.
## Its host (treats.gd, syrup_mill.gd) starts one with `open` and is called back with its result. Walk away and it is put down, nothing used up.

const HOLD := 0.55          ## a finished pad stays up this long

var pad: CozyTreat
var _at := Vector3.ZERO     ## the place it is played at, in the inn's coordinates
var _done: Callable
var _hold := 0.0
var _lh := 38.0
var host: Node3D             ## who has it (treats.gd, syrup_mill.gd): its `near` and `note`


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://ui/theme.tres")


func active() -> bool:
	return pad != null


func open(p: CozyTreat, at: Vector3, on_done: Callable) -> void:
	close()
	pad = p
	pad.big = true
	pad.heat = lerpf(0.6, 1.3, clampf((float(GameState.n.get("fire", 70.0)) - 20.0) / 80.0, 0.0, 1.0))
	_at = at
	_done = on_done
	_hold = HOLD
	Sfx.play("pad_open")


func close() -> void:
	if pad:
		pad.hide()
	pad = null


func _process(dt: float) -> void:
	if pad == null:
		return
	if not GameState.ui_open:
		pad.step(dt)
		if pad.done:
			_hold -= dt
			if _hold <= 0.0 or pad is CozyPick:
				var p := pad
				close()
				if not p is CozyPick:
					Sfx.play("pad_close")
				_done.call(p)   # may open the next one
		elif not host.near(_at, 2.6):
			close()
			host.note("You leave it for later.")
	queue_redraw()


func _draw() -> void:
	if pad == null:
		return
	if GameState.ui_open:
		pad.hide()
		return
	var dt := get_process_delta_time()
	pad.draw(dt)
	_lh = pad.present(self, dt, pad.label(), _lh)


func _input(e: InputEvent) -> void:
	if GameState.ui_open or pad == null:
		return
	if e is InputEventMouseMotion:
		pad.move(e.relative * float(GameState.settings.get("sens", 1.0)))
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			pad.press(e.pressed)
	elif e is InputEventKey and e.physical_keycode == KEY_E:
		if not e.echo:
			pad.press(e.pressed)
	else:
		return
	get_viewport().set_input_as_handled()   # the view does not turn, and the hotbar stays, while a pad is up
