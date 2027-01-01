class_name CarCockpit
extends Node3D
## The driver's seat of the keeper's car (first-person drive), a child of drive_car made in its `_ready`. The cabin is
## `blender/car_cabin.py`: `SteerWheel` turns with the steering and carries the keeper's mittens (the same arms as on foot,
## `Hands._make_arm`, gripped at ten to two and re-aimed at the shoulders every frame), `NeedleSpeed`/`NeedleFuel` read
## the speed and the tank, the dials and the radio window glow amber after dusk, and `DriverEye` is where the head sits.
## The head rides the car on a soft spring (it lags a little on bumps, nods under the brakes, leans out of a turn) and keeps
## only part of the body's pitch and roll, so the road stays steady. The windscreen frosts at the edges while the car is
## parked and mists up inside when you get in; the heater clears both once the engine runs (car_glass.gdshader).
## The rear-view mirror shows the road behind: a small SubViewport camera at `MirrorView` looks along the driver's eye line
## bounced off the glass, rendered only while the driver's-seat camera is the current one.

const RIM_R := 0.175             ## car_cabin.py RIM_R
const WHEEL_TURN := 1.3          ## rad the wheel turns at full lock
const GRIPS := [150.0, 30.0]     ## degrees round the rim from three o'clock: the left mitten at ten, the right at two
const FORE := 0.42               ## keeper_arms.py: the sleeve runs .44 back from the mitten (a little of it tucks into the upper arm)
const HIP := Vector3(-0.36, 0.87, 0.42)   ## car-local: the driver's hips, sunk into the seat cushion (car_cabin.py's seat at y -.30)
const HEEL := [Vector3(-0.47, 0.66, -0.1), Vector3(-0.25, 0.66, -0.08)]   ## car-local: heels on the floor, the soles on the clutch and the throttle (PED_Y .24)
const GONE := Vector3.ONE * 0.01  ## the scale of a joint whose part of the one skinned body is not to be seen
const TORSO_K := 0.7             ## the guests' person has long legs for a short body: the seated torso is drawn smaller so the eye fits under the roof
const RECLINE := -0.2            ## rad the torso leans back into the seat, clear of your own eyes
const UPRIGHT := 0.06            ## and seen from outside: sat up, and so far forward, to where its arms reach the wheel
const FORWARD := 0.07
const THIGH := 0.3               ## hip to knee, knee to the sole
const SHIN := 0.34
const FOLLOW := 0.45             ## share of the wheel's turn the mittens go round with; the rest the rim slides through them (push-pull)
const GRIP_ARC := Vector2(26.0, 154.0)   ## degrees: the mittens stay on the rim's top arc, clear of the spokes at three and nine
const RIM_T := 0.016             ## and its tube (car_cabin.py)
const FIST := Vector3(0, -0.0295, -0.002)   ## where the rim runs through the mitten made to it (Hands "cup", keeper_arms.py round_cup(.017)), arm-local at scale 1
const PAT_AT := Vector3(-0.13, 0.33, -0.08)   ## car space, over Biscuit: where the hand pats her
const ARM_K := 0.92              ## a slim forearm in the car (on foot they are 1.7 in the view layer; at 1.15 the sleeves filled the windscreen)
const SPEED_SWEEP := -4.712389   ## rad (270 degrees clockwise) from 0 to DIAL_MPH
const DIAL_MPH := 80.0
const FUEL_SWEEP := -2.094395    ## rad (120 degrees) from E to F
const STABLE := 0.6              ## share of the car's pitch and roll the head keeps (the rest it holds level)
const HEAD_K := 90.0             ## the head's spring (about 1.5 Hz) and damping
const HEAD_C := 16.0
const HEAD_G := Vector3(0.3, 0.22, 0.4)   ## how far the head lags each axis of acceleration
const HEAD_MAX := 0.045          ## m
const FOV := 72.0
const AMBER := Color(1.0, 0.62, 0.28)
const DAY_FILL := Vector2(0.07, 0.42)   ## energy of the daylight in the cabin: deep night, full day
const FROST_RUN := 0.3           ## the heater keeps the edge frost down to this
const MIRROR_SIZE := Vector2(0.198, 0.044)   ## m, just inside car_cabin.py's RearMirrorGlass (.205 x .048)
const MIRROR_PX := Vector2i(360, 80)
const MIRROR_HZ := 20.0          ## a second look at the whole world, so not at every frame
const MIRROR_FOV := 11.0         ## degrees tall: a little wider than a real mirror's, so the road reads
const TWIN_LAYER := 1 << 20      ## above what any other camera sees
const GLASS_IN := 0.06           ## the side windows' tint from the seat...
const GLASS_OUT := 0.42          ## ...and from anywhere else (build_car.py GLASS)
const CABIN_LAYER := 1 << 15     ## what the daylight in the cabin falls on (`_day`), so it never spills onto the snow outside
const SUN_LAYER := 1 << 8        ## the sun and moon, once the mirror has its own copy without shadows (`_mirror_sun`)
const MIRROR_LAYER := 1 << 19    ## the mirror's own picture, kept out of its own camera

