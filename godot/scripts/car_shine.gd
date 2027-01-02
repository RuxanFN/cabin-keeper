class_name CarShine
extends ReflectionProbe
## What cars mirror, and the shade under them. The world has no environment reflections (NightSky.three_look), so paint and chrome
## could only mirror what was on screen (SSR), in patches that went as you turned. This one probe, by the car nearest the
## camera, takes in the sky, the trees and the snow for every car round it, and only for cars: they alone are on LAYER.
## It is still until that car has gone STEP metres or the hour has moved on, so a parked car costs nothing.

const LAYER := 1 << 10   ## the outsides of cars, off layer 1, so the probe in the middle of one does not see it
const INSIDE := 1 << 9   ## and what is in or on them: the cabin, the riders, the cat, the crates. Off layer 1 too, but they mirror nothing
const UNDER := 1 << 7    ## what hangs under the keeper's car: as LAYER, but the driver's camera leaves it out
const STEP := 6.0
const EVERY := 2.0      ## s at least between two pictures
const AFAR := Fire.SNOW_LAYER | PerfTune.FAR_LAYER | CarCockpit.SUN_LAYER   ## the snow, the ranges (and the sky): that picture costs nothing you can measure
const ALL := 1 | AFAR    ## with the trees and houses it is 8 to 12 ms in one frame, every 2 s of the drive: only once you have been STILL
const STILL := 1.0       ## s
const REACH := 80.0      ## m, the box round the probe in which cars take its picture
## Kevin's pick (2026-12-28): deep paint with a soft sheen and dark, warm old chrome, never bright silver.
## Name -> [roughness, metallic, specular, colour if not the model's]. A clearcoat never takes a probe's picture, so the paint does.
const CHROME := Color(0.77, 0.68, 0.59)
const FINISH := {
	"CarPaintBlue": [0.24, 0.0, 0.6], "CarBandCream": [0.28, 0.0, 0.55], "CarPaint": [0.22, 0.0, 0.6], "NpcRoof": [0.28, 0.0, 0.55],
	"CarChrome": [0.14, 0.95, 0.5, CHROME], "NpcChrome": [0.16, 0.95, 0.5, CHROME], "CarSatin": [0.3, 0.85, 0.5, Color(0.72, 0.64, 0.56)],
	"CarMirrorGlass": [0.03, 1.0, 0.5],
}
const WORN := ["CarPaintBlue", "CarBandCream", "CarSatin", "CarChrome", "CarWheelCream"]   ## car_wear.py
const WEAR := preload("res://assets/car/car_wear.png")
const WEAR_ROUGH := preload("res://assets/car/car_wear_rough.png")
const DEEP := 0.45   ## how bright the picture is in the paint: more of it washed the blue out

static var _shade_tex: ImageTexture

var _at := Vector3.INF
var _hour := -99.0
var _wait := 0.0
var _seen_from := Vector3.INF   ## where the camera was
var _still := 0.0               ## s it has been there


func _init() -> void:
	name = "CarShine"
	top_level = true
	size = Vector3(REACH, 40.0, REACH)
	blend_distance = 10.0
	intensity = DEEP
	max_distance = 1600.0   # the ranges
	ambient_mode = AMBIENT_DISABLED
	update_mode = UPDATE_ONCE   # moving it draws it again
	reflection_mask = LAYER | UNDER
	cull_mask = ALL
	mesh_lod_threshold = 4.0   # 256 px a side
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## A car's model: its outside takes the probe and a waxed finish. `inside`: nodes that keep their own look (the cabin).
static func dress(car: Node3D, model: Node, inside := PackedStringArray()) -> void:
	car.add_to_group("shiny_cars")
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name) in inside:
			continue
		Fire.put_on(mi, mi.layers & ~1 | LAYER)
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m == null or not FINISH.has(m.resource_name):
				continue
			var f: Array = FINISH[m.resource_name]
			m.roughness = f[0]
			m.metallic = f[1]
			m.metallic_specular = f[2]
			m.clearcoat_enabled = false
			if f.size() > 3:
				m.albedo_color = f[3]


## Forty winters on the keeper's own truck: what car_wear.py painted lies over its paint, whatever colour the garage gave it, and is dull where the paint shines.
static func age(model: Node) -> void:
	var seen := {}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m == null or seen.has(m) or not m.resource_name in WORN:
				continue
			seen[m] = true
			m.detail_enabled = true
			m.detail_albedo = WEAR
			if m.metallic < 0.5:
				m.roughness = 1.0
				m.roughness_texture = WEAR_ROUGH


## The shade under a car, in any light: the sky's light hardly reaches there. `box`: its footprint, metres.
static func shade(car: Node3D, box := Vector2(1.95, 4.7), mid := 0.25) -> Decal:
	var d := Decal.new()
	d.name = "UnderShade"
	d.texture_albedo = _shade()
	d.size = Vector3(box.x * 1.5, 1.0, box.y * 1.25)
	d.position = Vector3(0, 0.05, mid)
	d.upper_fade = 0.6
	d.lower_fade = 0.6
	d.cull_mask = 0xFFFFF & ~(LAYER | UNDER | INSIDE | CarCockpit.CABIN_LAYER | KeeperBody.LAYER | Guest.FACE_LAYER)
	d.distance_fade_enabled = true
	d.distance_fade_begin = 50.0
	d.distance_fade_length = 15.0
	car.add_child(d)
	return d


static func _shade() -> ImageTexture:
	if _shade_tex:
		return _shade_tex
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 64:
			var u := absf((x + 0.5) / 32.0 - 1.0)
			var v := absf((y + 0.5) / 64.0 - 1.0)
			var a := smoothstep(1.0, 0.58, u) * smoothstep(1.0, 0.76, v)
			img.set_pixel(x, y, Color(0.02, 0.03, 0.07, a * 0.95))
	img.generate_mipmaps()
	_shade_tex = ImageTexture.create_from_image(img)
	return _shade_tex


func _process(dt: float) -> void:
	_wait -= dt
	var cam := get_viewport().get_camera_3d()
	if cam:
		_still = _still + dt if cam.global_position.distance_to(_seen_from) < 0.5 * dt + 0.002 else 0.0
		_seen_from = cam.global_position
	if _wait > 0.0 or cam == null:
		return
	var near: Node3D = null
	for c: Node3D in get_tree().get_nodes_in_group("shiny_cars"):
		if c.is_visible_in_tree() and (near == null or c.global_position.distance_squared_to(cam.global_position) < near.global_position.distance_squared_to(cam.global_position)):
			near = c
	if near == null or near.global_position.distance_to(cam.global_position) > 60.0:
		return
	var p := near.global_position + Vector3.UP * 1.0
	var h := NightClock.sky_hour()
	var still := _still > STILL
	if p.distance_to(_at) < STEP and (not still or cull_mask == ALL and absf(h - _hour) < 0.1):
		return
	cull_mask = ALL if still or _at == Vector3.INF else AFAR
	_wait = EVERY
	if p.distance_to(_at) < 0.01:
		p.y += 0.02   # only a move draws it again
	for g: GeometryInstance3D in near.find_children("*", "GeometryInstance3D", true, false):   # whatever got in since the last time
		if g.layers & 1:
			Fire.put_on(g, g.layers & ~1 | INSIDE)
	_at = p
	_hour = h
	global_position = p
