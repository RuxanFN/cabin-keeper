class_name StoryProps
extends Node3D
## What the story leaves in the cabin (port PR 13; 1.0 buildVisitorShelf, buildKeepsakes, adaNote, placeParcel, hangPainting,
## hangSword): the visitors' shelf with each special visitor's gift in its own cubby, the keepsakes along the mantel, Ada's note
## (E reads the night's letter), Dot's parcel on the table, Inge's painting over the bed, Sir Rowan's sword over the fire.
## A child of Story, itself under Guests, so positions are the 1.0 cabin coordinates. Everything is rebuilt from GameState.g.

const SD := preload("res://data/story_data.gd")
const SHELF_AT := Vector3(-3.98, 1.2, 2.05)
const SHELF_RY := PI / 2.0
const PAINTING_AT := Vector3(3.96, 1.72, 0.6)
const SWORD_AT := Vector3(0, 2.2, -2.43)
const MOUSE_AT := Vector3(-1.0, 1.62, -2.4)
const NOTE_AT := Vector3(-0.75, 1.622, -2.38)

var mgr: Guests
var _shelf: Node3D
var _keep: Node3D
var _parcel: Node3D
var _painting: Node3D
var _sword: Node3D
var _note: Node3D


func _init(m: Guests = null) -> void:
	mgr = m
	name = "StoryProps"


func _ready() -> void:
	build_shelf()
	build_keepsakes()
	build_note()
	place_parcel()
	hang_painting()
	hang_sword()


func _g() -> Dictionary:
	return GameState.g


func _clone(nm: String) -> Node3D:
	return Hands.clone_item(nm, true)


func _usable(at: Vector3, radius: float, label: Callable, on_used := Callable()) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	u.pick_radius = 0.3
	u.label = label
	if on_used.is_valid():
		u.used.connect(func(_p): on_used.call())
	return u


# ---------------------------------------------------------------- the visitors' shelf

## 1.0 SHELF_CUBBY: nine cubbies, three across and three up, in the shelf's own frame (x, the cubby floor, z).
static func cubby(i: int) -> Vector3:
	return Vector3([-0.31, 0.0, 0.31][i % 3], [0.63, 0.33, 0.03][i / 3], 0.1)


func build_shelf() -> void:
	if _shelf == null:
		_shelf = Node3D.new()
		_shelf.name = "VisitorShelf"
		_shelf.position = SHELF_AT
		_shelf.rotation.y = SHELF_RY
		add_child(_shelf)
		var u := _usable(Vector3(0, 0.3, 0.4), 1.7, func():
			var n: int = (_g().visitGifts as Dictionary).size()
			return "The visitors' shelf · " + ("%d of 9 gifts from special visitors" % n if n else "empty, for now. Special visitors leave gifts"))
		_shelf.add_child(u)
	for c in _shelf.get_children():
		if c.has_meta("gift"):
			c.free()
	var got: Dictionary = _g().visitGifts
	for i in SD.SHELF_ORDER.size():
		var k: String = SD.SHELF_ORDER[i]
		if not got.has(k):
			continue
		var m := _clone("Visit_" + k)
		if m == null:
			continue
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s) as BaseMaterial3D
				if mat and mat.resource_name != "" and RegEx.create_from_string("Glass|Ice|Jar|Bottle").search(mat.resource_name):
					var cl := mat.duplicate() as BaseMaterial3D
					cl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					cl.albedo_color.a = 0.78 if "Ice" in mat.resource_name else 0.32
					mi.set_surface_override_material(s, cl)
		m.position = cubby(i)
		m.set_meta("gift", k)
		_shelf.add_child(m)


# ---------------------------------------------------------------- the mantel

