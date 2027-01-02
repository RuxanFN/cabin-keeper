class_name PhotoMode
extends CanvasLayer
## Photo mode (2.0): P on foot, or "Photo mode" in the pause menu, stops the game and lets the camera fly: WASD, Space and Ctrl,
## Shift faster, the mouse looks, the wheel zooms. Arrow keys pick and change the settings on the little paper panel, a click
## takes the picture, H hides the panel, P or Esc goes back. Pictures are whole PNGs in `user://photos`, with a small copy for the
## notebook's Album (`g.photos`: file, night, clock, place). Built by the HUD, beside it. The blur and the light go through
## Film (`Film.photo`), which owns the world's camera attributes.

const FLY := 2.6           ## m/s; Shift is three times that
const LEASH := 15.0        ## m from where the camera started
const RADIUS := 0.16       ## of the ball the camera moves as, so it never looks through a wall
const SMALL := 640         ## px: the album copy's longer side
const FRAMES := ["None", "Paper", "Postcard", "Stamp", "Logs", "Snow"]
const INSETS := {"Paper": [9, 26], "Postcard": [11, 24], "Stamp": [15, 15], "Logs": [14, 14], "Snow": [4, 24]}   ## art pixels a frame covers: its sides, its foot
const FILTERS := ["None", "Golden", "Frosty", "Faded", "Vivid", "Old photo", "Black/white"]   ## film.gdshader uLook
const POSES := ["Stand", "Wave", "Cheer", "Hips", "Look out", "Arms wide"]
const SHAPES := [["Full", 0.0], ["3:2", 1.5], ["Square", 1.0]]
const ROWS := ["Zoom", "Tilt", "Blur", "Focus", "Light", "Filter", "Shape", "Frame", "Logo", "Keeper", "Pose"]

static var folder: String:
	get:
		return GameState.dir + "photos"
static var _small := {}    ## file -> its small copy as a texture

var on := false
var cam: Camera3D
var fov := 60.0
var tilt := 0.0            ## degrees
var blur := 3              ## 0..10
var focus := 4.0           ## m
var light := 0             ## -6..6, a third of a stop each
var shape := 0
var frame := 0
var filter := 0
var logo := false
var pose := 0
var _rest: Array = []      ## [joint, its transform] before the pose
var keeper := false
var row := 0
var _home := Vector3.ZERO
var _prev: Camera3D
var _hid: Array = []       ## the UI layers photo mode hid
var _frame: Control
var _box: CenterContainer
var _panel: PanelContainer
var _lines: Array = []     ## per setting: [its row, its value's label]
var _said: Label
var _flash: ColorRect
var _busy := false
var _said_t := 0.0


func _ready() -> void:
	name = "PhotoMode"
	add_to_group("photo_mode")
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	_panel = PixelUi.panel("Photo")
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(126, 0), 0, true) as VBoxContainer
	_panel.add_child(col)
	for r in ROWS:
		var line := PanelContainer.new()
		var h := HBoxContainer.new()
		line.add_child(h)
		var name_ := PixelUi.label(r, "PxText")
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(name_)
		var v := PixelUi.label("", "PxText", HORIZONTAL_ALIGNMENT_RIGHT)
		h.add_child(v)
		col.add_child(line)
		_lines.append([line, v, name_])
	col.add_child(PixelUi.gap(3))
	for pair in [["Click", "take it"], ["Arrows", "settings"], ["H", "hide this"], ["P", "back"]]:
		var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
		h.add_child(PixelUi.key(pair[0]))
		h.add_child(PixelUi.label(pair[1], "PxBody"))
		col.add_child(h)
	_said = PixelUi.label("", "PxBody")
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_said)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 0.98, 0.92, 0)
	add_child(_flash)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _driving() -> bool:
	return get_tree().get_nodes_in_group("player_car").any(func(c): return c.driving)


