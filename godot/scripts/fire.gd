class_name Fire
extends Node3D
## The hearth, the heat and the door (port PR 5; 1.0 `simulate()` fire / cabin warmth / body warmth, `case 'fire'`,
## `case 'door'`, `toggleDoor`, `smallHoursCold`). A child of the inn, so every position is in the 1.0 cabin coordinates.
## `GameState.n.fire` (0-100) burns down, `n.cabin` follows a target set by the fire, drafts, the door, the storm and the
## small hours, and `n.body` is the keeper's own warmth (falls outside, rises inside). Feeding the fire takes `n.wood`
## (made by splitting logs: chopping.gd). The flames and the hearth light follow `n.fire`.
## Not here yet: drafts (1.0 switched them off), the fire pit and brazier (outside PR), the cat's fire warning, events.

const LOGS_X := -0.12      ## the logs lie this far left of the hearth's middle, clear of the pot's belly
const FIRE_AT := Vector3(0.38, 0.12, -2.5)     ## under the cauldron
const HEARTH_USE := Vector3(0.2, 0, -2.45)   ## in the firebox: aim at the fire, not the floor by the rug
const DOOR_AT := Vector3(2.0, 0, 3.08)         ## centre of the front door (clay_cabin.glb)
const OUT_MAX := 2.2 * 1.01 / PI              ## the most the hearth light gives with the fire out (1.0 fireLight, flicker <= 1.01)
const BED := 0.5                              ## the light in the flames, against the one out in the room
const DOOR_BLOCK := 32                         ## physics layer only the keeper collides with: a shut door stops them, not guests

var _light: OmniLight3D        ## what the fire throws into the room: it hangs out in front of the hearth
var _bed: OmniLight3D          ## and into its own firebox, from the middle of the flames
var _bounce: OmniLight3D
var _flames: GPUParticles3D
var _pop := 3.0   ## s to the next crackle
var _logs: ShaderMaterial       ## the logs and the coals, glowing in their cracks
var _embers: GPUParticles3D
var _hearth_wood: Array = []   ## the logs and the coals
var _sparks: GPUParticles3D   ## 2.0: a steady trickle of glowing sparks while it burns
var _door_block: StaticBody3D
var _door_swing: DoorSwing
var _t := 0.0
var _last_hour := -1


## The fire's light stops at the cabin walls. Unshadowed (as in 1.0) it shone through them and lit the sauna, snow and pines
## out back orange. The walls, mantel and chimney are one mesh, so instead of letting it all cast (the mantel then hid the
## chimney stones) it is stopped by an invisible box just outside the log walls, and what stands in the room (PerfTune puts the
## furniture on FURNITURE_LAYER; Guest) throws a shadow. Never the keeper: a step from the fire theirs blacked out half the room.
## Each layer its own bit: the box once shared the painted faces' (Guest.FACE_LAYER), and so the keeper cast after all.
const WALL_LAYER := 1 << 13
const FURNITURE_LAYER := 1 << 12   ## only the hearth draws these into its shadow map (every other light skips them: `_box_unseen`)
const LAMP_LAYER := 1 << 16   ## a box just inside the log walls: on Low it alone stops the porch light (Quality.lamp)
const FIREBOX_LAYER := 1 << 11   ## the brick the fire burns in and the pot over it: lit from the flames (`_bed`), not from out in the room
const SNOW_LAYER := SkyLook.SNOW_LAYER   ## the yard snow renders only on this layer, which the hearth light skips

