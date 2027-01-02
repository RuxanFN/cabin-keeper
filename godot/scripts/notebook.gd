class_name Notebook
extends Node
## The keeper's notebook (1.0 "The keeper's notebook (J)"; port PR 18). A little leather journal raised in both mittens
## (`notebook.gltf` from build_notebook.py, the mitten pose `Item_arm_*_book`); J or Esc lowers it. Paper tabs along the top
## split it into Jobs, Recipes, Notes, the Logbook, Quests, Fish, the Album and the Collection. A / D, the wheel, E, or dragging the page sideways turn
## it, a real sheet curling over the gutter (`shaders/nb_sheet.gdshader`). Tonight's jobs live here instead of on the
## screen, and every short message the game used to pop up at the top (`hud.note`) is written into the Notes pages.
## Nothing here decides a job is done: jobs the game has marked done tick themselves off while the book is in view.
##
## The pages are SubViewports: `NbPaper` (the paper, drawn once) under an `NbPage` (the writing), whose textures are the
## page meshes' paper. The book lives in the hands' own world (`Hands.view_root()`), so it never enters a wall.

signal turned(spread: int)

const POSE_POS := Vector3(0, -0.012, -0.3)   ## NB_POSE: where it settles in front of the eyes
const POSE_TILT := -0.4
const POSE_SCALE := 1.24
const GRIP_IN := 0.0245                       ## NB_GRIP_IN: how far the mittens slide in toward the spine
const PAGE_SIZE := Vector2(0.150, 0.210)      ## NB_PG: the model's page, in metres
const SHEET_SECS := 0.8

var hands: Hands
var open := false
var k := 0.0                                  ## 0 lowered .. 1 raised (NB.k)
var spread := 0
var flip := {}                                ## {from, to, dir, t} while a sheet is turning
var born := {}                                ## entry key -> ms it first appeared (written in)
var anim := {}                                ## entry key -> ms its tick started
var ping := false                             ## a note arrived while the book was shut
var hover_tab := -1
var rig: Node3D
var book: Node3D
var portraits: NbPortraits
var _vp: Array = []                           ## SubViewports: left page, right page, sheet front, sheet back
var _pg: Array = []                           ## the NbPage in each
var _page_mesh: Array = [null, null]
var _tabs: Array = []                         ## {mesh, y, lit, mat}
var _sheet: MeshInstance3D
var _sheet_mat: ShaderMaterial
var _sig := 0
var _draw_t := 0.0
var _last_tick := 0.0
var _acc_x := 0.0
var _sell_arm := {}
var _t := 0.0
var _settle := 0
var _tab_check := 0.0


func _ready() -> void:
	add_to_group("notebook")
	NbContent.guests = _find_guests()
	portraits = NbPortraits.new()
	add_child(portraits)
	portraits.ready_one.connect(func(): _sig = 0)
	# the model and the page viewports cost a hitch on the first J: build them while the night is still settling in
	get_tree().create_timer(2.0).timeout.connect(func():
		if rig == null and _player() != null:
			_build())


func _find_guests() -> Guests:
	var nf := get_tree().get_first_node_in_group("night_flow")
	return nf.guests if nf != null and "guests" in nf else null


func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


# ---------------------------------------------------------------- open and close

## nbBusy(): not while something else has your hands or the mouse.
func busy() -> bool:
	if GameState.ui_open and not open:
		return true
	if GameState.n.is_empty() or GameState.n.get("over", false):
		return true
	var nf := get_tree().get_first_node_in_group("night_flow")
	if nf != null and not nf.cine.is_empty():
		return true
	var inn := get_parent()
	if inn == null:
		return false
	for c in inn.find_children("*", "", true, false):
		if c is Fishing and c.on:
			return true
		if c is CocoaPads and c.active() or c is Cocoa and c.busy():
			return true
		if c is StirGame and c.active():
			return true
		if c is Cat and c.carried and not c.perched:
			return true
	return false


func toggle() -> void:
	if open:
		close()
	else:
		open_book()