## Why it cannot open now, or "".
func blocked() -> String:
	if on or _player() == null or GameState.n.get("over", false) or LoadingScreen.active:
		return "not now"
	var nf := get_tree().get_first_node_in_group("night_flow")
	return "not now" if nf != null and not nf.cine.is_empty() else ""


func open() -> bool:
	_prev = get_viewport().get_camera_3d()
	if blocked() != "" or _prev == null:
		return false
	on = true
	GameState.ui_open = true
	get_tree().paused = true
	cam = Camera3D.new()
	cam.name = "PhotoCamera"
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.near = _prev.near
	cam.far = _prev.far
	cam.cull_mask = _prev.cull_mask
	get_tree().current_scene.add_child(cam)
	cam.global_transform = _prev.global_transform
	cam.rotation.z = 0.0
	fov = _prev.fov
	tilt = 0.0
	light = 0
	keeper = false
	pose = 0
	_home = cam.global_position
	cam.make_current()
	_hid = get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(c: CanvasLayer): return c != self and c.visible and not c is Film)
	for c in _hid:
		c.visible = false
	Film.photo = {}
	visible = true
	_panel.visible = true
	_say("")
	_show_keeper()
	_apply()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true


func close() -> void:
	if not on:
		return
	on = false
	visible = false
	Film.photo = {}
	keeper = false
	_show_keeper()
	for c in _hid:
		if is_instance_valid(c):
			c.visible = true
	_hid = []
	if is_instance_valid(cam):
		cam.queue_free()
	if is_instance_valid(_prev):
		_prev.make_current()
	get_tree().paused = false
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- the settings

func can_show_keeper() -> bool:
	var p := _player()
	return p != null and p.get("body") != null and not p.seated and not _driving()


## The whole keeper stands where you were (KeeperBody shows itself to any camera but their own).
func _show_keeper() -> void:
	var p := _player()
	if p == null or p.get("body") == null:
		return
	var b: KeeperBody = p.body
	var show := on and keeper and can_show_keeper()
	b.qa_whole = show
	for r in _rest:
		if is_instance_valid(r[0]):
			(r[0] as Node3D).transform = r[1]
	_rest = []
	if show:
		b.update(0.0, Vector2.ZERO, false)
		_strike(b.person)
		b.person.skin._since = 1.0
		var gait: Gait = b.person._gaiter()   # the tree is paused: pose the skin once by hand, from the joints as they are, not as last drawn
		var ticks := gait.in_physics
		gait.in_physics = false
		b.person.skin.drawn = false
		b.person.skin._process(0.02)
		b.person.skin.drawn = true
		gait.in_physics = ticks
	b.visible = show if on else b.visible
	b._show()


## The keeper's arms and head in the picked pose; the legs stand.
func _strike(g: Guest) -> void:
	for j: Node3D in g.arms + g.elbows + [g.head]:
		_rest.append([j, j.transform])
	if POSES[pose] == "Stand":
		return
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var arm: Node3D = g.arms[i]
		var elbow: Node3D = g.elbows[i]
		match POSES[pose]:
			"Wave" when i == 1:
				arm.rotation = Vector3(-0.2, 0.0, sd * 1.95)
				elbow.rotation = Vector3(-0.3, 0.0, sd * 0.55)
			"Cheer":
				arm.rotation = Vector3(-0.15, 0.0, sd * 2.15)
				elbow.rotation = Vector3(-0.25, 0.0, sd * 0.15)
			"Hips":
				arm.rotation = Vector3(0.15, 0.0, sd * 0.85)
				elbow.rotation = Vector3(-0.2, 0.0, sd * -1.75)
			"Look out" when i == 1:
				g.reach_arm(1, g.head.to_global(Vector3(-0.13, 0.25, 0.2)))
			"Arms wide":
				arm.rotation = Vector3(-0.35, 0.0, sd * 1.45)
				elbow.rotation = Vector3(-0.25, 0.0, sd * 0.2)
	g.head.rotation += {"Wave": Vector3(0, 0, 0.1), "Cheer": Vector3(-0.14, 0, 0), "Hips": Vector3(-0.05, 0, -0.06), "Look out": Vector3(-0.04, -0.2, 0),
		"Arms wide": Vector3(-0.08, 0, 0)}[POSES[pose]]


