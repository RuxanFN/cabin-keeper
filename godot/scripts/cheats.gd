class_name Cheats
extends CanvasLayer
## The cheat screen (1.0's #adminScreen): F9 opens it anywhere. "Free camera" (2.0 only) flies a camera loose from the keeper:
## WASD, Space/Ctrl up and down, Shift faster, the mouse looks; F9 or Esc lands back in the keeper's eyes.
## Installed once under the root by `Cheats.install()` (the splash does it), so it survives scene changes.

## id -> [label, enabled], in 1.0's #adminScreen order. A disabled one waits for its system (guests and porch visitors).
const LIST := [
	["max", "Max coins", true],
	["add", "+500 coins", true],
	["all", "Unlock every upgrade", true],
	["none", "Remove upgrades", true],
	["gifts", "Get every gift", true],
	["wood", "Fill firewood", true],
	["warm", "Warm everything", true],
	["soup", "Pot of food, ready", true],
	["guests", "Guests knock now", true],
	["frost", "Frost the windows", true],
	["stall", "Break down the car", true],
	["spawn", "Spawn a visitor", true],      # a regular traveler or a porch visitor (the named residents are not in the list yet)
	["morning", "Skip to morning", true],
	["night", "Jump to night", true],
	["time", "Set the time", true],
	["fly", "Free camera", true],
]
const D := preload("res://data/guests_data.gd")
const FLY_SPEED := 4.0   ## m/s; Shift is three times that

var _panel: Control
var _coins: Label
var _night: LineEdit
var _hour: SettingsPanel.TSlider
var _prev_ui := false


static func install(tree: SceneTree) -> void:
	if not tree.root.has_node("Cheats"):
		var c := Cheats.new()
		c.name = "Cheats"
		tree.root.add_child.call_deferred(c)