func open_book() -> void:
	if open or busy() or ResourceLoader.exists("res://assets/models/notebook.gltf") == false:
		return
	Sfx.play("page_up")
	if rig == null:
		_build()
	if rig == null:
		return
	open = true
	ping = false
	_acc_x = 0.0
	_sig = 0
	_last_tick = float(Time.get_ticks_msec()) + 250.0   # let it come up before the first tick
	GameState.ui_open = true
	GameState.n["nbOpen"] = true   # the night clock keeps running while you read (1.0 stays in 'play')
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # a cursor to click the tabs with
	GameState.g.get_or_add("learned", {})["notebook"] = true


## Raised with a page of this kind before you.
func open_at(kind: String) -> void:
	var pages := NbContent.book_pages()
	for i in pages.size():
		if pages[i].kind == kind and not open and not busy():
			spread = i / 2
			open_book()
			return


func close() -> void:
	if not open:
		return
	Sfx.play("page_down")
	open = false
	hover_tab = -1
	GameState.ui_open = false
	GameState.n["nbOpen"] = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


## The little messages that used to pop up at the top of the screen go into the notes (1.0 nbNote).
func add_note(text: String) -> void:
	text = Keys.say(text)
	var n: Dictionary = GameState.n
	if n.is_empty():
		return
	var L: Array = n.get_or_add("nbNotes", [])
	var was := -1
	for i in L.size():
		if L[i].text == text:
			was = i
			break
	if was == 0:
		return
	if was > 0:
		L.remove_at(was)
	var clock := NightClock.clock_text()
	L.push_front({"text": text, "at": Time.get_ticks_msec(), "clock": clock.substr(0, clock.rfind(" "))})   # no AM/PM, as in the margin
	if L.size() > 12:
		L.pop_back()
	if not open:
		ping = true


# ---------------------------------------------------------------- building the book

func _page_vp(side: int, live: bool) -> Array:
	var vp := SubViewport.new()
	vp.size = Vector2i(NbInk.W * NbInk.RES, NbInk.H * NbInk.RES)
	vp.size_2d_override = Vector2i(NbInk.W, NbInk.H)
	vp.size_2d_override_stretch = true
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(NbPaper.new(side))
	var p := NbPage.new(side, self)
	p.live = live
	vp.add_child(p)
	add_child(vp)
	return [vp, p]


func _paper_mat(vp: SubViewport) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/nb_sheet.gdshader")
	m.set_shader_parameter("front_tex", vp.get_texture())
	return m


func _build() -> void:
	hands = (_player().hands as Hands) if _player() != null else null
	if hands == null:
		return
	var scene: PackedScene = load("res://assets/models/notebook.gltf")
	var root := scene.instantiate()
	book = root.find_child("Item_notebook", true, false) as Node3D
	if book == null:
		return
	rig = Node3D.new()
	rig.visible = false
	hands.view_root().add_child(rig)
	book.get_parent().remove_child(book)
	root.free()
	book.scale = Vector3.ONE * POSE_SCALE
	rig.add_child(book)
	for side in 2:
		var pv := _page_vp(side, true)
		_vp.append(pv[0])
		_pg.append(pv[1])
	for side in 2:   # the turning sheet's two faces: the right-hand page it lifts, the left-hand page it lands on
		var pv := _page_vp(1 - side, false)
		_vp.append(pv[0])
		_pg.append(pv[1])
	for mi in book.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count():   # both sides drawn
			var mat := m.get_active_material(i)
			if mat is BaseMaterial3D:
				var c := mat.duplicate() as BaseMaterial3D
				c.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.set_surface_override_material(i, c)
		var nm := String(m.name)
		if nm == "NbPageL" or nm == "NbPageR":
			var sd := 0 if nm.ends_with("L") else 1
			_page_mesh[sd] = m
			var pm := _paper_mat(_vp[sd])
			pm.set_shader_parameter("side", -1.0 if sd == 0 else 1.0)
			m.set_surface_override_material(0, pm)
		elif nm == "NbLabel":
			_static_tex(m, NbArt.new("label"), Vector2i(256, 128), 1.0, 0.0)
		elif nm.begins_with("NbTab") and nm.length() == 6:
			var i := int(nm.substr(5))
			var base := Color.WHITE
			var sm := m.get_active_material(0)
			if sm is BaseMaterial3D:
				base = (sm as BaseMaterial3D).albedo_color
			var mat := _static_tex(m, NbArt.new("tab", NbContent.TABS[i] if i < NbContent.TABS.size() else "", base), Vector2i(112, 100), 0.9, 0.1)
			while _tabs.size() <= i:
				_tabs.append(null)
			_tabs[i] = {"mesh": m, "y": m.position.y, "lit": 1.0 if i == 0 else 0.0, "mat": mat}
	for i in range(_tabs.size(), NbContent.TABS.size()):
		_left_tab(i)
	_bind_journal()
	_build_sheet()
	_build_arms()