## Puts `g` on render layers `to`. Always this, not `g.layers = to`, for one already in the scene: Godot 4.7.2 leaves a lamp that lit it and
## ignores the new layer (`light_cull_mask`) pointing at it for good, also after it is freed ("BUG, indexing did not unpair geometries from light").
static func put_on(g: GeometryInstance3D, to: int) -> void:
	if not g.is_inside_tree():
		g.layers = to
		return
	RenderingServer.instance_set_scenario(g.get_instance(), RID())   # out of every lamp's list, and in again
	g.layers = to
	RenderingServer.instance_set_scenario(g.get_instance(), g.get_world_3d().scenario)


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
	var inner := box.duplicate() as MeshInstance3D
	inner.name = "LampWalls"
	var im := bm.duplicate() as BoxMesh
	im.size = Vector3(8.2, 4.4, 6.3)   # inside the logs, so the porch light still falls on the front wall and door
	inner.mesh = im
	inner.layers = LAMP_LAYER
	inner.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	get_parent().add_child.call_deferred(inner)
	_light.shadow_enabled = true
	_light.shadow_caster_mask = WALL_LAYER | FURNITURE_LAYER
	_light.shadow_opacity = 0.8   # the room's own bounce: a shadow is never black
	Quality.lamp(_light)
	_light.light_cull_mask &= ~SNOW_LAYER   # the hearth hugs the back wall, so its light slipped past the box onto the yard snow
	_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID   # two passes, not six
	_light.omni_range = 12.0   # was 100: the shadow map needs a finite range; the room's far corners are about 6.5 m away
	_box_unseen.call_deferred()


## Only the hearth sees the box: the moon, the porch light and the rest don't (it stands 20 cm proud of the front wall, so the
## porch light threw its shadow over the whole door and the wreath glowed against it).
func _box_unseen() -> void:
	for d in get_tree().root.find_children("*", "Light3D", true, false):
		if d != _light:
			(d as Light3D).shadow_caster_mask &= ~(WALL_LAYER | LAMP_LAYER | FURNITURE_LAYER | (0 if d == _bed else FIREBOX_LAYER))
			Quality.lamp(d)


## The room's light hangs 0.8 m out from the logs, so it lit the back of the hearth flat, from the front, and the pot on the side away from
## the fire. The firebox has a light of its own in the flames instead: brightest on the brick behind them, dying away up the soot and along
## the cheeks, with the pot's shadow on the one behind it.
func _light_firebox() -> void:
	_light.light_cull_mask &= ~FIREBOX_LAYER
	_bed = OmniLight3D.new()
	_bed.name = "HearthBed"
	_bed.position = Vector3(LOGS_X, 0.56, -2.70)
	_bed.omni_range = 1.7
	_bed.omni_attenuation = 1.4
	_bed.light_cull_mask = FIREBOX_LAYER
	_bed.shadow_caster_mask = FIREBOX_LAYER
	_bed.shadow_enabled = Quality.pick("q_shadow") > 0
	_bed.shadow_blur = 2.0
	_bed.shadow_opacity = 0.75
	_bed.light_specular = 0.3
	_bed.light_volumetric_fog_energy = 0.0
	get_parent().add_child.call_deferred(_bed)
	_bounce = OmniLight3D.new()   # and what comes back off the hearthstone and the room: without it the pot's front was blue
	_bounce.name = "HearthBounce"
	_bounce.position = _light.position
	_bounce.omni_range = 2.5
	_bounce.light_cull_mask = FIREBOX_LAYER
	_bounce.light_specular = 0.0
	_bounce.light_volumetric_fog_energy = 0.0
	get_parent().add_child.call_deferred(_bounce)
	if not get_parent().is_built:
		await get_parent().built
	for n in ["Cabin_firebox", "Item_cauldron"]:
		for m in InnDress.meshes(get_parent().get_node("Model/" + n)):
			put_on(m, FIREBOX_LAYER)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if n == "Cabin_firebox" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _ready() -> void:
	add_to_group("fire")
	_light = get_parent().get_node("Hearth")
	_keep_light_in()
	_light_firebox()
	_build_flames()
	_build_embers()
	_build_sparks()
	var h := Usable.new()
	h.position = HEARTH_USE
	h.radius = 2.4
	h.pick_height = 0.4
	h.pick_radius = 0.75
	h.label = _fire_label
	h.hold = true   # a click begins it on the press, so that holding it goes on too (_more_logs)
	h.used.connect(func(_p):
		if WakeState.asleep() and WakeState.inst:
			WakeState.inst.use_hearth()
		elif _holding_wood():
			_toss_log()
			_feeding = true)
	add_child(h)
	_hearth = h
	var d := Usable.new()
	d.position = DOOR_AT   # on the door itself, so neither side of it is behind the wall
	d.radius = 1.6
	d.pick_height = 1.0
	d.pick_radius = 0.8
	d.label = func(): return "E: close" if GameState.n.get("doorOpen", false) else "E: open"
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
			var leaf := Usable.new()   # and the open leaf itself, wherever you look on it: what is behind it (the wardrobe) is not offered through it
			leaf.name = "DoorLeaf"
			leaf.position = d.position
			leaf.radius = d.radius
			leaf.label = func(): return d.label.call() if GameState.n.get("doorOpen", false) else ""
			leaf.used.connect(func(_p): toggle_door())
			add_child(leaf)
			for m: MeshInstance3D in c.hinge.find_children("*", "MeshInstance3D", true, false):
				leaf.cover(m, m.get_aabb(), c.hinge)
	set_door(GameState.n.get("doorOpen", false))


