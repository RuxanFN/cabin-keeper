class_name HudCarKeys
extends VBoxContainer
## Top middle while you drive, in either view: "Show controls", and under it what every key in the car does once K has opened it
## (Kevin, 2027-01-01). Stays as you left it (`settings.car_keys`); shut, the line fades
## STAY seconds after you got in or shut it, and K works all the same. A controller has no button left for it, so there it stays away.

const COLS := 4
const STAY := 10.0   ## s
const FADE := 1.0

var _sig := ""
var _t := 0.0   ## s the shut line has been up


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


static func toggle() -> void:
	GameState.settings.car_keys = not GameState.settings.get("car_keys", false)
	GameState.save_settings()
	Sfx.play("ui_switch", null, 1.0, 1.08 if GameState.settings.car_keys else 0.89)


## Every frame, from hud.gd. `clear`: no menu or the like over the picture.
func show_when(driving: bool, clear: bool, dt: float) -> void:
	var open: bool = GameState.settings.get("car_keys", false)
	if not driving or open:
		_t = 0.0
	elif clear:
		_t += dt
	modulate.a = clampf((STAY + FADE - _t) / FADE, 0.0, 1.0)
	visible = driving and clear and not Keys.pad and modulate.a > 0.0
	if not visible:
		return
	var sig := "%s|%s|%s" % [open, PixelHud.sizes(), GameState.g.get("hasMap", false)]
	if sig != _sig:
		_sig = sig
		_fill(open)
	reset_size()
	var p := PixelUi.px()
	position = Vector2(roundf((PixelHud.area(self).x - size.x) / 2.0 / p), PixelHud.MARGIN) * p


func _fill(open: bool) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var p := PixelUi.px()
	add_theme_constant_override("separation", 6 * p)
	var head := _pair("K", "Hide controls" if open else "Show controls")
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(head)
	if not open:
		return
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 10 * p)
	grid.add_theme_constant_override("v_separation", 3 * p)
	add_child(grid)
	var keys: Array = SettingsPanel.KEYS.filter(func(g): return g[0] == "Driving")[0][1]   # the Keys tab's own list
	for k in [["WASD", "drive"]] + keys + ([["M", "map"]] if GameState.g.get("hasMap", false) else []):
		if k[0] in ["K", "C"]:   # K stands above, C beside Z
			continue
		var pair := _pair(k[0], "Signals" if k[0] == "Z" else k[1].left(1).to_upper() + k[1].substr(1))
		if k[0] == "Z":
			var c := PixelHud.key("C")
			pair.add_child(c)
			pair.move_child(c, 1)
		grid.add_child(pair)


func _pair(cap: String, what: String) -> HBoxContainer:
	var h := PixelHud.row(4)
	h.add_child(PixelHud.key(cap))
	h.add_child(PixelHud.text(what))
	return h