const LEFT_TABS := [Color("B7C08A"), Color("D9C27A")]   ## the paper of the seventh tab on


## The model has six tabs, all along the right-hand block. The others are the same card on the left half, from the spine out.
func _left_tab(i: int) -> void:
	var from: MeshInstance3D = _tabs[0].mesh
	var m := MeshInstance3D.new()
	m.name = "NbTab%d" % i
	m.mesh = from.mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_page_mesh[0].get_parent().add_child(m)
	m.transform = _page_mesh[0].transform * Transform3D(Basis(), Vector3(-0.032 - 0.0245 * (i - 6), 0, 0))
	var mat := _static_tex(m, NbArt.new("tab", NbContent.TABS[i], LEFT_TABS[i - 6]), Vector2i(112, 100), 0.9, 0.1)
	_tabs.append({"mesh": m, "y": m.position.y, "lit": 0.0, "mat": mat})


## The clay journal (build_clay_props.py) round the live pages: its two halves take the old covers' and page blocks' place, each riding its page.
func _bind_journal() -> void:
	var j := Hands.clone_item("Item_journal")
	if j == null:
		return
	for mi in book.find_children("*", "MeshInstance3D", true, false):
		if not (String(mi.name).begins_with("NbPage") or String(mi.name).begins_with("NbTab")):
			mi.visible = false
	for side in 2:
		var half := j.find_child("JournalL" if side == 0 else "JournalR", true, false) as MeshInstance3D
		half.get_parent().remove_child(half)
		half.owner = null
		half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		half.transform = _page_mesh[side].transform
		_page_mesh[side].get_parent().add_child(half)
	j.free()
	# each half leans a little toward you, which opens the spine behind them: a strip of the same leather closes it
	var box: AABB = _page_mesh[1].get_parent().find_child("JournalR*", false, false).get_aabb()
	var strip := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.012, box.size.y - 0.004)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("6A3022")
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = leather
	strip.mesh = q
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_page_mesh[1].get_parent().add_child(strip)
	strip.transform = _page_mesh[1].transform * Transform3D(Basis(), Vector3(0, box.get_center().y + 0.001, box.position.z + 0.0005))


## A mesh whose paper is a small Control rendered once (a tab, the cover label).
func _static_tex(m: MeshInstance3D, art: Control, sz: Vector2i, rough: float, emit: float) -> StandardMaterial3D:
	var vp := SubViewport.new()
	vp.size = sz
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(art)
	add_child(vp)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = vp.get_texture()
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission_texture = vp.get_texture()
		mat.emission_energy_multiplier = emit
	m.set_surface_override_material(0, mat)
	return mat


## The sheet that turns: a page-sized strip of 24 segments, bent in the vertex shader; one face for each side of the paper.
func _build_sheet() -> void:
	var n := 24
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in n + 1:
		for j in 2:
			verts.append(Vector3(float(i) / n, 0, 0))   # the shader places them
			uvs.append(Vector2(float(i) / n, j))
	for i in n:
		var a := i * 2
		var b := (i + 1) * 2
		var c := i * 2 + 1
		var d := (i + 1) * 2 + 1
		idx.append_array([c, d, b, c, b, a])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.custom_aabb = AABB(Vector3(-0.2, -0.12, -0.05), Vector3(0.4, 0.24, 0.1))
	_sheet = MeshInstance3D.new()
	_sheet.mesh = mesh
	_sheet.visible = false
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet_mat = ShaderMaterial.new()
	_sheet_mat.shader = load("res://shaders/nb_sheet.gdshader")
	_sheet_mat.set_shader_parameter("is_sheet", true)
	_sheet_mat.set_shader_parameter("front_tex", _vp[2].get_texture())
	_sheet_mat.set_shader_parameter("back_tex", _vp[3].get_texture())
	_sheet.material_override = _sheet_mat
	book.add_child(_sheet)


