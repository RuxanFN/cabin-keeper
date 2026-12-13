class_name Fire
extends Node3D
## The hearth, the heat and the door (port PR 5; 1.0 `simulate()` fire / cabin warmth / body warmth, `case 'fire'`,
## `case 'door'`, `toggleDoor`, `smallHoursCold`). A child of the inn, so every position is in the 1.0 cabin coordinates.
## `GameState.n.fire` (0-100) burns down, `n.cabin` follows a target set by the fire, drafts, the door, the storm and the
## small hours, and `n.body` is the keeper's own warmth (falls outside, rises inside). Feeding the fire takes `n.wood`
## (made by splitting logs: chopping.gd). The flames and the hearth light follow `n.fire`.
## Not here yet: drafts (1.0 switched them off), the fire pit and brazier (outside PR), the cat's fire warning, events.

const FIRE_AT := Vector3(0.38, 0.12, -2.5)     ## under the cauldron
const HEARTH_USE := Vector3(0.2, 0, -2.45)   ## in the firebox: aim at the fire, not the floor by the rug
const DOOR_AT := Vector3(2.0, 0, 3.08)         ## centre of the front door (cabin.gltf DOOR)
const OUT_MAX := 2.2 * 1.01 / PI              ## the most the hearth light gives with the fire out (1.0 fireLight, flicker <= 1.01)
const DOOR_BLOCK := 32                         ## physics layer only the keeper collides with: a shut door stops them, not guests

var _light: OmniLight3D
var _flames: Node3D
var _flame_mats: Array[ShaderMaterial] = []
var _char: StandardMaterial3D
var _bark: StandardMaterial3D   ## the fire logs' own bark, darkened by the fire, with a faint ember glow
var _embers: GPUParticles3D
var _sparks: GPUParticles3D   ## 2.0: a steady trickle of glowing sparks while it burns
var _door_block: StaticBody3D
var _door_swing: DoorSwing
var _t := 0.0
var _last_hour := -1
var _light_home := Vector3.ZERO   ## the hearth light's rest spot; it sways round it so the room's shadows dance


## The fire's light stops at the cabin walls. Unshadowed (as in 1.0) it shone through them and lit the sauna, snow and pines
## out back orange. The walls, mantel and chimney are one mesh, so instead of letting it all cast (the mantel then hid the
## chimney stones) the light's only shadow caster is an invisible box just outside the log walls: the room looks the same.
const WALL_LAYER := 1 << 19
const SNOW_LAYER := 1 << 18   ## the yard snow renders only on this layer, which the hearth light skips

func _keep_light_in() -> void:
	var box := MeshInstance3D.new()
	box.name = "HearthWalls"
	var bm := BoxMesh.new()
	bm.size = Vector3(8.6, 4.8, 6.6)   # log walls' outer faces at x +-4.25, z +-3.25; the ridge snow tops out near 4.45
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # the light is inside: the box's faces cast from their back sides
	bm.material = m
	box.mesh = bm
	box.position = Vector3(0, 2.1, 0)
	box.layers = WALL_LAYER
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	get_parent().add_child.call_deferred(box)
	_light.shadow_enabled = true
	_light.shadow_caster_mask = WALL_LAYER
	_light.light_cull_mask &= ~SNOW_LAYER   # the hearth hugs the back wall, so its light slipped past the box onto the yard snow
	_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID   # two passes, not six: a box needs no precision
	_light.omni_range = 12.0   # was 100: the shadow map needs a finite range; the room's far corners are about 6.5 m away
	_box_unseen.call_deferred()


## Only the hearth sees the box: the moon, the porch light and the rest don't (it stands 20 cm proud of the front wall, so the
## porch light threw its shadow over the whole door and the wreath glowed against it).
func _box_unseen() -> void:
	for d in get_tree().root.find_children("*", "Light3D", true, false):
		if d != _light:
			(d as Light3D).shadow_caster_mask &= ~WALL_LAYER