# ---------------------------------------------------------------- 1.0 helpers others read

## How hard it blows tonight (0-1).
static func storm() -> float:
	return SkyLook.storm()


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
	if WakeState.asleep() and WakeState.inst:
		return WakeState.inst.hearth_label()
	var w: int = int(GameState.n.get("wood", 0))
	if w > 0 and not _holding_wood():
		return "Hold firewood first"
	return "E: add log" if w > 0 else "Needs firewood"


## The firewood has to be in your mittens, not just in the stack (hotbar: number keys or Q).
func _holding_wood() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	return p != null and "hands" in p and p.hands.held_key_now() == "wood"


var _hearth: Usable
var _feeding := false      ## the press that threw the last log is still down
const ENOUGH := 90.0       ## a held button stops here: the next log would mostly go to waste (a new press still adds one)


func _toss_log() -> void:
	var turn := Basis(Vector3.UP, randf_range(-0.3, 0.3))
	LogToss.throw(get_tree().get_first_node_in_group("player").hands, func(): return global_transform * Transform3D(turn, WakeState.FIREBOX), feed)


## Hold the button and the logs keep coming, one after the other, while you look at the hearth.
func _more_logs() -> void:
	if not _feeding or HandMove.running > 0:
		return
	var p := get_tree().get_first_node_in_group("player")
	if not Usable.held() or GameState.ui_open or p == null or p._target != _hearth or float(GameState.n.fire) >= ENOUGH or not _holding_wood():
		_feeding = false
		return
	_toss_log()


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
	_embers.amount_ratio = 1.0
	_embers.restart()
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
	_more_logs()


var _shiver_in := 0.0

## How far a blizzard has frozen you, 0 to 1: frost creeps over the view (film.gd) and your legs slow down (player.gd) until you warm up.
static func frozen() -> float:
	return 1.0 - smoothstep(4.0, 42.0, float(GameState.n.get("body", 75.0))) if GameState.n.get("event", "") == "blizzard" else 0.0