## Both mittens hold it by its outer edges, thumbs over the page, forearms running back to the shoulders: the notebook's
## own mitten (Item_arm_*_book), palm down on the book's edge, thumb hooked over the front margin.
func _build_arms() -> void:
	var S := POSE_SCALE
	var inv := Quaternion(Basis.from_euler(Vector3(POSE_TILT, 0, 0), EULER_ORDER_XYZ)).inverse()
	for pair in [[1.0, Vector3(0.2, -0.34, 0.08)], [-1.0, Vector3(-0.2, -0.34, 0.08)]]:
		var s: float = pair[0]
		var at := Vector3(s * 0.1855 * S, -0.064 * S, 0.006)   # far enough out that the fist wraps the page block's edge without cutting into it
		var shoulder: Vector3 = inv * ((pair[1] as Vector3) - POSE_POS)
		var a: Node3D = hands._make_arm({"at": at, "dir": shoulder - at, "along": Vector3(0, 1, 0), "back": Vector3(s, 0, -0.35),
			"pose": "book", "scale": Hands.ARM_SCALE * 0.76}, s < 0.0)
		if a:
			a.position.x -= s * GRIP_IN
			rig.add_child(a)


# ---------------------------------------------------------------- pages

func go(to: int) -> void:
	var n := NbContent.spreads()
	to = posmod(to, n)
	if not open or k < 0.85 or to == spread or not flip.is_empty():
		return
	var pages := NbContent.book_pages()
	var dir := 1 if to > spread else -1
	Sfx.play("flip")
	var from := spread
	var pg := func(i: int) -> Dictionary: return pages[i]
	# forward: the right page lifts and lands on the left; backward: the left page lifts back over to the right
	_paint(0, pg.call(from * 2 if dir > 0 else to * 2), 0)
	_paint(1, pg.call(to * 2 + 1 if dir > 0 else from * 2 + 1), 1)
	_paint(2, pg.call(from * 2 + 1 if dir > 0 else to * 2 + 1), 1)
	_paint(3, pg.call(to * 2 if dir > 0 else from * 2), 0)
	flip = {"from": from, "to": to, "dir": dir, "t": 0.0}
	spread = to
	turned.emit(spread)


func go_tab(i: int) -> void:
	var pages := NbContent.book_pages()
	for j in pages.size():
		if pages[j].tab == i:
			go(j / 2)
			return


func _paint(slot: int, page: Dictionary, side: int) -> void:
	_pg[slot].paint(page, side)
	_vp[slot].render_target_update_mode = SubViewport.UPDATE_ONCE


# ---------------------------------------------------------------- selling fish from the Fish pages

func fish_armed(key: String) -> bool:
	return not _sell_arm.is_empty() and _sell_arm.k == key and Time.get_ticks_msec() - int(_sell_arm.t) < 6000


## Two clicks (the first arms the button) so a stray click never sells a fish. key "*": the whole pail.
func sell_fish(key: String) -> void:
	var pond := get_tree().get_first_node_in_group("pond") as Pond
	if pond == null:
		return
	if fish_armed(key):
		_sell_arm = {}
		if key == "*":
			pond.sell_all(false)
		else:
			var c := pond.sell_fish(key, false)
			if c:
				add_note("Sold a fish to Old Halvard: %s, %d coins." % [FishData.TYPES[key].name, c])
	else:
		_sell_arm = {"k": key, "t": Time.get_ticks_msec()}
	_sig = 0


## The flag on the map, and with it the car's minimap, to a place on a quest's page; a second click takes it down.
func lead_to(place: String) -> void:
	if GameState.g.get("route", {}).get("name", "") == place:
		GameState.g.route = {}
		Sfx.play("page_down")
	else:
		DriveMap.head_for(DriveMap.of(get_tree()).named(place))
		Sfx.play("flip")