var car: VehicleBody3D
var model: Node3D
var wheel: Node3D
var cam: Camera3D
var eye := Vector3(-0.36, 1.48, 0.36)   ## car-local, from DriverEye
var arms: Array[Node3D] = []
var _shoulders: Array[Vector3] = []
var driver: KeeperBody           ## the keeper sat at the wheel: the on-foot body, seated (in first person no head, and the mittens on the wheel for forearms: `_own`)
var _fresh: Node3D               ## the pine air freshener under the mirror (car_cabin.py Freshener)
var _fresh_v := Vector2.ZERO     ## its swing: x roll, y pitch (rad)
var _fresh_a := Vector2.ZERO     ## and how fast it swings
var frost := 1.0                 ## edge frost on the glass, 0..1 (a night parked: full)
var mist := 0.0                  ## breath on the inside of the windscreen, 0..1
var heat := 0.0                  ## the heater, 0 cold to 1 warm: it takes a minute or so of running to come up
var wiping := false              ## right mouse held: the left mitten leaves the wheel and rubs the windscreen
var _palm: Node3D               ## the right mitten open, while it pats Biscuit (_pat)
var _pat_k := 0.0                ## 0 on the wheel, 1 over her
var _pat_t := 0.0
var _hands: Hands
var _wipe_k := 0.0               ## 0 on the wheel, 1 at the glass
var _wipe_t := 0.0
var _breath_t := 0.0
var _ws: AABB                    ## the windscreen's box, car-local (build_car.py pane_uv: the UVs span it exactly)
var dome := 0.0                  ## the dome light, 0..1 (drive_car lights it while you climb in or out after dark)
var dome_on := false             ## L in the car: the cabin light switched on (stays on parked, until switched off)
var _wheel_rest: Basis
var _needles := {}               ## name -> [node, rest]
var _speed_k := 0.0
var _fuel_k := 0.0
var _glow := 0.0
var _mats := {}                  ## GaugeFace / RadioDial / DomeLens -> [duplicated materials]
var _lamp: OmniLight3D
var _dome_lamp: OmniLight3D
var _day: OmniLight3D            ## the sky's light bounced round the cabin: with the roof's shadow and no GI in a moving car, it was black at noon
var _last_v := Vector3.ZERO
var _acc := Vector3.ZERO         ## the car's acceleration, car-local, smoothed
var _head := Vector3.ZERO
var _head_v := Vector3.ZERO
var _t := 0.0
var _jolt := Vector3.ZERO        ## the mittens knocked on the rim (a puddle, slush, ice): wheel-local, springs back
var _jolt_v := Vector3.ZERO
var _mirror_view: Node3D         ## MirrorView: on the glass, local +Z toward the driver
var _mirror_vp: SubViewport
var _mirror_cam: Camera3D
var _mirror_glass: MeshInstance3D   ## the picture on the glass, only while you look from the seat: before its first one it is leftover video memory, which glared like a lamp
var _sun: DirectionalLight3D
var _mirror_sun: DirectionalLight3D   ## the sun's twin that only the mirror sees: its shadows were 1,000 draw calls for a picture 80 pixels tall
var _mirror_t := 0.0             ## s to the mirror's next picture