func change(by: int) -> void:
	match ROWS[row]:
		"Zoom":
			fov = clampf(fov - by * 3.0, 15.0, 95.0)
		"Tilt":
			tilt = clampf(tilt + by * 2.0, -45.0, 45.0)
		"Blur":
			blur = clampi(blur + by, 0, 10)
		"Focus":
			focus = clampf(focus * pow(1.15, by), 0.4, 60.0)
		"Light":
			light = clampi(light + by, -6, 6)
		"Filter":
			filter = posmod(filter + by, FILTERS.size())
		"Shape":
			shape = posmod(shape + by, SHAPES.size())
		"Frame":
			frame = posmod(frame + by, FRAMES.size())
		"Logo":
			logo = not logo
		"Pose":   # picking one brings the keeper out
			keeper = can_show_keeper()
			pose = posmod(pose + by, POSES.size())
			_show_keeper()
		"Keeper":
			keeper = not keeper and can_show_keeper()
			_show_keeper()
	_apply()


func _apply() -> void:
	cam.fov = fov
	cam.rotation.z = deg_to_rad(tilt)
	Film.photo = {"blur": blur / 10.0, "focus": focus, "light": pow(2.0, light / 3.0), "look": filter}
	var values := ["%.1fx" % (tan(deg_to_rad(34.0)) / tan(deg_to_rad(fov * 0.5))), "%d" % roundi(tilt), "Off" if blur == 0 else str(blur),
		("%.1f m" if focus < 10.0 else "%.0f m") % focus, "%+d" % light if light else "0", FILTERS[filter], SHAPES[shape][0], FRAMES[frame], "On" if logo else "Off",
		"Shown" if keeper else "Hidden" if can_show_keeper() else "Seated", POSES[pose] if can_show_keeper() else "Seated"]
	for i in _lines.size():
		var picked := i == row
		(_lines[i][0] as PanelContainer).theme_type_variation = "PxRowOn" if picked else "PxRow"
		_lines[i][1].text = "< %s >" % values[i] if picked else values[i]
		for l: Label in [_lines[i][1], _lines[i][2]]:
			if picked:
				l.add_theme_color_override("font_color", PixelUi.GOLD_HI)
			else:
				l.remove_theme_color_override("font_color")
	_frame.queue_redraw()


func _say(text: String) -> void:
	_said.text = text
	_said.visible = text != ""
	_said_t = 3.0


# ---------------------------------------------------------------- flying

func _process(dt: float) -> void:
	if not on:
		return
	if not is_instance_valid(cam):   # the scene went away under it
		close()
		return
	_flash.color.a = move_toward(_flash.color.a, 0.0, dt * 2.5)
	_said_t -= dt
	if _said_t <= 0.0 and _said.visible:
		_say("")
	var p := PixelUi.px()
	_panel.reset_size()
	_panel.position = Vector2(8, floorf((get_viewport().get_visible_rect().size.y - _panel.size.y) / p) - 8) * Vector2(p, p)
	var d := Input.get_vector("left", "right", "forward", "back")
	var up := float(Keys.held(KEY_SPACE)) - float(Keys.held(KEY_CTRL))
	var flat := Basis.from_euler(Vector3(cam.rotation.x, cam.rotation.y, 0.0))
	fly((flat * Vector3(d.x, 0, d.y) + Vector3.UP * up) * FLY * (3.0 if Keys.held(KEY_SHIFT) else 1.0) * dt)