## One step of the heat: the fire burns, the cabin follows the fire, the keeper follows the cabin (or the cold outside).
## `n.time` is the night clock's (PR 4); until then the fire and the warmth run on real seconds all the same.
func simulate(dt: float) -> void:
	var n: Dictionary = GameState.n
	var g: Dictionary = GameState.g
	if WakeState.asleep():   # cold and dark until you light it, but never dangerous
		n["fire"] = 0.0
		return
	var s := storm()
	var easy := GameState.tut_active()   # the tutorial night: a fire that never quite dies
	var ev: String = n.get("event", "")
	var burn := (0.5 + s * 0.35) * 0.85 * (0.5 if n.get("fireMagic", false) else 1.0) * (0.75 if GameState.has_up("hearth") else 1.0)
	if LostTrail.out():   # night 7: your guest minds the fire while you are out looking
		burn = 0.0
	burn *= 1.55 if ev == "blizzard" else (1.2 if ev == "wind" else (0.8 if ev == "calm" else 1.0))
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
	target -= 5.0 if ev == "blizzard" else 9.0 if ev == "coldsnap" else (5.0 if ev == "clear" else (3.0 if ev == "wind" else 0.0))
	target = clampf(target, 0.0, 100.0)
	var rate := 0.06
	if target < n.cabin:
		rate = (0.025 if gifts.get("rug") else 0.045) * (0.75 if GameState.has_up("windows") else 1.0) * (0.85 if GameState.has_up("insul") else 1.0)
	n["cabin"] = float(n.cabin) + (target - float(n.cabin)) * rate * dt * 2.0
	# the keeper's own warmth
	var outside := keeper_outside()
	var out_of_wind := outside and ev == "blizzard" and SkyLook.sheltered
	if out_of_wind:
		n["body"] = move_toward(float(n.body), maxf(float(n.body), 70.0), 4.0 * dt)
	elif outside:
		var lantern_in_hand: bool = n.get("lantern") and n.get("sel") == "lantern"
		n["body"] = float(n.body) - (0.5 if easy else 1.0) * (0.55 + s * 0.9) * (0.85 if lantern_in_hand else 1.0) \
			* (0.6 if gifts.get("mittens") else 1.0) * (0.5 if float(n.cozy) > 0.0 else 1.0) * (0.8 if GameState.has_up("path") else 1.0) * (0.5 + 0.35 * SkyLook.squall if ev == "blizzard" else 1.0) * dt   # in a blizzard it is not only a feeling (frozen()), so it comes on slower: about 40 s to the first frost
	if float(n.get("saunaHot", 0.0)) > 0.0:
		n["saunaHot"] = float(n.saunaHot) - dt
		if outside:
			n["body"] = maxf(n.body, 85.0)
	n["cozy"] = maxf(0.0, float(n.cozy) - dt)
	if not outside:
		n["body"] = float(n.body) + (float(n.cabin) - float(n.body)) * 0.09 * dt   # warm up indoors
	n["body"] = clampf(n.body, 0.0, 100.0)
	_shiver_in -= dt
	if frozen() > 0.3 and _shiver_in <= 0.0:
		_shiver_in = 5.0 - 2.0 * frozen()
		Sfx.play("cold_breath", null, 0.2 + 0.2 * frozen())
	if outside and not out_of_wind:   # reminders on the way down: only a blizzard slows you, and nothing makes you pass out
		if n.body < 30.0 and not n.get("warn30", false):
			n["warn30"] = true
			_note("You are freezing, and it is slowing you down. Get inside!" if ev == "blizzard" else "Your hands are going numb. Time to head in by the fire.")
		if n.body < 15.0 and not n.get("warn15", false):
			n["warn15"] = true
			_note("You can barely move. Find the door!" if ev == "blizzard" else "Brr! The fire would feel lovely right now.")
	if n.body > 40.0:
		n["warn30"] = false
		n["warn15"] = false


# ---------------------------------------------------------------- what it looks like