func _ready() -> void:
	add_to_group("fire")
	_light = get_parent().get_node("Hearth")
	_keep_light_in()
	_light_home = _light.position
	_build_flames()
	_build_embers()
	_build_sparks()
	var h := Usable.new()
	h.position = HEARTH_USE
	h.radius = 2.4
	h.pick_height = 0.4
	h.pick_radius = 0.75
	h.label = _fire_label
	h.used.connect(func(_p): if _holding_wood(): feed())
	add_child(h)
	var d := Usable.new()
	d.position = DOOR_AT + Vector3(0, 0, -0.35)
	d.radius = 1.6
	d.pick_height = 1.0
	d.pick_radius = 0.8
	d.label = func(): return "E: close the door" if GameState.n.get("doorOpen", false) else "E: open the door"
	d.used.connect(func(_p): toggle_door())
	add_child(d)
	_door_block = StaticBody3D.new()
	_door_block.collision_layer = DOOR_BLOCK
	_door_block.collision_mask = 0
	var sh := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 2.1, 0.14)
	sh.shape = box
	_door_block.add_child(sh)
	_door_block.position = DOOR_AT + Vector3(0, 1.05, 0)
	add_child(_door_block)
	for c in get_parent().get_children():
		if c is DoorSwing:
			_door_swing = c
			c.manual = true
	set_door(GameState.n.get("doorOpen", false))


# ---------------------------------------------------------------- 1.0 helpers others read

## 1.0 baseStorm() / storm(): how hard it blows tonight (0-1).
static func storm() -> float:
	var night: int = GameState.g.night
	var b := 0.25 if night == 1 else clampf(0.3 + minf(night, GameState.FINAL_NIGHT) * 0.025 + sin(night * 1.7) * 0.14, 0.25, 0.95)
	match GameState.n.get("event", ""):
		"blizzard": return maxf(0.9, b)
		"calm": return minf(0.3, b)
		"clear": return minf(0.2, b)
		"fog": return minf(0.45, b)
		"wind": return maxf(0.65, b)
	return b


## 1.0 skyHour(): 20 (8 PM) to 30 (6 AM). The night clock port (PR 4) may define `GameState.sky_hour()`; it wins when there.
static func sky_hour() -> float:
	if GameState.has_method("sky_hour"):
		return GameState.call("sky_hour")
	var n: Dictionary = GameState.n
	return n.day if n.day < 20.0 else 20.0 + n.time / GameState.NIGHT_LEN * NightClock.NIGHT_HOURS


## 1.0 smallHoursCold(): the cabin target drops up to 5 points from 11 PM, most at 4 AM, easing off by 6.
static func small_hours_cold() -> float:
	var h := sky_hour()
	return 0.0 if h < 23.0 else ((h - 23.0) / 5.0 * 5.0 if h < 28.0 else maxf(0.0, 5.0 - (h - 28.0) * 2.5))


## 1.0 outsideAt(): in the inn's own coordinates, off the cabin's floor.
static func outside_at(x: float, z: float) -> bool:
	return not (x > -4.15 and x < 4.15 and z > -3.3 and z < 3.15)


func keeper_outside() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	var q := to_local(p.global_position)
	return outside_at(q.x, q.z)


# ---------------------------------------------------------------- the hearth

func _fire_label() -> String:
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.seated:
		return ""
	var w: int = int(GameState.n.get("wood", 0))
	if w > 0 and not _holding_wood():
		return "Hold firewood to feed the fire"
	return "E: add firewood" if w > 0 else "The fire needs firewood"


## The firewood has to be in your mittens, not just in the stack (hotbar: number keys or Q).
func _holding_wood() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	return p != null and "hands" in p and p.hands.held_key_now() == "wood"


## E at the hearth (1.0 `case 'fire'`): one piece of firewood, +22 (a birch piece +34).
func feed() -> bool:
	var n: Dictionary = GameState.n
	if int(n.wood) <= 0:
		return false
	n["fedFire"] = true
	n["wood"] = int(n.wood) - 1
	var birch: bool = int(n.get("birchWood", 0)) > 0
	if birch:
		n["birchWood"] = int(n.birchWood) - 1
		_note("The birch catches with a bright, clean flame.")
	n["fire"] = minf(100.0, float(n.fire) + (34.0 if birch else 22.0))
	_embers.restart()
	_embers.emitting = true
	_note("The fire roars up.")
	return true


## Set the fire directly (cheats, `--shots`, the checks).
func set_fire(v: float) -> void:
	GameState.n["fire"] = clampf(v, 0.0, 100.0)
	_show()


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


# ---------------------------------------------------------------- the door (1.0 toggleDoor)

func toggle_door() -> void:
	set_door(not GameState.n.get("doorOpen", false))