func _ready() -> void:
	car = get_parent()
	model = car.get_node("Model")
	wheel = model.find_child("SteerWheel")
	if wheel:
		_wheel_rest = wheel.basis
	for n in ["NeedleSpeed", "NeedleFuel"]:
		var nd: Node3D = model.find_child(n)
		if nd:
			_needles[n] = [nd, nd.basis]
	var e: Node3D = model.find_child("DriverEye")
	if e:
		eye = car.global_transform.affine_inverse() * e.global_position
	var ws := model.find_child("Windshield") as MeshInstance3D
	if ws:
		_ws = (car.global_transform.affine_inverse() * ws.global_transform) * ws.get_aabb()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.resource_name == "CarGlass" and mi.get_surface_override_material(s) == null:   # its own copy, clearer from the seat (_process)
				m = m.duplicate()
				mi.set_surface_override_material(s, m)
				_mats.get_or_add("CarGlass", []).append(m)
			if m and m.resource_name in ["GaugeFace", "RadioDial", "DomeLens"]:
				m = m.duplicate()
				m.emission_enabled = true
				m.emission = AMBER if m.resource_name != "DomeLens" else Color(1, 0.88, 0.66)
				m.emission_energy_multiplier = 0.0
				if m.resource_name == "GaugeFace":   # the printed face lights, its ink stays dark
					m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					m.emission_texture = m.albedo_texture
					m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				m.disable_receive_shadows = m.resource_name == "GaugeFace"   # the bezel's shadow made the dials scowl
				mi.set_surface_override_material(s, m)
				_mats.get_or_add(m.resource_name, []).append(m)
	cam = Camera3D.new()
	cam.cull_mask = 0xFFFFF & ~CarShine.UNDER
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # placed every frame from the car's interpolated transform
	cam.fov = FOV
	cam.near = 0.03                # the mittens on the wheel are close
	add_child(cam)
	_lamp = OmniLight3D.new()      # the dials' own glow on the dash, the wheel and the mittens
	_lamp.light_color = AMBER.lerp(Color(1, 0.86, 0.68), 0.6)
	_lamp.omni_range = 0.55
	_lamp.omni_attenuation = 0.3   # the arm turning the wheel passes a hand from it: at 1 the green sleeve burned mustard
	_lamp.light_energy = 0.0
	_lamp.position = eye + Vector3(0, -0.3, -0.5)
	add_child(_lamp)
	_dome_lamp = OmniLight3D.new()
	_dome_lamp.light_color = Color(1, 0.86, 0.62)
	_dome_lamp.omni_range = 1.6
	_dome_lamp.light_energy = 0.0
	_dome_lamp.position = Vector3(0, 1.59, 0.5)
	add_child(_dome_lamp)
	_day = OmniLight3D.new()
	_day.position = Vector3(0, 1.41, 0.3)
	_day.omni_range = 2.6
	_day.omni_attenuation = 0.5    # soft and even, not a bulb
	_day.light_specular = 0.0      # the side windows threw it back as a white dot over the hills
	_day.light_cull_mask = CABIN_LAYER
	add_child(_day)
	_in_cabin(model)
	_fresh = model.find_child("Freshener")
	_mirror_view = model.find_child("MirrorView")
	if _mirror_view and DisplayServer.get_name() != "headless":   # nothing to see headless, and its renders there crashed the dummy renderer
		_mirror()


## Puts everything under `n` in the cabin's daylight.
func _in_cabin(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.layers |= CABIN_LAYER


func _mirror() -> void:
	_mirror_vp = SubViewport.new()
	_mirror_vp.size = MIRROR_PX
	_mirror_vp.use_hdr_2d = true   # so the raw light is not cut off at white
	_mirror_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mirror_vp)
	_mirror_cam = Camera3D.new()
	_mirror_cam.top_level = true
	_mirror_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mirror_cam.fov = MIRROR_FOV
	_mirror_cam.near = 2.4   # starts past the rear glass and the bed: the snowy pane filled it
	_mirror_cam.far = 120.0
	_mirror_vp.positional_shadow_atlas_size = 0   # every lamp's shadow map was drawn over again for it: 3 ms on each frame it took a picture
	_mirror_vp.mesh_lod_threshold = 4.0   # 80 pixels tall: nobody can tell a far pine from a near one
	_mirror_cam.cull_mask = 0xFFFFF & ~MIRROR_LAYER & ~SUN_LAYER | TWIN_LAYER
	_mirror_vp.add_child(_mirror_cam)
	var q := QuadMesh.new()
	q.size = MIRROR_SIZE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _mirror_vp.get_texture()
	m.albedo_color = Color(0.86, 0.88, 0.9)   # a silvered glass, a touch darker than the world
	m.uv1_scale = Vector3(-1, 1, 1)           # a mirror shows the world flipped left to right
	m.uv1_offset = Vector3(1, 0, 0)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.layers = MIRROR_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, 0.0004)
	mi.visible = false
	_mirror_view.add_child(mi)
	_mirror_glass = mi


## The world's sky and tone without its costly effects: bounce light, haze and reflections were worked out a second time for a strip of glass.
static func mirror_env(world: Environment) -> Environment:
	var e := Environment.new()
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR   # raw light: the main view tonemaps the glass with the rest (twice made the trees black)
	e.glow_enabled = false
	e.background_mode = Environment.BG_SKY
	e.sky = world.sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	return e


