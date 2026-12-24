class_name CheckStreets
## `--inn --check` (world.gd, before the shops' props): the town's roads, kerbs and sidewalks (blender/town_map.py, streets.py)
## have no holes or steps. Rays go straight down on a STEP m grid over the whole town. Snow with road either side of it, or a
## patch under PATCH m2 with paving all round it, is a hole; paving that jumps by more than RISE to the paving next to it is a step.
## Returns "" or where.

const STEP := 0.4
const RISE := 0.3
const PATCH := 1.5
const ROAD := ["Road", "Park", "Dash", "Manhole", "Drain"]
const AREA := Rect2(-19.83, -73.93, 226.0, 184.0)   ## town x and z: every street (off the models' 0.4 m grid: a ray right on the edge two meshes share can miss both)
const WALK := ["Sidewalk", "Curb", "SquareFlags", "SquareBed", "Round", "CBWalk"]
const SNOW := ["Ground", "Road_terrain"]


static func run(town: Node3D) -> String:
	var space := town.get_world_3d().direct_space_state
	var nx := int(AREA.size.x / STEP)
	var nz := int(AREA.size.y / STEP)
	var kind := PackedByteArray()   # 1 walk or kerb, 2 snow, 3 road, 0 anything else (a wall, a lamp, the river)
	var top := PackedFloat32Array()
	kind.resize(nx * nz)
	top.resize(nx * nz)
	var paved := 0
	for i in nx:
		for j in nz:
			var q := Vector3(AREA.position.x + i * STEP, 1.3, AREA.position.y + j * STEP)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(town.to_global(q), town.to_global(q + Vector3.DOWN * 1.8)))
			if hit.is_empty() or not hit.collider is Node:
				continue
			var n := String((hit.collider as Node).get_parent().name)
			top[i * nz + j] = town.to_local(hit.position).y
			if SNOW.any(func(p): return n.begins_with(p)):
				kind[i * nz + j] = 2
			elif ROAD.any(func(p): return n.begins_with(p)):
				kind[i * nz + j] = 3
				paved += 1
			elif WALK.any(func(p): return n.begins_with(p)):
				kind[i * nz + j] = 1
				paved += 1
	var holes: Array[String] = []
	var steps: Array[String] = []
	var seen := PackedByteArray()
	seen.resize(nx * nz)
	for i in range(1, nx - 1):
		for j in range(1, nz - 1):
			var k := i * nz + j
			var at := "(%.1f, %.1f)" % [AREA.position.x + i * STEP, AREA.position.y + j * STEP]
			if kind[k] == 2 and (kind[k - 1] == 3 and kind[k + 1] == 3 or kind[k - nz] == 3 and kind[k + nz] == 3):
				holes.append(at)
			elif kind[k] == 2 and seen[k] == 0:
				var patch := [k]   # everything not paved that joins on to it
				seen[k] = 1
				var n := 0
				while n < patch.size():
					var c: int = patch[n]
					n += 1
					for d in [1, -1, nz, -nz]:
						var o: int = c + d
						if o >= 0 and o < seen.size() and seen[o] == 0 and (kind[o] == 2 or kind[o] == 0):
							seen[o] = 1
							patch.append(o)
				if patch.size() * STEP * STEP < PATCH:
					holes.append("%s y %.3f" % [at, top[k]])
			if kind[k] & 1 and (kind[k + 1] & 1 and absf(top[k] - top[k + 1]) > RISE or kind[k + nz] & 1 and absf(top[k] - top[k + nz]) > RISE):
				steps.append(at)
	print("streets: %d m2 of paving, %d holes, %d steps" % [roundi(paved * STEP * STEP), holes.size(), steps.size()])
	if paved * STEP * STEP < 2500.0:
		return "streets: only %d m2 of paving found (stale colliders? --inn --bake-colliders)" % roundi(paved * STEP * STEP)
	if not holes.is_empty():
		return "streets: snow shows through the paving at town %s" % ", ".join(holes.slice(0, 24))
	if not steps.is_empty():
		return "streets: the paving jumps at town %s" % ", ".join(steps.slice(0, 12))
	return ""