func set_door(open: bool) -> void:
	if GameState.n.get("live", false) and bool(GameState.n.get("doorOpen", false)) != open:   # 1.0: a creak, and a thud as it shuts
		Sfx.play("creak")
		if not open:
			get_tree().create_timer(0.25).timeout.connect(func(): Sfx.play("thud"))
	GameState.n["doorOpen"] = open
	_door_block.collision_layer = 0 if open else DOOR_BLOCK
	if _door_swing:
		_door_swing.keeper_open = open
	if open:   # 1.0 toggleDoor: whoever is knocking walks in through the open door
		get_tree().call_group("guests_mgr", "let_in")


# ---------------------------------------------------------------- the sim (1.0 simulate)

func _physics_process(dt: float) -> void:
	for p in get_tree().get_nodes_in_group("player"):
		(p as CharacterBody3D).collision_mask |= DOOR_BLOCK   # the keeper, and only the keeper, is stopped by a shut door
	simulate(dt)
	_show(dt)


## One step of the heat: the fire burns, the cabin follows the fire, the keeper follows the cabin (or the cold outside).
## `n.time` is the night clock's (PR 4); until then the fire and the warmth run on real seconds all the same.
func simulate(dt: float) -> void:
	var n: Dictionary = GameState.n
	var g: Dictionary = GameState.g
	var s := storm()
	var easy := GameState.tut_active()   # the tutorial night: a fire that never quite dies
	var ev: String = n.get("event", "")
	var burn := (0.5 + s * 0.35) * 0.85 * (0.5 if n.get("fireMagic", false) else 1.0) * (0.75 if GameState.has_up("hearth") else 1.0)
	burn *= 1.45 if ev == "blizzard" else (1.2 if ev == "wind" else (0.8 if ev == "calm" else 1.0))
	n["fire"] = maxf(0.0, float(n.fire) - burn * dt)
	if easy:
		n["fire"] = maxf(n.fire, minf(40.0, float(n.fire) + dt * 1.1))   # creeps back up slowly, so a low fire still looks low for a while
	if float(n.time) > 20.0:
		n["minFire"] = minf(n.minFire, n.fire)
	if float(n.cabin) >= 55.0:
		n["cozyT"] = float(n.cozyT) + dt
	if float(n.fire) > 0.0:
		n.chores["fire"] = n.chores.fire or float(n.time) > 60.0
	# cabin warmth
	var gifts: Dictionary = g.get("gifts", {})
	var target: float = 12.0 + n.fire * 0.8 - small_hours_cold() + (6.0 if gifts.get("lantern") else 0.0) + (10.0 if GameState.has_up("stove") else 0.0)
	target -= (n.drafts as Array).size() * 7.0 + (28.0 if n.doorOpen else 0.0) + s * 10.0
	target -= 9.0 if ev == "coldsnap" else (5.0 if ev == "clear" else (3.0 if ev == "wind" else 0.0))
	target = clampf(target, 0.0, 100.0)
	var rate := 0.06
	if target < n.cabin:
		rate = (0.025 if gifts.get("rug") else 0.045) * (0.75 if GameState.has_up("windows") else 1.0) * (0.85 if GameState.has_up("insul") else 1.0)
	n["cabin"] = float(n.cabin) + (target - float(n.cabin)) * rate * dt * 2.0
	# the keeper's own warmth
	var outside := keeper_outside()
	if outside:
		var lantern_in_hand: bool = n.get("lantern") and n.get("sel") == "lantern"
		n["body"] = float(n.body) - (0.5 if easy else 1.0) * (0.55 + s * 0.9) * (0.85 if lantern_in_hand else 1.0) \
			* (0.6 if gifts.get("mittens") else 1.0) * (0.5 if float(n.cozy) > 0.0 else 1.0) * (0.8 if GameState.has_up("path") else 1.0) * dt
	if float(n.get("saunaHot", 0.0)) > 0.0:
		n["saunaHot"] = float(n.saunaHot) - dt
		if outside:
			n["body"] = maxf(n.body, 85.0)
	n["cozy"] = maxf(0.0, float(n.cozy) - dt)
	if not outside:
		n["body"] = float(n.body) + (float(n.cabin) - float(n.body)) * 0.09 * dt   # warm up indoors
	n["body"] = clampf(n.body, 0.0, 100.0)
	if outside:   # gentle reminders on the way down: the cold never slows you or makes you pass out
		if n.body < 30.0 and not n.get("warn30", false):
			n["warn30"] = true
			_note("Your hands are going numb. Time to head in by the fire.")
		if n.body < 15.0 and not n.get("warn15", false):
			n["warn15"] = true
			_note("Brr! The fire would feel lovely right now.")
	if n.body > 40.0:
		n["warn30"] = false
		n["warn15"] = false