## The mirror camera sits on the glass and looks where the driver's eye line bounces off it.
func _aim_mirror(dt: float) -> void:
	if not cam.current:
		_mirror_t = 0.0
		_mirror_glass.visible = false
		return
	_mirror_t -= dt
	if _mirror_t > 0.0 or not Paced.spare:   # a second look at the world: on a frame with time for it
		return
	_mirror_t = maxf(_mirror_t + 1.0 / MIRROR_HZ, 0.0)
	if _mirror_cam.environment == null:
		var world := cam.get_world_3d().environment
		if world == null or world.sky == null:
			return
		_mirror_cam.environment = mirror_env(world)
		_sun = get_tree().get_first_node_in_group("quality_sun")
		_mirror_sun = DirectionalLight3D.new()
		_mirror_sun.layers = TWIN_LAYER
		_mirror_sun.top_level = true
		_mirror_sun.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_mirror_sun)
		_sun.layers = SUN_LAYER
	_mirror_sun.global_basis = _sun.global_basis
	_mirror_sun.light_color = _sun.light_color
	_mirror_sun.light_energy = _sun.light_energy
	_mirror_sun.light_specular = _sun.light_specular
	_mirror_sun.light_cull_mask = _sun.light_cull_mask
	_mirror_sun.visible = _sun.visible
	_mirror_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_mirror_glass.visible = true
	# from the car's interpolated transform, like the driver's head: the raw physics one put the mirror camera a tick
	# off from the drawn car every frame, so the picture flickered
	var xf := car.get_global_transform_interpolated()
	var loc := car.global_transform.affine_inverse() * _mirror_view.global_transform
	var at := xf * loc.origin
	var n := (xf.basis * loc.basis.z).normalized()
	var d := (at - cam.global_position).normalized()
	var r := xf.basis.inverse() * (d - 2.0 * d.dot(n) * n)
	r.x *= 0.35    # and the glass is turned too far toward the driver: look mostly straight back
	r.y = -0.015   # the model's glass tilts up into the roof lining: aim it level, out of the rear window, as a driver would
	r = xf.basis * r.normalized()
	_mirror_cam.global_transform = Transform3D(Basis.looking_at(r, xf.basis.y), at)


## The keeper's mittens, the same arms as on foot, made once the keeper first gets in (they need the player's Hands).
func build_arms(p: Node3D) -> void:
	if not arms.is_empty() or wheel == null or not ("hands" in p) or p.hands == null:
		return
	_hands = p.hands
	for i in 2:
		var a: Node3D = p.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": ARM_K, "r": RIM_T}, i == 0)
		if a == null:
			return
		for mi in a.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		wheel.add_child(a)
		_in_cabin(a)
		arms.append(a)
	_seat_driver(p)
	_grip()


## The keeper's body in the seat: hips in the cushion, the torso leaning back and drawn smaller (TORSO_K), the legs bent
## down to the pedals (two-bone IK onto HEEL). In first person the mittens stand in for its forearms; from anywhere else its
## own two arms hold the wheel (`_own_arm`).
func _seat_driver(p: Node3D) -> void:
	driver = KeeperBody.new(p)
	add_child(driver)
	driver.remove_from_group("keeper_wear")   # seated by hand: `redress` seats a new one
	add_to_group("keeper_wear")
	_in_cabin(driver)
	for m in driver.person.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	driver.person.skin.posed = true   # `_grip` places the arms: nothing else may move them
	driver.person.skin.drawn = false   # and it does on drawn frames
	driver.position = HIP - Vector3(0, 0.64, 0)
	_sit(false)
	for i in 2:
		if driver.person.skin.fingers[i]:   # a fist round the rim (TripoSkin._curl)
			driver.person.skin.fingers[i].rotation.z = -1.25 if i == 0 else 1.25
		_shoulders.append(driver.arms[i].position)   # torso-local rest, the upper arms swing about it
	for i in 2:   # person-local: +Z forward (the person is turned PI), so car-local z flips
		var h: Vector3 = HIP + Vector3(KeeperBody.HIP_X * (1 if i == 0 else -1) * -1.0, 0, 0)
		var t: Vector3 = HEEL[i] - h
		var fwd := -t.z
		var d := clampf(Vector2(fwd, t.y).length(), 0.05, THIGH + SHIN - 0.001)
		var phi := atan2(fwd, -t.y)   # from straight down, forward positive
		var al := acos(clampf((THIGH * THIGH + d * d - SHIN * SHIN) / (2.0 * THIGH * d), -1, 1))
		var be := acos(clampf((THIGH * THIGH + SHIN * SHIN - d * d) / (2.0 * THIGH * SHIN), -1, 1))
		driver.legs[i].rotation = Vector3(-(phi + al), 0, 0)
		driver.knees[i].rotation = Vector3(PI - be, 0, 0)
		driver.legs[i].rotation.z = 0.06 * (1 if i == 0 else -1)   # knees a touch apart


## The torso in the seat for the driver's own eyes, or for anyone else's: then `reach` m further forward too.
func _sit(own: bool, reach := 0.0) -> void:
	var hip := Vector3(0, 0.64, 0)
	driver.torso.transform = Transform3D(Basis(Vector3.RIGHT, RECLINE if own else UPRIGHT).scaled(Vector3.ONE * TORSO_K),
		hip + Vector3(0, 0, reach if own else FORWARD + reach)) * Transform3D(Basis(), -hip)


## The keeper changed clothes (Wardrobe.put_on).
func redress() -> void:
	var p := driver.player
	driver.free()
	_shoulders.clear()
	_seat_driver(p)