func _show(dt := 0.0) -> void:
	_t += dt
	var f: float = clampf(float(GameState.n.fire) / 100.0, 0.0, 1.0)
	var on: bool = f > 0.04
	_flames.visible = on
	var heat := (0.1 + f * 1.6) * (0.85 + 0.15 * sin(_t * 2.3))
	var cold := WakeState.asleep()
	if cold:
		heat = 0.0
	for m in _hearth_wood:
		m.visible = not cold or WakeState.inst != null and WakeState.inst.log_in() and m.name.begins_with("Hearth_logs")
	_logs.set_shader_parameter("glow", heat * 1.6)
	_flames.scale = Vector3(0.62 + f * 0.43, 0.3 + f * 0.85, 0.62 + f * 0.43)
	if on:
		_pop -= dt
		if _pop <= 0.0:
			_pop = randf_range(2.0, 8.0)
			_embers.amount_ratio = randf_range(0.15, 0.4)
			_embers.restart()
	_sparks.emitting = on
	_sparks.amount_ratio = 0.2 + f * 0.8
	# 1.0 fireLight: intensity (2.2 + fire * 7.2) * flicker, colour HSL(.07 + fire * .02, 1, .55) in linear light
	_light.light_energy = 0.0 if cold else (2.2 * minf(1.0, f * 4.0) + f * 7.2) * NightSky.fire_flicker(_t) * NightSky.I2E if WakeState.on() else (2.2 + f * 7.2) * NightSky.fire_flicker(_t) * NightSky.I2E
	_light.light_color = _hsl_full(0.060 + f * 0.016, 0.60).linear_to_srgb()
	_bed.light_energy = _light.light_energy * BED
	_bed.light_color = _light.light_color
	_bounce.light_energy = _light.light_energy * 0.22
	_bounce.light_color = _light.light_color
	for l: Light3D in [_light, _bed, _bounce]:   # out: no shadow maps to draw either
		l.visible = l.light_energy > 0.001
	var k := 0
	for l in get_tree().get_nodes_in_group("flicker_light"):   # the stove and the sign lantern: each its own phase
		k += 1
		(l as Light3D).light_energy = float(l.get_meta("flicker")) * NightSky.fire_flicker(_t + k * 3.7) / 0.82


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


## A burst when the fire takes a piece, and a few at a time when a log crackles; they skip on the hearthstone.
func _build_embers() -> void:
	_embers = Fx.sparks(40, 1.3, Vector2(0.2, 0.06), 1.5, true)
	_embers.position = FIRE_AT + Vector3(-0.38 + LOGS_X, 0.2, -0.15)
	var pm := _embers.process_material as ParticleProcessMaterial
	pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	pm.collision_bounce = 0.35
	pm.collision_friction = 0.3
	add_child(_embers)
	var stone := GPUParticlesCollisionBox3D.new()
	stone.size = Vector3(2.4, 0.4, 1.6)
	stone.position = Vector3(0, -0.08, -2.4)
	add_child(stone)


## 2.0: sparks drift up off the logs all the time, hot white-orange cooling to red, swirling in the draught. They die before the
## firebox's top so none float into the room.
func _build_sparks() -> void:
	_sparks = Fx.sparks(22, 1.3, Vector2(0.22, 0.08), 0.6)
	_sparks.position = FIRE_AT + Vector3(-0.38 + LOGS_X, 0.15, -0.15)
	_sparks.visibility_aabb = AABB(Vector3(-0.6, -0.2, -0.4), Vector3(1.2, 1.4, 0.8))
	add_child(_sparks)


## The flames on the logs, scaled by how high the fire is.
func _build_flames() -> void:
	_flames = Fx.flames(20, Vector2(0.17, 0.05), 0.6)
	((_flames.draw_pass_1 as QuadMesh).material as ShaderMaterial).set_shader_parameter("bright", 0.62)   # so many licks in so small a place burned out to cream and hid the logs
	_flames.position = Vector3(LOGS_X, 0.30, -2.67)
	_flames.visible = false
	add_child(_flames)
	_build_logs()


## The wood on the fire, the coals under it and the firedogs (clay_firebox.glb, build_cabin_clay.py `firewood`); the cracks in it glow with the fire.
func _build_logs() -> void:
	var lib := (load("res://assets/models/clay_firebox.glb") as PackedScene).instantiate()
	for part in ["Hearth_logs", "Hearth_coals"]:
		var m := (lib.find_child(part, true, false) as MeshInstance3D).duplicate() as MeshInstance3D
		m.position = Vector3(LOGS_X, 0.235, -2.68)
		_hearth_wood.append(m)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count():
			if _logs == null:
				var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
				_logs = ShaderMaterial.new()
				_logs.shader = preload("res://shaders/hearth.gdshader")
				_logs.set_shader_parameter("tex", mat.albedo_texture)
				_logs.set_shader_parameter("bumps", mat.normal_texture)
			m.set_surface_override_material(i, _logs)
		add_child(m)
	lib.free()