## Two clicks take a picture out of the Album; its file stays in the photo folder.
func drop_photo(file: String) -> void:
	var key := "photo " + file
	if fish_armed(key):
		_sell_arm = {}
		GameState.g.photos = GameState.g.photos.filter(func(p): return p.file != file)
		spread = mini(spread, NbContent.spreads() - 1)
	else:
		_sell_arm = {"k": key, "t": Time.get_ticks_msec()}
	_sig = 0


func portrait(r: Dictionary) -> Texture2D:
	var key := "%s %s" % [r.get("key", ""), r.name]   # a generic guest's key can come round again on another night
	if r.get("animal", "") != "":
		return portraits.get_tex(key, "animal", r)
	return portraits.get_tex(key, "person", r)


func part_portrait(key: String) -> Texture2D:
	return portraits.get_tex("part_" + key, "part", {"key": key})


func fish_portrait(key: String) -> Texture2D:
	return portraits.get_tex("fish_" + key, "fish", {"key": key})


# ---------------------------------------------------------------- the frame

static func _smoother(x: float) -> float:
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


func _process(dt: float) -> void:
	_t += dt
	if NbContent.guests == null:
		NbContent.guests = _find_guests()   # the night flow finds its guests a moment after the inn is built
	if open and (GameState.n.is_empty() or GameState.n.get("over", false)):
		close()   # the night ended under it
	k = clampf(k + (dt / 0.42 if open else -dt / 0.32), 0.0, 1.0)
	if hands != null:
		hands.drop = maxf(_smoother(k), FoodCounter.held) * 0.5   # a shop's menu takes both hands too
	if rig == null:
		return
	rig.visible = k > 0.0
	if k <= 0.0:
		flip = {}
		_settle = 0
		_sheet.visible = false
		return
	var e := 1.0 - pow(1.0 - k, 3.0) if open else k * k * (3.0 - 2.0 * k)
	var sway: float = hands._sway.x
	rig.position = POSE_POS + Vector3((1 - e) * 0.05 + sway * 0.4, -(1 - e) * 0.42 + sin(_t * 1.3) * 0.0025, (1 - e) * 0.06)
	rig.basis = Basis.from_euler(Vector3(POSE_TILT - (1 - e) * 0.9 + sin(_t * 0.9) * 0.006, sway * 0.6, (1 - e) * 0.18 + sin(_t * 0.7) * 0.004), EULER_ORDER_XYZ)
	var left := book.find_child("NbLeft", true, false) as Node3D
	if left:
		left.rotation.y = (1.0 - _smoother(clampf((k - 0.25) / 0.75, 0.0, 1.0))) * 0.5 * (1.0 if open else 0.6)   # the front half settles open
	var now := float(Time.get_ticks_msec())
	_update_tabs(dt)
	if _settle > 0 and flip.is_empty():
		_settle -= 1
		if _settle == 0:
			_sheet.visible = false
	if not flip.is_empty():
		flip.t = minf(1.0, flip.t + minf(dt, 1.0 / 30.0) / SHEET_SECS)   # capped steps, so a slow frame cannot make it jump
		_sheet.visible = true
		_sheet_mat.set_shader_parameter("k", maxf(0.0, flip.t))
		_sheet_mat.set_shader_parameter("dir", float(flip.dir))
		if flip.t >= 1.0:   # landed: paint the new spread straight away, then hide the sheet
			var pages := NbContent.book_pages()
			_paint(0, pages[spread * 2], 0)
			_paint(1, pages[spread * 2 + 1], 1)
			flip = {}
			_settle = 3   # the page meshes show the new spread only once their viewports have re-rendered: keep the landed sheet over them till then, or the old page flashes
			_sig = 0
		return
	_tick_and_repaint(now)
	if open and k > 0.85:
		_hover()