## Car-local shoulder `i` (0 left).
func _shoulder(i: int) -> Vector3:
	return car.global_transform.affine_inverse() * (driver.torso.global_transform * _shoulders[i])


## Where elbow `i` goes for a mitten at `hand` (car-local): where the sleeve ends on the way to the shoulder.
func _elbow(i: int, hand: Vector3) -> Vector3:
	var s := _shoulder(i)
	return hand + (s - hand).normalized() * minf(FORE * ARM_K, s.distance_to(hand) * 0.8)   # on the straight line to it: no arm bends


## The coat's upper arm from the shoulder to where the mitten's sleeve really ends (the wrist bends the forearm off the IK line).
## Drawn longer or shorter evenly: a skinned arm can't be stretched along itself only.
func _upper_arm(i: int, end: Vector3) -> void:
	var s := _shoulder(i)
	var rest: Vector3 = driver.elbows[i].position   # the elbow from the shoulder, before the arm turns
	var dv := end - s
	var k := dv.length() / rest.length()
	var x := Vector3(-1, 0, 0)  # the person is turned PI: its +X is the car's -X
	var b := _arm_frame(dv, x) * _arm_frame(rest, Vector3.RIGHT).inverse()
	driver.arms[i].global_transform = car.global_transform * Transform3D(b.scaled(Vector3.ONE * k), s)


## Seen from outside, the keeper's own two arms, shoulder to mitten, on what the first-person mittens hold: those sleeves are
## longer than the body's arms and never matched them. At full lock the far hand is a little out of reach: they lean in to it.
func _own_arms() -> void:
	var short := 0.0
	for i in 2:
		var arm: float = (driver.elbows[i].position.length() + driver.person.hand_offs[i].length()) * TORSO_K
		short = maxf(short, _shoulder(i).distance_to(car.to_local(arms[i].to_global(FIST))) - arm)
	_sit(false, clampf((short + 0.015) * 1.3, 0.0, 0.16))
	for i in 2:
		driver.arms[i].transform = Transform3D(Basis(), _shoulders[i])
		driver.elbows[i].rotation = Vector3.ZERO
		driver.person.reach_arm(i, arms[i].to_global(FIST))


## Whether it is the driver's own eyes looking (all the way in and out too): not the chase view or the photo camera.
func _own() -> bool:
	return cam.current and (car._blend or car.window.lean > 0.0) or cam.current and cam.global_position.distance_to(car.get_global_transform_interpolated() * eye) < 0.35


## Down an arm (-Y along `d`), its X as near `x` as it goes.
static func _arm_frame(d: Vector3, x: Vector3) -> Basis:
	var y := -d.normalized()
	var ax := (x - y * x.dot(y)).normalized()
	return Basis(ax, y, ax.cross(y))


func set_shown(on: bool) -> void:
	for a in arms:
		a.visible = on
	if driver:
		driver.visible = on


## As far as the neck turns: leaning out of the window you can look right back along the car.
func turn(yaw: float) -> float:
	return clampf(yaw, -1.9, 1.9 + 0.9 * car.window.lean)


## Where the head is this frame, from the car's interpolated transform and the mouse look (yaw, pitch as drive_car keeps it).
func head(xf: Transform3D, look: Vector2) -> Transform3D:
	var fwd := -xf.basis.z
	var level := Basis(Vector3.UP, atan2(-fwd.x, -fwd.z))
	var b := level.slerp(xf.basis.orthonormalized(), STABLE)
	var nod := clampf(-_acc.z * 0.004, -0.035, 0.035)      # a little forward under the brakes, back as she pulls away
	var lean := clampf(_acc.x * 0.004, -0.03, 0.03)        # out of the turn
	var out: float = car.window.lean
	var yaw := turn(look.x) + _steer() * 0.25   # a glance into the bend
	var pitch := clampf(-look.y, -0.85, 0.35 + 0.4 * out) + nod
	return Transform3D(b * Basis.from_euler(Vector3(pitch, yaw, lean)), xf * (eye + _head + car.window.shift() + car.climb.thud(get_process_delta_time())))


const HEAT_UP := 70.0             ## s of running from cold to warm
const BREATH := 3.8               ## s between breaths
const WIPE_R := 0.075             ## m, the mitten's rub

## You get in warm: your breath settles on the cold glass, as thick as it will stay.
func fog_up() -> void:
	var chill := (1.0 - heat) * (1.0 if CarParts.want_lights() else 0.35)
	create_tween().tween_property(self, "mist", maxf(mist, minf(0.8, 0.85 * chill)), 0.9)