# ---------------------------------------------------------------- what it looks like

func _show(dt := 0.0) -> void:
	_t += dt
	var f: float = clampf(float(GameState.n.fire) / 100.0, 0.0, 1.0)
	var on: bool = f > 0.04
	_flames.visible = on
	_char.emission_energy_multiplier = 0.04 + f * 0.22
	if _bark:
		_bark.emission_energy_multiplier = 0.01 + f * 0.05
	for m in _flame_mats:
		m.set_shader_parameter("uPower", 0.3 + f * 0.95)
	_sparks.emitting = on
	_sparks.amount_ratio = 0.2 + f * 0.8
	# 1.0 fireLight: intensity (2.2 + fire * 7.2) * flicker, colour HSL(.07 + fire * .02, 1, .55) in linear light
	_light.light_energy = (2.2 + f * 7.2) * NightSky.fire_flicker(_t) * NightSky.I2E
	_light.light_color = _hsl_full(0.07 + f * 0.02, 0.55).linear_to_srgb()
	# the flames lick sideways and up: move the shadow-casting light a few cm, more the bigger the fire (no extra cost)
	var k := 0
	for l in get_tree().get_nodes_in_group("flicker_light"):   # the stove and the sign lantern: each its own phase
		k += 1
		(l as Light3D).light_energy = float(l.get_meta("flicker")) * NightSky.fire_flicker(_t + k * 3.7) / 0.82
	var sway := 0.02 + f * 0.07
	_light.position = _light_home + Vector3(sin(_t * 5.3) * 0.6 + sin(_t * 13.1 + 2.0) * 0.4, (sin(_t * 9.7) * 0.5 + 0.5) * 0.8, sin(_t * 4.1 + 1.0) * 0.3) * sway


## three.js Color.setHSL(h, 1, l) (r152+: the result is linear).
static func _hsl_full(h: float, l: float) -> Color:
	var q := 1.0   # l >= .5 with s = 1
	var p := 2.0 * l - q
	var ch := func(t: float) -> float:
		t = fposmod(t, 1.0)
		if t < 1.0 / 6.0: return p + (q - p) * 6.0 * t
		if t < 0.5: return q
		if t < 2.0 / 3.0: return p + (q - p) * 6.0 * (2.0 / 3.0 - t)
		return p
	return Color(ch.call(h + 1.0 / 3.0), ch.call(h), ch.call(h - 1.0 / 3.0))


## 1.0's `embers` burst when the fire takes a piece: 25 sparks up from the logs.
func _build_embers() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.7, 0.25)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.025)
	quad.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.25, 0.02, 0.1)
	pm.direction = Vector3.UP
	pm.spread = 35.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0, -0.4, 0)
	_embers = GPUParticles3D.new()
	_embers.position = FIRE_AT + Vector3(0, 0.2, 0)
	_embers.amount = 25
	_embers.lifetime = 1.6
	_embers.one_shot = true
	_embers.explosiveness = 1.0
	_embers.process_material = pm
	_embers.draw_pass_1 = quad
	_embers.emitting = false
	add_child(_embers)


## 2.0: sparks drift up off the logs all the time, hot white-orange cooling to red, swirling in the draught. Colours
## above 1 so the glow pass blooms them; they die before the firebox's top so none float into the room.
func _build_sparks() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(4.0, 2.2, 0.7, 1.0))
	g.add_point(0.45, Color(2.4, 0.8, 0.15, 1.0))
	g.set_color(g.get_point_count() - 1, Color(0.6, 0.08, 0.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = g
	ramp.use_hdr = true
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.02)
	quad.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.22, 0.03, 0.08)
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3(0, 0.15, 0)   # the draught pulls them up
	pm.damping_min = 0.3
	pm.damping_max = 0.6
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.turbulence_noise_scale = 1.6
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.color_ramp = ramp
	_sparks = GPUParticles3D.new()
	_sparks.position = FIRE_AT + Vector3(-0.38, 0.15, -0.15)
	_sparks.amount = 18
	_sparks.lifetime = 1.3
	_sparks.randomness = 0.5
	_sparks.process_material = pm
	_sparks.draw_pass_1 = quad
	_sparks.visibility_aabb = AABB(Vector3(-0.6, -0.2, -0.4), Vector3(1.2, 1.4, 0.8))
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)