## Moves the camera, an axis at a time so it slides along a wall, as a ball that the world's colliders stop.
func fly(by: Vector3) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	q.shape = ball
	q.collision_mask = ~YardFence.BLOCK
	var p := _player()
	if p is CollisionObject3D:
		q.exclude = [p.get_rid()]
	var space := cam.get_world_3d().direct_space_state
	for axis in 3:
		var step := Vector3.ZERO
		step[axis] = by[axis]
		if step == Vector3.ZERO:
			continue
		q.transform = Transform3D(Basis(), cam.global_position)
		q.motion = Vector3.ZERO
		var inside := not space.intersect_shape(q, 1).is_empty()   # started in something (the car's seat): free to leave it
		q.motion = step
		var hit := space.cast_motion(q)
		var to := cam.global_position + step * (1.0 if inside or hit.is_empty() else hit[0])
		if to.distance_to(_home) <= LEASH or to.distance_to(_home) < cam.global_position.distance_to(_home):
			cam.global_position = to


func _input(e: InputEvent) -> void:
	if not on or _busy:
		return
	if e is InputEventMouseMotion:
		var k: float = 0.0021 * float(GameState.settings.get("sens", 1.0)) * fov / 68.0
		cam.rotation.y -= e.relative.x * k
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * k * (-1.0 if GameState.settings.get("invY", false) else 1.0), -1.5, 1.5)
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				take()
			MOUSE_BUTTON_WHEEL_UP:
				fov = clampf(fov - 2.0, 15.0, 95.0)
				_apply()
			MOUSE_BUTTON_WHEEL_DOWN:
				fov = clampf(fov + 2.0, 15.0, 95.0)
				_apply()
	elif e is InputEventKey and e.pressed:
		match e.physical_keycode:
			KEY_UP:
				row = posmod(row - 1, ROWS.size())
				_apply()
			KEY_DOWN:
				row = posmod(row + 1, ROWS.size())
				_apply()
			KEY_LEFT:
				change(-1)
			KEY_RIGHT:
				change(1)
			KEY_H when not e.echo:
				_panel.visible = not _panel.visible
			KEY_ENTER when not e.echo:
				take()
			KEY_P, KEY_ESCAPE when not e.echo:
				close()
			KEY_F11:
				return
	get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_P and not GameState.ui_open and not _driving():   # in the car P pets Biscuit
		if open():
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- the frame and the picture

## The part of the window that is the picture.
func crop() -> Rect2:
	var full := get_viewport().get_visible_rect().size
	var a: float = SHAPES[shape][1]
	if a == 0.0:
		return Rect2(Vector2.ZERO, full)
	var s := Vector2(minf(full.x, full.y * a), minf(full.y, full.x / a)).floor()
	return Rect2(((full - s) * 0.5).floor(), s)


static func caption(p: Dictionary) -> String:
	return "Night %d · %s · %s" % [int(p.night), p.clock, p.place]