## Cold out (after dusk) and the heater not warm yet: each breath mists the glass a little more.
func _breathe(dt: float, running: bool) -> void:
	heat = move_toward(heat, 1.0 if running else 0.0, dt / (HEAT_UP if running else 300.0))
	if running and car.driving and heat > 0.05:
		Sfx.hold("heater", heat * (0.5 if car.view_fp else 0.15))
	var cold: bool = CarParts.want_lights()
	_breath_t -= dt
	if _breath_t > 0.0 or not car.driving:
		return
	_breath_t = BREATH * randf_range(0.85, 1.15)
	var chill := (1.0 - heat) * (1.0 if cold else 0.35)
	mist = minf(mist + 0.05 * chill, 0.85 * chill + 0.05)


## Where the middle of the view meets the windscreen (car-local), on the plane through its bottom and top edges.
func _wipe_spot() -> Vector3:
	var inv := car.global_transform.affine_inverse()
	var o: Vector3 = inv * cam.global_position
	var d: Vector3 = (inv.basis * -cam.global_basis.z).normalized()
	var a := Vector3(0, _ws.position.y, _ws.position.z)   # bottom edge, forward (-Z)
	var b := Vector3(0, _ws.end.y, _ws.end.z)             # top edge, toward the driver
	var n := Vector3.RIGHT.cross(b - a).normalized()
	if n.dot(o - a) < 0.0:
		n = -n
	var den := d.dot(n)
	var t := (a - o).dot(n) / den if absf(den) > 0.001 else 1.0
	var p := o + d * maxf(t, 0.1)
	var k := clampf((p.y - a.y) / (b.y - a.y), 0.1, 0.9)
	p = a.lerp(b, k)
	p.x = clampf(o.x + d.x * maxf(t, 0.1), _ws.position.x + 0.12, minf(_ws.end.x - 0.12, 0.2))   # the left mitten reaches the driver's half and a bit past the middle
	return p + n * 0.035   # the mitten's back against the inside of the glass


## The left mitten rubbing the glass in small circles at the view's middle, clearing the mist where it goes.
func _wipe_pose(dt: float) -> Transform3D:
	_wipe_t += dt
	var spot := _wipe_spot()
	var along := Vector3(0, _ws.end.y - _ws.position.y, _ws.end.z - _ws.position.z).normalized()
	var rub := Vector3(cos(_wipe_t * 9.0) * 0.045, 0, 0) + along * sin(_wipe_t * 9.0) * 0.03
	var hand := spot + rub
	if _wipe_k > 0.8 and car.parts:
		var u := (hand.x - _ws.position.x) / _ws.size.x
		var v := clampf((hand.y - _ws.position.y) / _ws.size.y, 0.0, 1.0)
		car.parts.rub_inside(Vector2(u, v), WIPE_R, dt * 6.0)
	var el := _elbow(0, hand)
	var to_wheel := (car.global_transform.affine_inverse() * wheel.global_transform).affine_inverse()
	var q := Quaternion(Hands._grip_frame(-along, to_wheel.basis * (el - hand), 1.0))
	var b := Basis(q) * Basis.from_scale(Vector3(-ARM_K, ARM_K, ARM_K))
	var gw: Vector3 = to_wheel * hand
	return Transform3D(b, gw - b * FIST)


## Mitten `i` closed round what is at `at`, the thumb toward `thumb` (both car-local).
func _fist(i: int, at: Vector3, thumb: Vector3, to_wheel: Transform3D) -> Transform3D:
	var side := -1.0 if i == 0 else 1.0
	var q := Quaternion(Hands._grip_frame(to_wheel.basis * thumb * side, to_wheel.basis * (_elbow(i, at) - at), 1.0))
	var b := Basis(q) * Basis.from_scale(Vector3(side * ARM_K, ARM_K, ARM_K))
	return Transform3D(b, to_wheel * at - b * FIST)


## A knock through the wheel into the mittens (wheel-local metres): they jerk with it and spring back to the grip.
func jolt(k: Vector3) -> void:
	_jolt_v += k * 40.0


func _physics_process(dt: float) -> void:
	_jolt_v += (-_jolt * 260.0 - _jolt_v * 18.0) * dt
	_jolt += _jolt_v * dt
	var v := car.linear_velocity
	var a := car.global_basis.inverse() * ((v - _last_v) / dt)
	_last_v = v
	_acc = _acc.lerp(a, 1.0 - exp(-8.0 * dt))
	_head_v += (-_head * HEAD_K - _head_v * HEAD_C - _acc * HEAD_G) * dt
	_head += _head_v * dt
	if _head.length() > HEAD_MAX:
		_head = _head.normalized() * HEAD_MAX


