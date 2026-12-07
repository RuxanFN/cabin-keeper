class_name LaneTracks
extends Node
## Tyre tracks pressed into the village lane's snow (build_road.py Road_lane / Look_lanesnow, shaders/snow_road.gdshader).
## A depth map over the lane's bounds, 5 cm a texel, in 256x256 chunks of a Texture2DArray: only the chunks that changed are
## uploaded, at most 20 times a second. Each wheel touching the lane presses a dent from where it touched last tick to where it
## touches now: a floor with tread bars across it, soft walls and a low rim of pushed-up snow either side. A dent only deepens,
## and a rim never fills a dent. Look_lanesnow is fine enough (8.7 cm across, 25 cm along) for the shader to sink its vertices
## into the dent; the normal and the shading come from the map per pixel. The road zone sits at the world origin, so the map's
## world x, z are the lane's own.

const T := 0.05          ## metres a texel
const CH := 256          ## texels a chunk side
const DEPTH := 0.07      ## how deep a tyre sinks
const RIM := 0.022       ## how high the snow it pushes aside stands
const HALF_W := 0.13     ## half a tyre's width (drive_car.tscn wheels)
const WALL := 0.05       ## the dent's soft wall
const RIM_W := 0.08      ## the rim's width past the wall
const TREAD := 0.11      ## tread bars this far apart along the track
const EMPTY := Color(0, 0, 0)

var mat: ShaderMaterial
var origin := Vector2.ZERO
var n := Vector2i.ONE      ## chunks across x, z
var chunks: Array[Image] = []
var tex := Texture2DArray.new()
var car: VehicleBody3D
var _last := {}            ## wheel -> [last contact (Vector2), distance along its track]
var _dirty := {}
var _up := 0.0
var deepest := 0.0          ## the deepest dent so far (the --village check reads it)


func _init(lane: Array[Vector3], mat_: ShaderMaterial) -> void:
	name = "LaneTracks"
	mat = mat_
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in lane:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	origin = lo - Vector2(4, 4)
	var span := hi - lo + Vector2(8, 8)
	n = Vector2i(ceili(span.x / (T * CH)), ceili(span.y / (T * CH)))


func _ready() -> void:
	for i in n.x * n.y:
		var img := Image.create_empty(CH, CH, false, Image.FORMAT_RF)
		img.fill(EMPTY)
		chunks.append(img)
	tex.create_from_images(chunks)
	mat.set_shader_parameter("tracks", tex)
	mat.set_shader_parameter("track_rect", Vector4(origin.x, origin.y, T, 0))
	mat.set_shader_parameter("track_n", n)


func _physics_process(dt: float) -> void:
	if car == null:
		car = _find_car()
		if car == null:
			return
	for w in car.get_children():
		if not w is VehicleWheel3D:
			continue
		var wh := w as VehicleWheel3D
		var body := wh.get_contact_body() if wh.is_in_contact() else null
		if body == null or not (String(body.name).begins_with("Road_lane") or String(body.name).begins_with("Look_lane")):   # (--road gives the look mesh a collider too)
			_last.erase(wh)
			continue
		var p3 := wh.get_contact_point()
		var p := Vector2(p3.x, p3.z)
		if not _last.has(wh):
			_last[wh] = [p, 0.0]
			continue
		var a: Vector2 = _last[wh][0]
		var d := a.distance_to(p)
		if d < 0.02:
			continue
		if d < 2.0:   # (a jump is a teleport, not a skid)
			_press(a, p, _last[wh][1])
		_last[wh] = [p, _last[wh][1] + d]
	_up += dt
	if _up >= 0.05 and not _dirty.is_empty():
		_up = 0.0
		for c in _dirty:
			tex.update_layer(chunks[c], c)
		_dirty.clear()


func _find_car() -> VehicleBody3D:
	for v in get_tree().root.find_children("*", "VehicleBody3D", true, false):
		if v.has_method("forward_speed"):   # drive_car.gd, the keeper's car
			return v
	return null


## Press one tyre from a to b (world x, z); `s0` is how far along its track a lies, for the tread bars.
func _press(a: Vector2, b: Vector2, s0: float) -> void:
	var ab := b - a
	var L2 := ab.length_squared()
	var reach := HALF_W + WALL + RIM_W
	var t0 := ((a.min(b) - Vector2(reach, reach) - origin) / T).floor()
	var t1 := ((a.max(b) + Vector2(reach, reach) - origin) / T).ceil()
	var lim := Vector2(n.x * CH - 1, n.y * CH - 1)
	t0 = t0.clamp(Vector2.ZERO, lim)
	t1 = t1.clamp(Vector2.ZERO, lim)
	for ty in range(int(t0.y), int(t1.y) + 1):
		for tx in range(int(t0.x), int(t1.x) + 1):
			var c := origin + (Vector2(tx, ty) + Vector2(0.5, 0.5)) * T
			var t := clampf((c - a).dot(ab) / L2, 0.0, 1.0)
			var l := c.distance_to(a + ab * t)
			if l >= reach:
				continue
			var along := s0 + t * sqrt(L2)
			var bar := smoothstep(0.18, 0.3, absf(fposmod(along / TREAD, 1.0) - 0.5))   # a lug pressed in deeper
			var v := 0.0
			if l < HALF_W + WALL:
				v = -DEPTH * (0.82 + 0.18 * bar) * (1.0 - smoothstep(HALF_W - 0.02, HALF_W + WALL, l))
			if l > HALF_W + WALL * 0.4:
				v += RIM * sin(PI * clampf((l - HALF_W - WALL * 0.4) / (RIM_W + WALL * 0.6), 0.0, 1.0))
			_put(tx, ty, v)


func _put(tx: int, ty: int, v: float) -> void:
	var ci := (ty / CH) * n.x + tx / CH
	var img := chunks[ci]
	var x := tx % CH
	var y := ty % CH
	var cur := img.get_pixel(x, y).r
	var nv := minf(cur, v) if v < 0.0 else (maxf(cur, v) if cur >= 0.0 else cur)
	if nv != cur:
		img.set_pixel(x, y, Color(nv, 0, 0))
		deepest = minf(deepest, nv)
		_dirty[ci] = true
