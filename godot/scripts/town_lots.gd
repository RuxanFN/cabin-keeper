class_name TownLots
extends Node
## The empty lots of the new side of town (town_map.py LOTS_EAST, a grey shell with PLACEHOLDER over its roof): each stands as one of the
## town's own clay houses, in another colour, until it gets a building of its own. Nobody lives in them: their windows are only lit in the
## evening. Give a lot its own model (Houses/<key> in town.tscn, a SPEC row in town_map.py) and this leaves it alone.

const SPARE := 0.5       ## m a house may be bigger than its lot: the yards keep more than that clear
const PORCH := 1.9       ## a porch's depth (town_houses.py), in front of the wall
const PANES := ["BedDark", "WinDark", "ClearGlass"]   ## all that shows of a shell behind the clay
const PAINTS := ["8E3B34", "4C6B4F", "3E5B7A", "C2963F", "D9CBB0", "7B5A41", "4A7B7D", "6E7B86", "9A5B3C", "8A93A0"]

var homes: Array = []    ## {key, clay, from (its siding's own colour), to, mesh (its panes), pane (the door's), seed}
var _t := 0.0


## On the worker thread, before town.gd stands the houses on their places: every lot gets its shell, its clay and its size.
static func fill(town: Node3D, layout: Dictionary) -> TownLots:
	var me := TownLots.new()
	me.name = "Lots"
	var kinds: Array = layout.buildings.filter(func(b): return String(b.key).begins_with("house"))
	var stand: Array = kinds.map(func(b): return [b.key, Vector2(b.x, b.z)])   # [design, where] of every house so far
	var parts := {}
	for b: Dictionary in layout.buildings:
		var key := String(b.key)
		if not key.begins_with("lot") or town.has_node("Houses/" + key):
			continue
		var at := Vector2(b.x, b.z)
		var best: Dictionary = {}
		var far := -1.0
		for k: Dictionary in kinds:   # the design that fits whose nearest twin is farthest off
			if float(k.w) > float(b.w) + SPARE or float(k.d) + float(k.porch) > float(b.d) + SPARE:
				continue
			var near := INF
			for s in stand:
				if s[0] == k.key:
					near = minf(near, at.distance_to(s[1]))
			if near > far:
				far = near
				best = k
		if best.is_empty():
			push_error("town lots: no house fits %s" % key)
			continue
		stand.append([best.key, at])
		if not parts.has(best.key):
			parts[best.key] = _panes(town, best.key)
		me._stand(town, b, best, parts[best.key])
	return me


## A design's shell: its panes as one mesh, its door, and its siding's colour.
static func _panes(town: Node3D, house: String) -> Dictionary:
	var shell := town.get_node("Buildings").find_child("Bld_" + house, true, false) as Node3D
	var src := (shell.find_child("Bld_%sMesh" % house, true, false) as MeshInstance3D).mesh
	var mesh := ArrayMesh.new()
	var from := Color.WHITE
	for i in src.get_surface_count():
		var m := src.surface_get_material(i) as BaseMaterial3D
		if m.resource_name in PANES:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(i))
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		elif m.resource_name.begins_with("Sid"):
			from = m.albedo_color
	return {"mesh": mesh, "from": from, "door": shell.find_child("HomeDoor*", false, false)}