func _process(dt: float) -> void:
	_t += dt
	if wheel:
		wheel.basis = _wheel_rest * Basis(Vector3.UP, _steer() / car.STEER_MAX * WHEEL_TURN)   # +: left, anticlockwise as the driver sees it
	_grip()
	if driver:
		var own := _own()
		driver.head.scale = GONE if own else Vector3.ONE   # your own head stays out of your eyes; the chase view sees it
		driver.person.skin.eyes.visible = not own
	_swing_freshener(dt)
	if _mirror_vp:
		_aim_mirror(dt)
	var running: bool = car._engine_on > 0.0
	var mph := absf(car.forward_speed()) * 2.23694
	_speed_k = lerpf(_speed_k, clampf(mph / DIAL_MPH, 0.0, 1.0), 1.0 - exp(-6.0 * dt))
	var flutter := sin(_t * 37.0) * 0.004 * clampf(_speed_k * 4.0, 0.0, 1.0)   # a cable-driven needle never sits quite still
	var slosh := clampf(-_acc.x * 0.01, -0.05, 0.05)
	_fuel_k = move_toward(_fuel_k, (car.fuel() + slosh) if running else 0.0, dt * 0.5)   # rises with the ignition, drops at off
	_needle("NeedleSpeed", SPEED_SWEEP * (_speed_k + flutter))
	_needle("NeedleFuel", FUEL_SWEEP * _fuel_k)
	_glow = move_toward(_glow, 1.0 if car.lights_on and running else 0.0, dt * 2.0)
	for m in _mats.get("GaugeFace", []):
		m.emission = Color(0.95, 0.9, 0.78).lerp(AMBER, _glow)   # by day a touch of light through the cream dial, so it reads in the cabin's shade
		m.emission_energy_multiplier = 0.12 + 0.4 * _glow
	var radio: bool = car.trip != null and car.trip.radio_i > 0
	for m in _mats.get("RadioDial", []):
		m.emission_energy_multiplier = (1.2 if radio else 0.0) * maxf(_glow, 0.35)
	for m in _mats.get("CarGlass", []):   # smoky from outside; from the seat that much made the side windows an hour later than the windscreen
		m.albedo_color.a = GLASS_IN if cam.current else GLASS_OUT
	_lamp.light_energy = 0.15 * _glow
	_lamp.visible = _glow > 0.001
	for m in _mats.get("DomeLens", []):
		m.emission_energy_multiplier = 2.0 * dome
	_dome_lamp.light_energy = 0.5 * dome
	_dome_lamp.visible = dome > 0.001
	var day := smoothstep(-0.12, 0.3, NightSky.sun_direction(NightClock.sky_hour()).y)
	_day.light_color = NightSky.snow_light.lerp(Color(1, 0.86, 0.68), 0.55 * day)   # warmed by the leather and the wood it bounces off
	_day.light_energy = lerpf(DAY_FILL.x, DAY_FILL.y, day)
	# the heater clears the frost and the mist; parked, the frost creeps back over a few minutes
	frost = move_toward(frost, FROST_RUN if running else 1.0, dt / (40.0 if running else 300.0))
	mist = move_toward(mist, 0.0, dt * (heat * heat / 14.0 + car.window.down / 5.0))   # the heater clears it only once it has warmed up
	_breathe(dt, running)
	if car.parts:
		for m in car.parts._mats:
			m.set_shader_parameter("frost", frost)
			m.set_shader_parameter("mist", mist)
			m.set_shader_parameter("sky", lerpf(0.14, 1.0, day))   # the same glow at midnight as at noon made the snowy glass a lamp