func _update_tabs(dt: float) -> void:
	_tab_check -= dt
	var pages: Array = []
	if _tab_check <= 0.0:   # a section shows its tab once it has pages
		_tab_check = 1.0
		pages = NbContent.book_pages()
		for i in _tabs.size():
			if _tabs[i]:
				_tabs[i].mesh.visible = pages.any(func(p): return p.tab == i)
	var tab := NbContent.tab_of_spread(spread)
	var f := 1.0 - pow(0.001, dt)
	for i in _tabs.size():
		var tb = _tabs[i]
		if tb == null:
			continue
		var m: MeshInstance3D = tb.mesh
		m.position.y = lerpf(m.position.y, tb.y + (0.005 if i == tab else 0.0022 if i == hover_tab else 0.0), f)
		tb.lit = lerpf(tb.lit, 1.0 if i == tab else 0.5 if i == hover_tab else 0.0, f)   # the open section's divider stands taller and brighter
		var c: float = 0.74 + 0.26 * tb.lit
		tb.mat.albedo_color = Color(c, c * 0.985, c * 0.96)
		tb.mat.emission_energy_multiplier = 0.03 + 0.13 * tb.lit


## Jobs the game has marked done tick themselves off while you are looking; keep the pages up to date.
func _tick_and_repaint(now: float) -> void:
	var pages := NbContent.book_pages()
	var pl: Dictionary = pages[spread * 2]
	var pr: Dictionary = pages[spread * 2 + 1]
	var lists: Array = []
	if pl.kind == "jobs":
		lists = [NbContent.jobs(), NbContent.guest_rows()]
		var ticks: Dictionary = GameState.n.get_or_add("nbTicks", {})
		var all: Array = lists[0].duplicate()
		for e in lists[1]:
			all.append_array(e.wishes)
		if open and k > 0.9 and now - _last_tick > 320.0:
			for e in all:
				if e.get("state", "") == "done" and not ticks.has(e.key):
					ticks[e.key] = true
					anim[e.key] = now
					_last_tick = now
					break
		if open:
			for e in all:
				if not born.has(e.key):
					born[e.key] = now if _sig != 0 else 0.0   # lines that appear while you read get written in
	var animating := anim.values().any(func(a): return now - a < 800.0) or born.values().any(func(b): return b > 0.0 and now - b < 500.0)
	var g := GameState.g
	var gl := NbContent._all()
	var sig := hash([spread, lists, GameState.n.get("nbNotes") if pl.kind == "notes" else null,
		gl.map(func(x): return [x.state, x.pending()]) if pl.tab == 1 else null,
		GameState.n.get("nbTicks"), g.pantry, GameState.n.get("fishStock"), g.get("fishBag"), g.get("fish"), g.get("quests"), g.get("logbook"), g.get("photos"),
		[SkiHill.book(), g.get("route"), DriveMap.of(get_tree()) != null] if pl.tab == 4 else null, _sell_arm, pages.size(), g.get("night")])
	if sig != _sig or (animating and now - _draw_t > 33.0):
		_sig = sig
		_draw_t = now
		_paint(0, pl, 0)
		_paint(1, pr, 1)
	for key in anim.keys():
		if now - anim[key] > 900.0:
			anim.erase(key)


# ---------------------------------------------------------------- picking: tabs and buttons under the cursor

## Nearest hit of a ray (in the hands' world) with a mesh: {t, uv} or {}.
func _ray_mesh(mi: MeshInstance3D, o: Vector3, d: Vector3) -> Dictionary:
	if mi == null or not mi.is_inside_tree() or not mi.visible:
		return {}
	var inv := mi.global_transform.affine_inverse()
	var lo := inv * o
	var ld := (inv.basis * d).normalized()
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv = arr[Mesh.ARRAY_TEX_UV]
	var ix = arr[Mesh.ARRAY_INDEX]
	var cnt: int = ix.size() if ix != null else v.size()
	var best := {}
	for i in range(0, cnt - 2, 3):
		var ia: int = ix[i] if ix != null else i
		var ib: int = ix[i + 1] if ix != null else i + 1
		var ic: int = ix[i + 2] if ix != null else i + 2
		var h = Geometry3D.ray_intersects_triangle(lo, ld, v[ia], v[ib], v[ic])
		if h == null:
			h = Geometry3D.ray_intersects_triangle(lo, ld, v[ia], v[ic], v[ib])
		if h == null:
			continue
		var t := lo.distance_to(h)
		if best.is_empty() or t < best.t:
			var out := {"t": t, "uv": Vector2.ZERO}
			if uv != null:
				var p0: Vector3 = v[ia]
				var e1: Vector3 = v[ib] - p0
				var e2: Vector3 = v[ic] - p0
				var hp: Vector3 = h - p0
				var d11 := e1.dot(e1)
				var d12 := e1.dot(e2)
				var d22 := e2.dot(e2)
				var dh1 := hp.dot(e1)
				var dh2 := hp.dot(e2)
				var den := d11 * d22 - d12 * d12
				if absf(den) > 1e-12:
					var bu := (d22 * dh1 - d12 * dh2) / den
					var bv := (d11 * dh2 - d12 * dh1) / den
					out.uv = uv[ia] * (1.0 - bu - bv) + uv[ib] * bu + uv[ic] * bv
			best = out
	return best