func _stand(town: Node3D, b: Dictionary, like: Dictionary, part: Dictionary) -> void:
	var key := String(b.key)
	# its front (the porch's, if it has one) where the lot's was, so the walk still meets the step
	var out := Basis(Vector3.UP, float(b.yaw)).z * ((float(b.d) - float(like.d)) / 2.0 - float(like.porch))
	b.x = float(b.x) + out.x
	b.z = float(b.z) + out.z
	b.like = like.key
	for k in ["w", "d", "h", "porch"]:
		b[k] = like[k]
	var clay := town.get_node("Houses/" + String(like.key)).duplicate() as Node3D
	clay.name = key
	town.get_node("Houses").add_child(clay)
	var old := town.get_node("Buildings").find_child("Bld_" + key, true, false) as Node3D
	var shell := Node3D.new()
	shell.transform = Transform3D(old.transform.basis, Vector3(b.x, old.position.y, b.z) + old.transform.basis.z * float(b.d) / 2.0)
	var over := old.get_parent()
	over.remove_child(old)
	old.free()
	shell.name = "Bld_" + key
	over.add_child(shell)
	var mi := MeshInstance3D.new()
	mi.name = "Bld_%sMesh" % key
	mi.mesh = part.mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the clay's covers it
	mi.set_meta("moves", true)   # its panes change by the hour: StaticBatch leaves it be
	shell.add_child(mi)
	var door := (part.door as Node3D).duplicate() as Node3D
	door.name = "HomeDoor"
	shell.add_child(door)
	var n := key.trim_prefix("lot").to_int()
	homes.append({"key": key, "clay": clay, "from": part.from, "to": Color(PAINTS[(n * 7) % PAINTS.size()]), "mesh": mi,
		"pane": door.find_child("HomeLeafPane*", true, false), "seed": fposmod(n * 0.618, 1.0)})


func _ready() -> void:
	var mats := {}
	for o in homes:   # ClayLook has dressed them by now
		for mi: MeshInstance3D in o.clay.find_children("NoColHouse*", "MeshInstance3D", true, false):
			var m := mi.get_surface_override_material(0) as ShaderMaterial
			if m == null:   # the lantern's flame
				continue
			var k := [m, o.to]
			if not mats.has(k):
				mats[k] = m.duplicate()
				mats[k].set_shader_parameter("repaint", 1.0)
				mats[k].set_shader_parameter("paint_from", o.from)
				mats[k].set_shader_parameter("paint_to", o.to)
			mi.set_surface_override_material(0, mats[k])
	_show(NightClock.sky_hour())


func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 1.0
		_show(NightClock.sky_hour())


## [downstairs, upstairs] lit at `h`, `s` (0..1) the household's own habits: down from dusk, up toward bedtime, a while before work.
static func lit(h: float, s: float) -> Array:
	var c := fposmod(h, 24.0)
	if NightSky.sun_direction(h - s * 0.75).y >= TownHome.LIGHTS_BELOW:
		return [false, false]
	if c < 12.0:
		return [c > 5.5 + s, c > 5.0 + s and c < 6.5 + s]
	var bed := 21.5 + s * 2.4
	return [c < bed - 0.4, c > bed - 1.5 and c < bed]


func _show(h: float) -> void:
	for o in homes:
		var on := lit(h, o.seed)
		if o.get("on") == on:
			continue
		o.on = on
		var mesh: Mesh = o.mesh.mesh
		var glow: Material = o.pane.mesh.surface_get_material(0)
		var dark: Material = null
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i).resource_name == "BedDark":
				dark = mesh.surface_get_material(i)
		for i in mesh.get_surface_count():
			match mesh.surface_get_material(i).resource_name:
				"ClearGlass": o.mesh.set_surface_override_material(i, glow if on[0] else dark)
				"BedDark": o.mesh.set_surface_override_material(i, glow if on[1] else dark)
		o.pane.set_surface_override_material(0, glow if on[0] else dark)


## `--inn --check` (--only air): "" or why. No shell left, each house inside its lot, no twins side by side, windows by the hour.
func check() -> String:
	var town := get_parent()
	if homes.size() != 48:
		return "town lots: %d of 48 have a house" % homes.size()
	for n in town.get_node("Buildings").find_children("Bld_lot*Mesh", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count():
			if n.mesh.surface_get_material(i).resource_name.begins_with("Lot"):
				return "town lots: %s is still a placeholder" % n.name
	var all: Array = town.layout.buildings
	for i in all.size():
		for j in i:
			var a: Dictionary = all[i]
			var b: Dictionary = all[j]
			if a.get("like", a.key) == b.get("like", b.key) and Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) < 15.0:
				return "town lots: %s and %s are twins side by side" % [a.key, b.key]
	if lit(13.0, 0.5) != [false, false] or lit(20.0, 0.5) != [true, false] or lit(22.2, 0.5) != [true, true] or lit(26.0, 0.5) != [false, false]:
		return "town lots: the windows do not go by the hour"
	return ""