func _draw_frame() -> void:
	var full := get_viewport().get_visible_rect().size
	var r := crop()
	var out := Color(0.07, 0.04, 0.03, 0.8)
	if r.size.x < full.x:
		_frame.draw_rect(Rect2(0, 0, r.position.x, full.y), out)
		_frame.draw_rect(Rect2(r.end.x, 0, full.x - r.end.x, full.y), out)
	if r.size.y < full.y:
		_frame.draw_rect(Rect2(0, 0, full.x, r.position.y), out)
		_frame.draw_rect(Rect2(0, r.end.y, full.x, full.y - r.end.y), out)
	var p := PixelUi.px()
	match FRAMES[frame]:
		"Paper":
			var m := 9.0 * p
			var foot := 26.0 * p
			_paper(r, m, foot)
			var fs := 8 * p
			_frame.draw_string(PixelUi.pixel_font(), Vector2(r.position.x, r.end.y - 9 * p), caption(_entry("")), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, PixelUi.INK)
		"Postcard":   # cream, with an airmail edge
			var side := 11.0 * p
			var foot := 24.0 * p
			_paper(r, side, foot)
			for edge in [[r.position, Vector2(1, 0), r.size.x], [Vector2(r.position.x, r.end.y - 4 * p), Vector2(1, 0), r.size.x],
					[r.position, Vector2(0, 1), r.size.y], [Vector2(r.end.x - 4 * p, r.position.y), Vector2(0, 1), r.size.y]]:
				var d: Vector2 = edge[1]
				var q := Vector2(d.y, d.x)
				for k in int(edge[2] / (10.0 * p)) + 1:   # slanted dashes, berry and pine by turns, a step a row
					for s in 4:
						var from := k * 10.0 * p + s * p
						var long := minf(5.0 * p, float(edge[2]) - from)
						if long > 0.0:
							_frame.draw_rect(Rect2(edge[0] + d * from + q * s * p, d * long + q * p), PixelUi.BERRY if k % 2 == 0 else PixelUi.LEAF)
			_frame.draw_string(PixelUi.pixel_font(), Vector2(r.position.x, r.end.y - 11 * p), caption(_entry("")), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 8 * p, PixelUi.INK)
		"Stamp":   # a postage stamp: white, with round bites out of the edge
			_paper(r, 15.0 * p, 15.0 * p)
			for side in 4:
				var long := r.size.x if side < 2 else r.size.y
				var holes := maxi(1, roundi(long / (12.0 * p)))
				for k in holes + 1:
					var at := roundf(long * k / holes / p) * p
					for s in 4:   # half a circle of whole art pixels
						var half: float = [4, 4, 3, 2][s] * p
						var a := Vector2(at - half, s * p if side == 0 else r.size.y - (s + 1) * p) if side < 2 else Vector2(s * p if side == 2 else r.size.x - (s + 1) * p, at - half)
						_frame.draw_rect(Rect2(r.position + a, Vector2(half * 2, p) if side < 2 else Vector2(p, half * 2)).intersection(r), PixelUi.OUTLINE)
		"Snow":   # a drift along the foot, a little on top and in the corners
			var wide := int(r.size.x / p)
			for x in wide + 1:
				var u := float(x) / wide
				var rim := pow(absf(u * 2.0 - 1.0), 3.0)
				var h := roundf(11.0 + 3.0 * sin(x * 0.031 + 1.0) + 2.0 * sin(x * 0.083) + 16.0 * rim)
				var top := roundf(4.0 + 1.6 * sin(x * 0.05) + 1.2 * sin(x * 0.17 + 2.0) + 9.0 * rim)
				var left := r.position.x + x * p
				var w := minf(p, r.end.x - left)
				_frame.draw_rect(Rect2(left, r.end.y - h * p, w, h * p), PixelUi.SNOW)
				_frame.draw_rect(Rect2(left, r.end.y - roundf(h * 0.45) * p, w, roundf(h * 0.45) * p), PixelUi.SNOW_LO)
				_frame.draw_rect(Rect2(left, r.position.y, w, top * p), PixelUi.SNOW)
				_frame.draw_rect(Rect2(left, r.position.y + (top - 1.0) * p, w, p), PixelUi.SNOW_LO)
		"Logs":
			var sb := PixelUi._box("panel", 14, 17, 15, 14, Vector4.ZERO)
			sb.draw_center = false
			_frame.draw_style_box(sb, Rect2(r.position, (r.size / p).floor() * p))


	if logo:
		var k := maxi(1, p / 2)
		var inset: Array = INSETS.get(FRAMES[frame], [0, 0])
		var at := r.end - Vector2(inset[0], inset[1]) * p - (BiscuitLogo.SIZE + Vector2(8, 8)) * k
		_frame.draw_texture_rect_region(BiscuitLogo.LOGO, Rect2(at, BiscuitLogo.SIZE * k), Rect2(Vector2.ZERO, BiscuitLogo.SIZE))
		_frame.draw_texture_rect_region(BiscuitLogo.BISCUIT, Rect2(at + BiscuitLogo.BOX.position * k, BiscuitLogo.BOX.size * k), Rect2(Vector2.ZERO, BiscuitLogo.BOX.size))