func _mouse_ray() -> Array:
	var cam := hands.view_camera()
	var mp := get_viewport().get_mouse_position()
	return [cam.project_ray_origin(mp), cam.project_ray_normal(mp)]


func tab_at() -> int:
	if rig == null or k < 0.85:
		return -1
	var r := _mouse_ray()
	return tab_hit(r[0], r[1])


func tab_hit(o: Vector3, d: Vector3) -> int:
	var best := -1
	var bt := INF
	for i in _tabs.size():
		if _tabs[i] == null or not _tabs[i].mesh.visible:
			continue
		var h := _ray_mesh(_tabs[i].mesh, o, d)
		if not h.is_empty() and h.t < bt:
			bt = h.t
			best = i
	return best


## A button drawn on an open page: a ray through the cursor onto the page, its UV turned into the page's own units.
func button_at(o: Vector3, d: Vector3) -> Dictionary:
	if rig == null or k < 0.85 or not flip.is_empty():
		return {}
	var best := {}
	var bt := INF
	for sd in 2:
		var h := _ray_mesh(_page_mesh[sd], o, d)
		if not h.is_empty() and h.t < bt:
			bt = h.t
			best = {"side": sd, "p": Vector2(h.uv.x * NbInk.W, h.uv.y * NbInk.H)}   # the page textures run v down the page
	if best.is_empty():
		return {}
	for b in (_pg[best.side] as NbPage).buttons:
		if (b.rect as Rect2).has_point(best.p):
			return b
	return {}


func _hover() -> void:
	var r := _mouse_ray()
	var i := tab_hit(r[0], r[1])
	hover_tab = i
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if i >= 0 or not button_at(r[0], r[1]).is_empty() else Input.CURSOR_ARROW)


func click_at() -> void:
	var r := _mouse_ray()
	var i := tab_hit(r[0], r[1])
	if i >= 0:
		if i != NbContent.tab_of_spread(spread):
			go_tab(i)
		return
	var b := button_at(r[0], r[1])
	if not b.is_empty():
		b.act.call()


# ---------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_J:
		if open or not GameState.ui_open:
			toggle()
			get_viewport().set_input_as_handled()
		return
	if not open:
		return
	if e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_A, KEY_LEFT:
				go(spread - 1)
			KEY_D, KEY_RIGHT, KEY_E:
				go(spread + 1)
			KEY_TAB:
				go_tab((NbContent.tab_of_spread(spread) + 1) % NbContent.TABS.size())
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				var i: int = e.physical_keycode - KEY_1
				if NbContent.has_tab(i):
					go_tab(i)
			_:
				return
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			go(spread + 1)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			go(spread - 1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_acc_x = 0.0
				_press_at = e.position
			elif e.position.distance_to(_press_at) < 8.0:
				click_at()   # a click, not a drag: a tab or a button
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_acc_x += e.relative.x   # grab the page and pull it: dragging left turns to the next page
		if _acc_x < -90.0:
			_acc_x = 0.0
			go(spread + 1)
		elif _acc_x > 90.0:
			_acc_x = 0.0
			go(spread - 1)


var _press_at := Vector2.ZERO