func _ready() -> void:
	layer = 90
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.theme = PixelUi.theme()
	_panel.visible = false
	add_child(_panel)
	_panel.add_child(UiStyle.wash(Vector2(0.5, 0.48), Vector2(0.6, 0.85), Color(0.055, 0.035, 0.027, 0.86), Color(0.055, 0.035, 0.027, 0.66), Color(0.055, 0.035, 0.027, 0.42), 0.55))   # `.gm`
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.on_grid(cc)
	_panel.add_child(cc)
	var sheet := PixelUi.panel("Cheats")
	cc.add_child(sheet)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 3) as VBoxContainer
	sheet.add_child(col)
	col.add_child(PixelUi.label("ADMIN PANEL · F9 TO CLOSE", "PxHead", HORIZONTAL_ALIGNMENT_CENTER))
	_coins = PixelUi.label("", "PxBody", HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_coins)
	var grid := GridContainer.new()   # `.gm .admin`: three columns, so the page fits a 720p window
	grid.columns = 3
	PixelUi.fit(grid, Vector2.ZERO, 3)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	var rest := {}
	for item in LIST:
		if item[0] in ["spawn", "morning", "night", "time", "fly"]:
			rest[item[0]] = item
		else:
			grid.add_child(_cell(_button(item)))
	grid.add_child(_cell(_button(rest["morning"])))   # the last ones sit in the grid, so the columns line up
	_fly_btn = _cell(_button(rest["fly"]))
	grid.add_child(_fly_btn)
	col.add_child(UpgradeBoard.h4("Visitors and nights"))
	var vrow := _row("Visitor")
	_who = OptionButton.new()   # the browser's own select, on a small plank with a paper list
	_who.theme_type_variation = "PlankSmall"
	_who.add_item("A regular traveler (random)")
	for k in PorchVisitors.KINDS:
		_who.add_item(String(PorchVisitors.KINDS[k].name) + " (porch)")
		_who.set_item_metadata(_who.item_count - 1, k)
	PixelUi.fit(_who, Vector2(150, 0))
	PixelUi.wire(_who)
	var pop := _who.get_popup()
	pop.theme = PixelUi.theme()
	pop.add_theme_stylebox_override("panel", PixelUi.theme().get_stylebox("panel", "PxNote"))
	pop.add_theme_stylebox_override("hover", PixelUi.theme().get_stylebox("panel", "PxRowOn"))
	pop.add_theme_font_override("font", load(PixelUi.UI_800))
	pop.add_theme_font_size_override("font_size", PixelUi.theme().get_font_size("font_size", "PxReply"))
	pop.add_theme_color_override("font_color", PixelUi.INK)
	pop.add_theme_color_override("font_hover_color", PixelUi.GOLD_HI)
	vrow.add_child(_who)
	vrow.add_child(_button(["spawn", "Spawn", true]))
	col.add_child(vrow)
	var nrow := _row("Night")
	_night = LineEdit.new()   # `.admin-row input`: the number on a key cap
	PixelUi.fit(_night, Vector2(30, 0))
	_night.text = "1"
	_night.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night.add_theme_font_override("font", PixelUi.pixel_font())
	_night.add_theme_font_size_override("font_size", PixelUi.theme().get_font_size("font_size", "PxText"))
	_night.add_theme_color_override("font_color", PixelUi.INK)
	_night.add_theme_color_override("caret_color", PixelUi.INK)
	for st in ["normal", "focus", "read_only"]:
		_night.add_theme_stylebox_override(st, PixelUi.theme().get_stylebox("panel", "PxKey"))
	nrow.add_child(_night)
	nrow.add_child(_button(rest["night"]))
	col.add_child(nrow)
	var trow := _row("Time")   # 2.0: any ten minutes from 5 AM round to 5 AM
	_hour = SettingsPanel.TSlider.new()
	_hour.min_v = NightClock.WAKE
	_hour.max_v = 20.0 + NightClock.NIGHT_HOURS
	_hour.step = 1.0 / 6.0
	_hour.focus_mode = Control.FOCUS_ALL
	_hour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	PixelUi.fit(_hour, Vector2(130, 11))
	var hour_text := PixelUi.label("", "PxText", HORIZONTAL_ALIGNMENT_RIGHT)
	hour_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hour.changed.connect(func(h): hour_text.text = NightClock.clock_text(h))
	trow.add_child(_hour)
	trow.add_child(PixelUi.fit(hour_text, Vector2(52, 0)))
	trow.add_child(_button(rest["time"]))
	col.add_child(trow)
	col.add_child(PixelUi.gap(3))
	var back := MenuBtn.main("Back to the cabin")
	back.pressed.connect(_close)
	col.add_child(back)
	_grid = grid


var _grid: GridContainer
var _who: OptionButton
var _fly_btn: Control
var _fly: Camera3D        ## the free camera while it flies, else null
var _fly_prev: Camera3D   ## the camera it took over from


## `.admin-row`: Silkscreen 11 label in #E6D6C2, centred, gap 8.
## A plank as wide as its column, so the grid's columns line up.
func _cell(b: Button) -> Button:
	b.size_flags_horizontal = Control.SIZE_FILL
	return b


func _row(label: String) -> HBoxContainer:
	var r := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := PixelUi.label(label.to_upper(), "PxHead")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(l)
	return r


func _input(e: InputEvent) -> void:
	if not is_instance_valid(_fly):
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.0021 * float(GameState.settings.get("sens", 1.0))   # player.gd LOOK
		_fly.rotation.y -= e.relative.x * k
		_fly.rotation.x = clampf(_fly.rotation.x - e.relative.y * k, -1.5, 1.5)
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_F9, KEY_ESCAPE]:
		_land()
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if _fly == null:
		return
	if not is_instance_valid(_fly):   # the scene changed under it
		_land()
		return
	var d := Input.get_vector("left", "right", "forward", "back")
	var up := float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_CTRL))
	var v := _fly.global_basis * Vector3(d.x, 0, d.y) + Vector3.UP * up
	_fly.global_position += v * FLY_SPEED * (3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0) * dt