## 1.0's nine flame tongues (`tongues`, flameGeo): teardrop shells bent by flame.gdshader, parented at the fire logs (0, .2, -2.68).
func _build_flames() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 15
	var segs := 14
	var ring: Array = []
	for i in rows:
		var y := float(i) / (rows - 1)
		var r := 0.5 * pow(sin(minf(1.0, y * 1.7) * PI / 2.0), 0.8) * pow(1.0 - y, 0.85) + 0.001
		ring.append(Vector2(r, y))
	for i in rows - 1:
		for j in segs:
			var a0 := TAU * j / segs
			var a1 := TAU * (j + 1) / segs
			var p00 := Vector3(ring[i].x * cos(a0), ring[i].y, ring[i].x * sin(a0))
			var p01 := Vector3(ring[i].x * cos(a1), ring[i].y, ring[i].x * sin(a1))
			var p10 := Vector3(ring[i + 1].x * cos(a0), ring[i + 1].y, ring[i + 1].x * sin(a0))
			var p11 := Vector3(ring[i + 1].x * cos(a1), ring[i + 1].y, ring[i + 1].x * sin(a1))
			for p in [p00, p10, p01, p01, p10, p11]:
				st.add_vertex(p)
	st.generate_normals()
	var mesh := st.commit()
	_flames = Node3D.new()
	_flames.position = Vector3(0, 0.2, -2.68)
	_flames.visible = false
	add_child(_flames)
	var tongues := [
		[-0.25, 0.2, 0.42, 0.08, 0], [-0.12, 0.24, 0.58, 0, 0], [0.02, 0.27, 0.66, 0.04, 0], [0.16, 0.24, 0.55, -0.02, 0], [0.28, 0.19, 0.4, 0.07, 0],
		[-0.07, 0.14, 0.4, 0.07, 1], [0.09, 0.14, 0.44, 0.05, 1], [0.22, 0.1, 0.3, 0.1, 1], [-0.2, 0.1, 0.3, 0.12, 1]]
	_build_logs()
	var shader := load("res://shaders/flame.gdshader") as Shader
	for i in tongues.size():
		var t: Array = tongues[i]
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("uSeed", i * 1.37 + 0.3)
		mat.set_shader_parameter("uCore", float(t[4]))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(t[0] * 0.6, 0.02, t[3])
		mi.scale = Vector3(t[1] * 1.05, t[2], t[1] * 1.05)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flames.add_child(mi)
		_flame_mats.append(mat)


## 1.0's three charred logs and the coal bed under the flames (fireLogs).
func _build_logs() -> void:
	var root := Node3D.new()
	root.position = _flames.position
	add_child(root)
	_char = StandardMaterial3D.new()
	_char.albedo_color = Color8(0x2a, 0x1d, 0x16)
	_char.roughness = 1.0
	_char.emission_enabled = true
	_char.emission = Color8(0xff, 0x4a, 0x12)
	for l in [[-0.16, 0.35, 0.0], [0.16, -0.35, 0.0], [0.0, 0.05, 0.11]]:   # the woodpile's bark log (Item_log, 0.45 long, r .108), charred
		var lg := Hands.clone_item("Item_log")
		if lg == null:
			continue
		lg.position = Vector3(l[0] * 0.7, l[2], 0)
		lg.basis = Basis(Vector3.UP, l[1]) * Basis(Vector3.RIGHT, l[0] * 9.0) * Basis.from_scale(Vector3(1.07, 0.72, 0.72))   # turned a little each, so the bark ridges differ
		for mi in InnDress.meshes(lg):
			if String(mi.name).contains("Bark"):
				if _bark == null:   # the bark's own colours and texture, sooty, so its ridges still read in the firelight
					_bark = (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
					_bark.albedo_color = _bark.albedo_color * Color(0.42, 0.36, 0.32)
					_bark.emission_enabled = true
					_bark.emission = Color8(0xff, 0x4a, 0x12)
				mi.material_override = _bark   # the glow breathes with the fire (flicker below)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lg)
	var coal := StandardMaterial3D.new()
	coal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coal.albedo_color = Color8(0xff, 0x6a, 0x20)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color8(0x2a, 0x1a, 0x14)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 16:
		var r := 0.03 + rng.randf() * 0.025
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0 * 0.55
		sm.radial_segments = 5
		sm.rings = 3
		var c := MeshInstance3D.new()
		c.mesh = sm
		c.material_override = coal if i % 3 != 0 else dark
		c.position = Vector3((rng.randf() - 0.5) * 0.7, -0.02, (rng.randf() - 0.5) * 0.25)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(c)