static func _smooth(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


## The steering between the last two physics ticks: drawn from it every frame, the wheel and mittens no longer step.
func _steer() -> float:
	return lerpf(car.wheel_prev, car.wheel, Engine.get_physics_interpolation_fraction()) * car.STEER_MAX + car.tug   # the driver's turn of the wheel, not the speed-trimmed lock


## The air freshener swings on its string: a pendulum that leans away from the car's acceleration (out of a bend, back as
## she pulls away) and settles slowly.
func _swing_freshener(dt: float) -> void:
	if _fresh == null:
		return
	var rest := Vector2(-_acc.x, _acc.z) / 9.8   # roll (about Z) and pitch (about X) that hang it straight in the car's pull
	_fresh_a += (-(_fresh_v - rest) * 40.0 - _fresh_a * 1.5) * dt
	_fresh_v = (_fresh_v + _fresh_a * dt).limit_length(0.7)
	_fresh.rotation = Vector3(_fresh_v.y, 0, _fresh_v.x)


func _needle(n: String, a: float) -> void:
	if _needles.has(n):
		_needles[n][0].basis = _needles[n][1] * Basis(Vector3.UP, a)


## Each mitten balled round the rim (the rim runs along the fist's handle axis, FIST), thumb along the rim toward twelve,
## the forearm re-aimed at an IK elbow (`_elbow`) and the parka's upper arm bridging to the shoulder (Hands._grip_frame, as the axe's arm does). The mittens go round with part of the
## wheel's turn and the rim slides through them for the rest, so an arm never hangs across the dials.
## P: the right hand lets go of the wheel and pats Biscuit beside you, open instead of closed while it is over there (pat_hand.gd's beat).
func _pat(to_wheel: Transform3D) -> void:
	var cat: CarCat = car.cat
	var on := cat != null and cat.visible and cat.pet_t > 0.0
	_pat_t = _pat_t + get_process_delta_time() if on else 0.0
	_pat_k = move_toward(_pat_k, 1.0 if on and cat.pet_t > 0.4 else 0.0, get_process_delta_time() * 3.0)
	if _palm:
		_palm.visible = _pat_k > 0.35 and _own() and driver.visible
	if _pat_k <= 0.0:
		return
	if _palm == null:
		_palm = _hands._make_arm({"pose": "flat", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": ARM_K}, false)
		wheel.add_child(_palm)
		_in_cabin(_palm)
	var h := PatHand.up(_pat_t)
	var hand := cat.position + PAT_AT + Vector3.UP * h * 0.06
	var z := (_elbow(1, hand) - hand + Vector3.DOWN * h * 0.08).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var b := to_wheel.basis.orthonormalized() * Basis(x, z.cross(x), z)
	var over := Transform3D(b * Basis.from_scale(Vector3.ONE * ARM_K), to_wheel * hand)
	arms[1].transform = arms[1].transform.interpolate_with(over, _smooth(_pat_k))
	_palm.transform = arms[1].transform


func _grip() -> void:
	if arms.is_empty():
		return
	var climb: CarClimb = car.climb if car._blend else null
	if climb:   # the body comes in and goes out under your eyes
		driver.position = HIP - Vector3(0, 0.64, 0) + climb.slide()
		driver.visible = climb.body_in()
	else:
		driver.position = HIP - Vector3(0, 0.64, 0)
	_wipe_k = move_toward(_wipe_k, 1.0 if wiping and car.driving and cam.current and _ws.size != Vector3.ZERO else 0.0, get_process_delta_time() * 3.0)
	var to_wheel := (car.global_transform.affine_inverse() * wheel.global_transform).affine_inverse()
	var turn: float = _steer() / car.STEER_MAX * WHEEL_TURN
	var own := _own()
	_sit(own, -climb.lean_away() if climb else 0.0)
	for i in arms.size():
		var a := deg_to_rad(clampf(GRIPS[i] - rad_to_deg(turn) * (1.0 - FOLLOW), GRIP_ARC.x, GRIP_ARC.y))
		var g := Vector3(cos(a), 0, -sin(a)) * RIM_R   # the pivot's local axes: Blender's (x, y, z) are Godot's (x, -z, y)
		var up := Vector3(sin(a), 0, cos(a)) if i == 0 else Vector3(-sin(a), 0, -cos(a))   # along the rim toward twelve
		var hand: Vector3 = car.global_transform.affine_inverse() * (wheel.global_transform * g)
		var el: Vector3 = to_wheel * _elbow(i, hand)
		var left := i == 0
		var q := Quaternion(Hands._grip_frame(-up if left else up, el - g, 1.0))   # thumbs toward twelve (the left arm is a mirror)
		var b := Basis(q) * Basis.from_scale(Vector3(-ARM_K if left else ARM_K, ARM_K, ARM_K))
		arms[i].basis = b
		arms[i].position = g - b * FIST + _jolt * (1.0 if i == 0 else 0.8)
		if i == 0 and _wipe_k > 0.001:
			var w := _wipe_pose(get_process_delta_time())
			arms[0].transform = arms[0].transform.interpolate_with(w, _smooth(_wipe_k))
		if i == 1 and car.thermos and car.thermos.k > 0.001:   # the right mitten off to the cocoa (car_thermos.gd)
			arms[1].transform = arms[1].transform.interpolate_with(car.thermos.arm_pose(self, to_wheel), car.thermos.k)
		if i == 1:
			_pat(to_wheel)
		if climb:   # at the door or the key
			var h: Dictionary = climb.hold(i)
			arms[i].transform = arms[i].transform.interpolate_with(_fist(i, h.at, h.thumb, to_wheel), h.k)
		var far := climb != null and i == 0 and climb.far_left()
		if i == 0 and not climb:   # at the window's crank, or on its sill
			var w: Dictionary = car.window.hold()
			if w:
				arms[0].transform = arms[0].transform.interpolate_with(_fist(0, w.at, w.thumb, to_wheel), w.k)
				far = own and car.climb.ready_left()
		arms[i].visible = own and (climb.seen(i) if climb else driver.visible) and not far and not (i == 1 and _palm and _palm.visible)
		driver.elbows[i].scale = GONE if own else Vector3.ONE
		if own:
			_upper_arm(i, car.global_transform.affine_inverse() * (wheel.global_transform * (arms[i].position + arms[i].basis * Vector3(0, 0, FORE))))
		if i == 0 and not climb and not far and car.climb.ready_left():
			car.climb._outer[0].visible = false
		if far:
			driver.arms[i].scale = GONE
			car.climb.left_arm(arms[i].global_transform)
	if not own:
		_own_arms()