func _box(parent: Node3D, size: Vector3, col: Color, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _round(parent: Node3D, mesh: Mesh, col: Color, at: Vector3, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.4 if metal > 0.0 else 0.85
	mat.metallic = metal
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## 1.0 buildKeepsakes(): each keepsake stands on the mantel, 16 cm apart from the left, as its own little model.
func build_keepsakes() -> void:
	if _keep:
		_keep.free()
	_keep = Node3D.new()
	_keep.name = "Keepsakes"
	add_child(_keep)
	var ks: Array = _g().keepsakes
	if not ks.any(func(k): return k.kind == "mouse"):   # Biscuit's own mouse, there from the first night (older saves may have one from a guest)
		_mouse(MOUSE_AT, "Biscuit's knitted mouse")
	for i in ks.size():
		var k: Dictionary = ks[i]
		var g := Node3D.new()
		g.position = Vector3(-0.42 + i * 0.16, 1.62, -2.43)
		if k.kind == "mouse":
			_mouse(g.position, "A knitted mouse · from %s, night %d" % [k.from, int(k.night)])
			g.free()
			continue
		_keep.add_child(g)
		_keepsake(g, String(k.kind))
		g.add_child(_usable(Vector3(0, 0.05, 0.1), 1.8, func():
			var nm := String(SD.KEEPSAKES[k.kind])
			return "%s · from %s, night %d" % [nm[0].to_upper() + nm.substr(1), k.from, int(k.night)]))


func _toy() -> CatToy:
	return get_tree().get_first_node_in_group("cat_toy") as CatToy


## The knitted mouse on the mantel: E tosses it for Biscuit (CatToy). `what` is its name while she is not about.
func _mouse(at: Vector3, what: String) -> void:
	var g := Node3D.new()
	g.position = at
	_keep.add_child(g)
	_keepsake(g, "mouse")
	g.add_to_group("mantel_mouse")
	var toy := _toy()
	g.visible = toy == null or toy.st == "home"
	_keep.add_child(_usable(at + Vector3(0, 0.05, 0.1), 1.8, _mouse_label.bind(what), _toss_mouse))


func _mouse_label(what: String) -> String:
	var toy := _toy()
	if toy == null or not toy.cat.is_visible_in_tree() or toy.cat.carried:
		return what
	return "E: toss the knitted mouse for " + toy.cat.cat_name() if toy.st == "home" else ""


func _toss_mouse() -> void:
	var toy := _toy()
	if toy and toy.st == "home" and toy.cat.is_visible_in_tree() and not toy.cat.carried:
		toy.toss()


func _keepsake(g: Node3D, kind: String) -> void:
	var tin := Color.hex(0xC9CDD2FF)
	match kind:
		"bird", "mouse", "watch", "globe":
			var m := _clone({"bird": "Keep_bird", "mouse": "Keep_mouse", "watch": "Find_watch", "globe": "Keep_globe"}[kind])
			if m:
				if kind == "bird":
					m.rotation.y = -0.75
				elif kind == "mouse":
					m.rotation.y = 0.55
				if kind != "globe":
					m.scale = Vector3.ONE * 1.3
				if kind == "watch":
					m.position.y = 0.046
				if kind == "globe":
					for mi in m.find_children("*", "MeshInstance3D", true, false):
						for s in mi.mesh.get_surface_count():
							var mat := mi.get_active_material(s) as BaseMaterial3D
							if mat and "Glass" in mat.resource_name:
								var cl := mat.duplicate() as BaseMaterial3D
								cl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
								cl.albedo_color.a = 0.28
								mi.set_surface_override_material(s, cl)
								mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				g.add_child(m)
		"card":
			_box(g, Vector3(0.1, 0.07, 0.004), Color.hex(0xF4E8D4FF), Vector3(0, 0.04, 0.02)).rotation.x = -0.25
		"photo":
			_box(g, Vector3(0.09, 0.11, 0.012), Color.hex(0x5A3720FF), Vector3(0, 0.055, 0)).rotation.x = -0.15
			_box(g, Vector3(0.07, 0.085, 0.004), Color.hex(0x9FB7C9FF), Vector3(0, 0.056, 0.008)).rotation.x = -0.15
		"adaphoto":
			_box(g, Vector3(0.1, 0.12, 0.012), Color.hex(0x3E2A1DFF), Vector3(0, 0.06, 0)).rotation.x = -0.15
			_box(g, Vector3(0.08, 0.095, 0.004), Color.hex(0xC9B48AFF), Vector3(0, 0.061, 0.008)).rotation.x = -0.15
		"cone":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.03
			cm.bottom_radius = 0.0
			cm.height = 0.08
			cm.radial_segments = 8
			_round(g, cm, Color.hex(0x6E4A2EFF), Vector3(0, 0.04, 0)).rotation.x = PI
		"star":
			var sm := SphereMesh.new()
			sm.radius = 0.045
			sm.height = 0.09
			sm.radial_segments = 4
			sm.rings = 2
			var mi := _round(g, sm, tin, Vector3(0, 0.05, 0), 0.6)
			mi.scale = Vector3(1, 1, 0.25)
		"bell":
			var bm := SphereMesh.new()
			bm.radius = 0.03
			bm.height = 0.06
			_round(g, bm, Color.hex(0xD9A441FF), Vector3(0, 0.03, 0), 0.6)
		"candle":
			var cy := CylinderMesh.new()
			cy.top_radius = 0.018
			cy.bottom_radius = 0.018
			cy.height = 0.08
			cy.radial_segments = 8
			_round(g, cy, Color.hex(0xF2DFA0FF), Vector3(0, 0.04, 0))
		"stone":
			var st := SphereMesh.new()
			st.radius = 0.035
			st.height = 0.07
			st.radial_segments = 8
			st.rings = 6
			_round(g, st, Color.hex(0x8A8F94FF), Vector3(0, 0.018, 0)).scale = Vector3(1.3, 0.55, 1)


# ---------------------------------------------------------------- Ada's note

## 1.0 adaNote: a folded letter on the mantel, the top third bent forward, ruled ink lines, a red wax heart.
func build_note() -> void:
	_note = Node3D.new()
	_note.name = "AdaNote"
	_note.position = NOTE_AT
	_note.rotation = Vector3(-0.3, 0.08, 0)
	add_child(_note)
	var paper := Color.hex(0xF3E6CBFF)
	var ink := Color.hex(0x6B4A36FF)
	var w := 0.19
	var h1 := 0.17
	var h2 := 0.085
	var t := 0.006
	_box(_note, Vector3(w, h1, t), paper, Vector3(0, h1 / 2.0, 0))
	var hinge := Node3D.new()
	hinge.position.y = h1
	hinge.rotation.x = 0.38
	_note.add_child(hinge)
	_box(hinge, Vector3(w, h2, t), paper, Vector3(0, h2 / 2.0, 0))
	var line := func(parent: Node3D, y: float, ln: float, x0: float) -> void:
		_box(parent, Vector3(ln, 0.0045, 0.002), ink, Vector3(-w / 2.0 + x0 + ln / 2.0, y, t / 2.0 + 0.001))
	line.call(hinge, 0.055, 0.07, 0.025)
	line.call(hinge, 0.03, 0.14, 0.025)
	for r in [[0.15, 0.14], [0.125, 0.15], [0.1, 0.12], [0.075, 0.145], [0.05, 0.09]]:
		line.call(_note, r[0], r[1], 0.025)
	line.call(_note, 0.022, 0.06, 0.105)
	var wax := Color.hex(0xB8363AFF)
	for x in [-0.009, 0.009]:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.013
		cm.bottom_radius = 0.013
		cm.height = 0.006
		cm.radial_segments = 7
		var m := _round(_note, cm, wax, Vector3(x, h1 - 0.0, t / 2.0 + 0.004))
		m.rotation.x = PI / 2.0
	var tip := CylinderMesh.new()
	tip.top_radius = 0.019
	tip.bottom_radius = 0.0
	tip.height = 0.022
	tip.radial_segments = 4
	var tm := _round(_note, tip, wax, Vector3(0, h1 - 0.014, t / 2.0 + 0.004))
	tm.rotation.z = PI
	tm.scale.z = 0.3
	_note.add_child(_usable(Vector3(0, 0.1, 0.1), 1.8, func(): return "E: read Ada's note", read_note))


## Ada's letter for the night: 1.0 `ADA_NOTES[night - 1]`, the last one on the solstice, and past it a few of the later ones in turn.
func note_index() -> int:
	var n: int = _g().night
	var notes: Array = SD.ADA_NOTES
	if n == 21:
		return notes.size() - 1
	if n < 21:
		return n - 1
	return [4, 5, 7, 8, 9, 11, 13, 14, 17][n % 9]


func read_note() -> void:
	GameState.n.readNote = true
	Sfx.play("pick_paper")
	var conv: Conversations = mgr.convo if mgr else null
	var lines: Array = SD.ADA_NOTES[note_index()]
	if conv and conv.start_voice(SD.ADA.name, String(SD.ADA.get("role", "")), lines):   # 1.0 say(ADA, lines): the dialog box, one line per click
		return
	var t := 0.0
	for l in lines:
		var s := "%s: %s" % [SD.ADA.name, l]
		get_tree().create_timer(t).timeout.connect(func(): mgr.toast(s))
		t += clampf(1.6 + String(l).length() * 0.052, 2.6, 7.5)


# ---------------------------------------------------------------- Dot's parcel, Inge's painting, Rowan's sword

func place_parcel() -> void:
	var on: bool = bool(GameState.n.get("parcel", false))
	if _parcel == null and on:
		_parcel = _clone("Prop_parcel")
		if _parcel:
			_parcel.position = Vector3(-2.3, 0.806, 1.55)
			_parcel.rotation.y = 1.72
			add_child(_parcel)
	if _parcel:
		_parcel.visible = on


func hang_sword() -> void:
	if _sword or _g().sword == null:
		return
	_sword = _clone("Deco_sword")
	if _sword:
		_sword.position = SWORD_AT
		_sword.scale = Vector3.ONE * 1.15
		add_child(_sword)


func hang_painting() -> void:
	if _painting or _g().painting == null:
		return
	_painting = _clone("Prop_painting")
	if _painting == null:
		return
	var cv := _painting.find_child("PaintingCanvas", true, false) as MeshInstance3D
	if cv:
		var m := StandardMaterial3D.new()
		m.albedo_texture = paint_cabin_scene()
		m.roughness = 0.85
		for s in cv.mesh.get_surface_count():
			cv.set_surface_override_material(s, m)
	_painting.position = PAINTING_AT
	_painting.rotation.y = -PI / 2.0
	_painting.scale = Vector3.ONE * 1.2
	add_child(_painting)


## Inge's painting: a starry dusk, two snowy ridges, pines, and the cabin with its windows lit (1.0 paintCabinScene, in blocks of
## colour: the brush strokes are a few hundred short strokes over it).
static func paint_cabin_scene() -> ImageTexture:
	const W := 512
	const H := 368
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var seed_ := 7
	var rnd := func() -> float:
		seed_ = (seed_ * 16807) % 2147483647
		return seed_ / 2147483647.0
	for y in H:
		var t := clampf(y / (H * 0.62), 0.0, 1.0)
		var c := Color("#0F1B3A").lerp(Color("#24406B"), clampf(t / 0.7, 0.0, 1.0)).lerp(Color("#4D6E8E"), clampf((t - 0.7) / 0.3, 0.0, 1.0))
		if y > H * 0.62:
			c = Color("#C9D8E8").lerp(Color("#EEF3F8"), (y - H * 0.62) / (H * 0.38))
		img.fill_rect(Rect2i(0, y, W, 1), c)
	for i in 70:
		var s := int(1.5 + rnd.call() * 1.5)
		img.fill_rect(Rect2i(int(rnd.call() * W), int(rnd.call() * H * 0.45), s, s), Color(1.0, 0.97, 0.88, 1.0))
	for ridge in [[0.52, 70.0, Color("#5B6F8C")], [0.6, 40.0, Color("#3E5470")]]:
		for x in W:
			var y: float = ridge[0] * H - ridge[1] * (0.5 + 0.5 * sin(x * 0.013 + ridge[0] * H)) - rnd.call() * 2.0
			img.fill_rect(Rect2i(x, int(y), 1, int(H * 0.64 - y)), ridge[2])
	var cx := 256
	var cy := int(H * 0.78)
	var wood := Color("#6B3F24")
	img.fill_rect(Rect2i(cx - 95, cy - 86, 190, 86), wood)
	for y in range(cy - 76, cy, 11):
		img.fill_rect(Rect2i(cx - 95, y, 190, 2), Color("#4E2D19"))
	for r in 62:   # the snowy roof, a triangle
		var half := int((r + 1) / 62.0 * 113.0)
		img.fill_rect(Rect2i(cx - half, cy - 86 - 62 + r + 4, half * 2, 1), Color("#ECF2F8"))
	for wx in [cx - 72, cx + 38]:
		img.fill_rect(Rect2i(wx, cy - 60, 34, 30), Color("#F2A64A"))
		img.fill_rect(Rect2i(wx + 6, cy - 54, 22, 18), Color("#FFE7A8"))
		img.fill_rect(Rect2i(wx + 16, cy - 60, 3, 30), Color("#3A2414"))
		img.fill_rect(Rect2i(wx, cy - 46, 34, 3), Color("#3A2414"))
	img.fill_rect(Rect2i(cx - 14, cy - 52, 28, 52), Color("#4A2A18"))
	img.fill_rect(Rect2i(cx - 9, cy - 44, 7, 7), Color("#FFD27A"))
	img.fill_rect(Rect2i(cx - 101, cy - 6, 202, 8), Color("#E9EFF6"))
	for p in [[40, 0.7, 70], [92, 0.66, 54], [440, 0.69, 76], [486, 0.73, 60], [395, 0.66, 46]]:
		var py := int(H * p[1])
		for k in 3:
			var s2: float = p[2] * (1.0 - k * 0.28)
			for r in int(s2 * 0.55):
				var hw := int(r * (0.28 + k * 0.08) * s2 / (s2 * 0.55))
				img.fill_rect(Rect2i(p[0] - hw, py - int(s2) + r + k * 4, hw * 2 + 1, 1), Color("#1F3B2E"))
	for i in 2600:   # short strokes in the colours already there
		var x := int(rnd.call() * W)
		var y2 := int(rnd.call() * H)
		var c2 := img.get_pixel(x, y2)
		var j: float = (rnd.call() - 0.5) * 0.1
		img.fill_rect(Rect2i(x, y2, 3 + int(rnd.call() * 6), 2), Color(c2.r + j, c2.g + j, c2.b + j))
	return ImageTexture.create_from_image(img)