## Free camera: a loose camera where the current one is; the keeper stands still (ui_open), the HUD and mittens hide.
func _take_off() -> void:
	_fly_prev = get_viewport().get_camera_3d()
	var scene := get_tree().current_scene
	if _fly_prev == null or scene == null:
		_coins.text = "No camera to fly here."
		return
	_close()
	GameState.ui_open = true
	_fly = Camera3D.new()
	_fly.name = "FreeCamera"
	_fly.fov = _fly_prev.fov
	_fly.far = _fly_prev.far
	scene.add_child(_fly)
	_fly.global_transform = _fly_prev.global_transform
	_fly.rotation.z = 0.0
	_fly.make_current()
	_show_overlays(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _land() -> void:
	if is_instance_valid(_fly):
		_fly.queue_free()
	_fly = null
	if is_instance_valid(_fly_prev):
		_fly_prev.make_current()
	_show_overlays(true)
	GameState.ui_open = false
	if get_tree().get_first_node_in_group("player") != null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_overlays(on: bool) -> void:
	for h in get_tree().get_nodes_in_group("hud"):
		h.visible = on
	var p := get_tree().get_first_node_in_group("player")
	if p and p.get("hands"):
		for c in p.hands.get_children():
			if c is CanvasLayer:
				c.visible = on


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F9:
		if _panel.visible:
			_close()
		else:
			_open()
		get_viewport().set_input_as_handled()


func _open() -> void:
	_prev_ui = GameState.ui_open
	GameState.ui_open = true
	_night.text = str(GameState.g.get("night", 1))
	_hour.value = snappedf(NightClock.sky_hour(), _hour.step)
	_refresh()
	_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close() -> void:
	_panel.visible = false
	GameState.ui_open = _prev_ui
	if not _prev_ui and get_tree().get_first_node_in_group("player") != null:   # back in the game: take the mouse again (1.0 lock()); on the title there is no player
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh() -> void:
	_coins.text = "For testing. Saves like normal. Coins: %d" % int(GameState.g.get("coins", 0))


func _press(id: String) -> void:
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	match id:
		"max":
			g.coins = 999999
		"add":
			g.coins = int(g.coins) + 500
		"all":
			for u in UpgradesData.UPGRADES:
				g.up[u.id] = 1
			_redress()
		"none":
			g.up = {}
			_redress()
		"gifts":
			for t in D.TRAVELERS:
				g.gifts[t.gift.id] = true
			_redress()
		"wood":
			n.wood = Chopping.wood_cap()
		"warm":
			n.fire = 100.0
			n.cabin = 90.0
			n.body = 100.0
		"soup":
			n.potDish = g.recipe
			n.potCount = 3
			n.pot = "ready"
			n.cook = 1.0
			n.readyT = 0.0   # a fresh pot, not one gone lukewarm
			n.bowls = 4 if GameState.has_up("bigpot") else 2
		"frost":   # frost.gd draws the panes (the dress's own shader level is overwritten by it)
			get_tree().call_group("frost", "cheat")
		"guests":   # 1.0: everyone still on the road knocks now
			var gm := _find(get_tree().current_scene, func(x): return x is Guests) as Guests
			if gm:
				for x in gm.guests:
					if x.state == "none":
						x.knock_at = gm.now
		"stall":   # the keeper's car stalls now (car_trip.gd), whatever the hour or the once-a-night rule
			var car := get_tree().get_first_node_in_group("player_car")
			if car == null:
				_coins.text = "No car here."
			elif car.trip.stalled:
				_coins.text = "She's already stalled. E on the hood."
			else:
				car.trip.start_stall()
				_coins.text = "The engine's dead. E on the hood to fix it."
			return
		"spawn":
			_coins.text = _spawn()
			return
		"morning":
			GameState.save_game()
			_close()
			get_tree().call_group("night_flow", "end_night", true)
			return
		"time":
			_coins.text = _set_time(_hour.value)
			return
		"fly":
			_take_off()
			return
		"night":
			g.night = clampi(int(_night.text), 1, 99)
			g.tutDone = true
			GameState.n = GameState.fresh_night()
			GameState.save_game()
			_close()
			get_tree().change_scene_to_file("res://scenes/mountain_inn.tscn")
			return
	GameState.save_game()
	_refresh()


## The clock jumps to `h` (NightClock.set_hour). Returns the line shown under the title: Closed, the night's clock stands still.
func _set_time(h: float) -> String:
	var n: Dictionary = GameState.n
	if get_tree().get_first_node_in_group("player") == null or not n.get("live", false):
		return "No night is running."
	if n.get("over", false):
		return "This night is already over."
	var gm := _find(get_tree().current_scene, func(x): return x is Guests) as Guests
	if gm:
		gm._own = gm.now   # the guests' own clock never runs back, or everyone waiting would wait it all again
	if h >= _hour.max_v:   # dawn plays its cutscene: the page must be gone first
		_close()
	NightClock.set_hour(h)
	var say := "It's %s. " % NightClock.clock_text(h)
	if h < 20.0:
		return say + ("The inn sign says Open, so the day races on to 8 PM." if n.get("open", false) else "")
	return say + ("" if n.get("open", false) else "The clock stands still until the inn sign says Open.")


## 1.0 cheatSpawn(): a porch visitor walks up, or a made-up traveler takes a free seat and comes to the door now (open sign or not).
## Returns the line shown under the title.
func _spawn() -> String:
	var scene := get_tree().current_scene
	var key = _who.get_item_metadata(_who.selected)
	if key is String:
		var vs := _find(scene, func(x): return x is Visitors) as Visitors
		if vs == null:
			return "No night is running."
		vs.porch.spawn(key)
		return "%s is on the way to the porch." % PorchVisitors.KINDS[key].name
	var gm := _find(scene, func(x): return x is Guests) as Guests
	if gm == null:
		return "No night is running."
	var free: Array = gm.available_seats().filter(func(s): return not gm.guests.any(func(x): return x.seat == s))
	var swap := -1
	if free.is_empty():   # 1.0: someone still on their way (not yet on the road) gives up their seat, swapped in place
		for i in gm.guests.size():
			var x: Guest = gm.guests[i]
			if x.state == "none" and not x.visible and not x.approach:
				swap = i
				break
		if swap < 0:
			return "Every seat is taken by someone already here. Buy another room, or try a porch visitor."
		var old: Guest = gm.guests[swap]
		free = [old.seat]
		if gm._marks.has(old):
			gm._marks[old].queue_free()
			gm._marks.erase(old)
		old.free_extras()
		old.queue_free()
		gm.guests.remove_at(swap)
	var g := gm.add_guest(gm.generic_guest(), free[0])
	if swap >= 0:
		gm.guests.erase(g)
		gm.guests.insert(swap, g)
	g.knock_at = gm.now
	g.approach_door(0.0)   # sets up the road-to-door path and starts walking; `approach` then keeps it going with the sign closed
	return "%s is walking up to the door." % g.data.get("name", "A traveler")


func _find(n: Node, ok: Callable) -> Node:
	if n == null:
		return null
	if ok.call(n):
		return n
	for c in n.get_children():
		var r := _find(c, ok)
		if r:
			return r
	return null


## Upgrades and gifts show their props (1.0 applyUpgrades/applyGifts; the upgrade board's buy() does the same).
func _redress() -> void:
	var d := _dress(get_tree().current_scene)
	if d:
		d.refresh()


## The inn's InnDress, wherever the scene keeps it (a node with a `dress` field).
func _dress(n: Node) -> InnDress:
	if n == null:
		return null
	var d = n.get("dress")
	if d is InnDress:
		return d
	for c in n.get_children():
		var r := _dress(c)
		if r:
			return r
	return null


func _button(item: Array) -> Button:
	var b := MenuBtn.quiet(item[1])
	b.disabled = not item[2]
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(_press.bind(item[0]))
	return b