## A cream border, `side` wide and `foot` high at the bottom, with a thin line round the picture.
func _paper(r: Rect2, side: float, foot: float) -> void:
	_frame.draw_rect(Rect2(r.position, Vector2(r.size.x, side)), PixelUi.PAPER)
	_frame.draw_rect(Rect2(r.position, Vector2(side, r.size.y)), PixelUi.PAPER)
	_frame.draw_rect(Rect2(r.end.x - side, r.position.y, side, r.size.y), PixelUi.PAPER)
	_frame.draw_rect(Rect2(r.position.x, r.end.y - foot, r.size.x, foot), PixelUi.PAPER)
	_frame.draw_rect(Rect2(r.position + Vector2(side, side), r.size - Vector2(side * 2, side + foot)).grow(PixelUi.px() * 0.5), PixelUi.PAPER_LINE, false, PixelUi.px())


## Where the keeper is, in a couple of words.
func place() -> String:
	var at := _home
	if not Fire.outside_at(at.x, at.z):
		return "The cabin"
	var w := get_tree().current_scene.get_node_or_null("World")
	var road = w.road if w else null
	if road and at.distance_to(road.town_at.origin) < 260.0:
		return "Maplewood Falls"
	if road and road.village and road.to_local(at).distance_to(road.VALLEY) < 110.0:
		return "The lake"
	return "The cabin yard" if Vector2(at.x, at.z).length() < 45.0 else "The mountain road"


func _entry(file: String) -> Dictionary:
	return {"file": file, "night": int(GameState.g.get("night", 1)), "clock": NightClock.clock_text(), "place": place()}


## Takes the picture: the window without the panel, cropped to the shape, saved whole and small. "" when it could not be saved.
func take() -> String:
	if _busy:
		return ""
	_busy = true
	var had := _panel.visible
	_panel.visible = false
	_flash.color.a = 0.0
	for i in 2:   # the second frame surely has no panel on it
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_panel.visible = had
	_busy = false
	if img == null or img.is_empty():   # headless (the check)
		img = Image.create(640, 360, false, Image.FORMAT_RGB8)
	var k := float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var r := crop()
	img = img.get_region(Rect2i(Vector2i(r.position * k), Vector2i(r.size * k)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	var file := save(img)
	if file == "":
		_say("The picture could not be saved. Is the disk full?")
		return ""
	(GameState.g.get_or_add("photos", []) as Array).append(_entry(file))
	GameState.save_game()
	Sfx.play("shutter")
	_flash.color.a = 0.7
	_say("In the album. %d so far." % GameState.g.photos.size())
	return file


## Writes the picture and its small copy; the name is the time it was taken. "" on failure.
static func save(img: Image) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var base := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var file := base
	var i := 2
	while FileAccess.file_exists("%s/%s.png" % [folder, file]):
		file = "%s_%d" % [base, i]
		i += 1
	if img.save_png("%s/%s.png" % [folder, file]) != OK:
		return ""
	var s := img.duplicate() as Image
	var big := float(maxi(s.get_width(), s.get_height()))
	s.resize(maxi(1, roundi(s.get_width() * SMALL / big)), maxi(1, roundi(s.get_height() * SMALL / big)), Image.INTERPOLATE_LANCZOS)
	if s.save_jpg("%s/%s.small.jpg" % [folder, file], 0.9) != OK:
		return ""
	return file


## The small copy of a picture, or null when its file is gone.
static func small(file: String) -> Texture2D:
	if not _small.has(file):
		var path := "%s/%s.small.jpg" % [folder, file]
		var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		_small[file] = ImageTexture.create_from_image(img) if img else null
	return _small[file]
