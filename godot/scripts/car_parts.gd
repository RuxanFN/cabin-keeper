class_name CarParts
extends Node3D
## The keeper's car's working parts (PR 147), a child of drive_car made in its `_ready`: headlights that come on at dusk,
## snow settling on the glass and the wipers clearing it, the hood (the engine under it is `car_engine.py`), the firewood
## crate rocking on the springs, supply crates on the roof rack, the name on the plates, and the paint (Decor's `car` and
## `cartrim` categories). The snow on the windscreen and the rear glass is simulated (`Pane`): flakes land one by one
## (more at speed), and each blade scrapes the cells it sweeps and pushes the snow ahead of it as a ridge that piles
## up at the ends of its stroke. The shader (car_glass.gdshader) draws the depth map. The horn, rattles, radio, sticky door and breakdowns are car_trip.gd.

const HOOD_OPEN := 1.05          ## rad, Hood opens with +X rotation
const HOOD_TIME := 0.7
const STROKE := 1.5              ## s for one wiper stroke, up and back
const FRONT_SPAN := deg_to_rad(105.0)   ## rad the front blades sweep (their pivots turn the negative way): flat, past upright to lean toward the driver's pillar
const REAR_SPAN := 2.5
const CELL := 0.005              ## m: one cell of the snow map on the glass
const FOG_CELL := 0.012          ## m: one cell of the breath-mist map (where a mitten has wiped)
const FLAKES := 700.0            ## flakes per m2 per second on parked glass at Snowfall.amt 1
const FLAKE := 0.07              ## depth one flake adds at its cell (half that round it); 1 is a few mm of snow
const PILE_MAX := 1.4            ## the ridge a blade pushes never gets deeper than this
const START_SNOW := 0.3          ## the glass starts snowy (it sat out in the snow): the wipers clear it as you pull away
const MELT := 0.012              ## per second the glass outside the fans melts off (the heater), plus MELT_SPD per m/s the wind blows off:
const MELT_SPD := 0.002          ## at 13 m/s the corners the blades never reach hold a lasting layer, so the fans show against it
const FAN_MELT := 0.1            ## the share of that inside the fans, so snow there builds up (about 12 s to WIPE_AT at 13 m/s)
const WIPE_AT := 0.12            ## the wipers start when the wiped fans hold this much (a light dusting, before it hides the road), then stop once clear
const CARRY := 4.0               ## cells a blade pushes its bank of snow before half of it has slid off past the rubber
const RIDGE := 0.45              ## pushed-up snow above this depth slumps and melts away fast (RIDGE_MELT per s) while driving,
const RIDGE_MELT := 0.45         ## so a stroke's ridges last a few seconds and sink into the layer round them, never pile up
const WET_FOR := 9.0             ## s a swept band stays wet (a streaky film, then beads drying off); the shader times it
const CARGO_MAX := 2
const PLATE_W := 0.36            ## m of plate the name may fill
const PLATE_H := 0.07
const NAME_MAX := 10
const GLASS := preload("res://shaders/car_glass.gdshader")

var car: VehicleBody3D
var model: Node3D
var hood: Node3D
var hood_open := false
var hood_rest := 0.0            ## rad the shut hood sits at: a wrecked nose leaves it ajar (car_dents.gd)
var glass_snow := 0.0            ## mean depth on the panes outside the wiper fans (measured, read only)
var fresh := 0.0                 ## mean depth inside the fans (measured): the wipers start above WIPE_AT
var wiping := false
var wipers_on := false           ## Q in the car: the wipers run on until Q again (else they come on by themselves at WIPE_AT)
var strokes := 0                 ## for the check
var _phase := 0.0                ## 0..1 through a stroke
var _clock := 0.0                ## s, the wet map's clock (the shader's `now`)
var _wipers: Array = []          ## {node, rest, sign, span}
var _mats: Array[ShaderMaterial] = []
var _panes: Array[Pane] = []
var _stat_t := 0.0
var _cargo: Node3D
var _tilt := Vector2.ZERO        ## the cargo crate's pitch, roll (rad)
var _tilt_v := Vector2.ZERO
var _last_v := Vector3.ZERO
var _slot: Node3D
var _roof: Array[Node3D] = []
var _plates: Array[Label3D] = []
var _light_t := 0.0
var _name_panel: CanvasLayer


func _ready() -> void:
	car = get_parent()
	model = car.get_node("Model")
	hood = model.find_child("Hood")
	_cargo = model.find_child("Cargo")
	_slot = model.find_child("CargoSlot")
	var front := [["WiperL", -1.0, FRONT_SPAN], ["WiperR", -1.0, FRONT_SPAN], ["WiperRear", 1.0, REAR_SPAN]]
	for w in front:
		var n: Node3D = model.find_child(w[0])
		if n:
			_wipers.append({"node": n, "rest": n.basis, "sign": w[1], "span": w[2]})
	_glass("Windshield", Vector2(1.28, 0.577), [Vector2(0.17, 0.079), Vector2(0.768, 0.079)], Vector2(0.08, 0.48), FRONT_SPAN, 1.0)   # build_car.py: pivots at x -.47 and .128, rubber .08-.48 out
	_glass("RearGlass", Vector2(1.2, 0.354), [Vector2(0.6, 0.02)], Vector2(0.02, 0.36), REAR_SPAN, 0.45)
	var h := _use(0, _hood_label, func(_p): toggle_hood())
	h.cover(car, AABB(Vector3(-1.0, 0.15, -2.1), Vector3(2.0, 1.0, 1.5)))   # the whole nose, wings and grille
	if hood:
		h.cover(car, AABB(Vector3(-0.77, 0.86, -1.76), Vector3(1.54, 0.17, 1.18)), hood)   # and the hood itself, up in the air too
	_use(1, _rack_label, func(_p): rack()).cover(car, AABB(Vector3(-0.77, 1.5, 0.0), Vector3(1.54, 0.65, 1.75)))
	var plates := _use(1, func(): return "" if car.driving or GameState.ui_open else "E: name the car", func(_p): ask_name())
	plates.cover(car, AABB(Vector3(-0.28, 0.14, 1.9), Vector3(0.56, 0.26, 0.22)))
	plates.cover(car, AABB(Vector3(-0.28, 0.28, -2.16), Vector3(0.56, 0.24, 0.2)))
	for k in ["PlateTextF", "PlateTextR"]:
		var m: Node3D = model.find_child(k)
		if m:
			_plate(m, k == "PlateTextF")
	set_plate()
	place_roof()
	get_tree().call_group.call_deferred("decor", "apply")   # the paint, now the car is in its group


func _use(priority: int, label: Callable, fn: Callable) -> Usable:
	var u := Usable.new()
	u.radius = 3.4
	u.priority = priority
	u.label = label
	u.used.connect(fn)
	add_child(u)
	return u


# --- lights -------------------------------------------------------------------------------------------------------

## Dusk, the night, or weather you can't see through.
static func want_lights() -> bool:
	var h := NightClock.sky_hour()
	return h >= 19.4 or h < 7.0 or GameState.n.get("event", "") in ["fog", "blizzard"]   # dusk, night and the dark early morning


# --- glass and wipers ---------------------------------------------------------------------------------------------

## One pane's snow: a depth map in cells of CELL metres (u across, v up the pane), uploaded as a float texture.
class Pane:
	var mi: MeshInstance3D
	var mat: ShaderMaterial
	var size: Vector2
	var res: Vector2i
	var depth: PackedFloat32Array
	var img: Image
	var tex: ImageTexture
	var pivots: Array            ## Vector2, metres on the pane
	var blade: Vector2           ## the rubber's reach from the pivot (from, to), metres
	var span: float
	var hit: float               ## how much of the falling snow strikes it (the windscreen faces the drive)
	var angle := 0.0             ## where the blades were last frame (rad from +u toward +v)
	var fan: PackedInt32Array    ## cells the blades reach, and the rest
	var rest: PackedInt32Array
	var wiped: PackedFloat32Array   ## per cell: the clock when a blade last passed (the wet film)
	var wimg: Image
	var wtex: ImageTexture
	var dirty := true
	var wdirty := true
	var fog: PackedFloat32Array  ## the breath mist on the inside, per FOG_CELL: 1 misted, 0 wiped clean by a mitten
	var fres: Vector2i
	var fimg: Image
	var ftex: ImageTexture
	var fdirty := false

	## The snow brush swept the outside round m (metres on the pane), r across.
	func scrape(m: Vector2, r: float) -> void:
		var cx := m.x / CELL
		var cy := (1.0 - m.y / size.y) * res.y
		var rc := r / CELL
		for y in range(maxi(0, int(cy - rc)), mini(res.y, int(cy + rc) + 1)):
			for x in range(maxi(0, int(cx - rc)), mini(res.x, int(cx + rc) + 1)):
				if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() < rc:
					depth[y * res.x + x] = 0.0
		dirty = true

	## The keeper's mitten rubbed the inside of the glass round m (metres on the pane), r across.
	func rub(m: Vector2, r: float, k: float) -> void:
		var cx := m.x / FOG_CELL
		var cy := (1.0 - m.y / size.y) * fres.y
		var rc := r / FOG_CELL
		for y in range(maxi(0, int(cy - rc)), mini(fres.y, int(cy + rc) + 1)):
			for x in range(maxi(0, int(cx - rc)), mini(fres.x, int(cx + rc) + 1)):
				var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / rc
				if d < 1.0:
					var i := y * fres.x + x
					fog[i] = maxf(0.0, fog[i] - k * (1.0 - d * d))
		fdirty = true

	func refog(amt: float) -> void:
		if amt <= 0.0:
			return
		for i in fog.size():
			if fog[i] < 1.0:
				fog[i] = minf(1.0, fog[i] + amt)
				fdirty = true

	func idx(m: Vector2) -> int:
		var x := int(m.x / CELL)
		var y := int((1.0 - m.y / size.y) * res.y)   # the texture's rows run down the pane (UV.y 0 at the top)
		return -1 if x < 0 or y < 0 or x >= res.x or y >= res.y else y * res.x + x

	func add(m: Vector2, v: float) -> void:
		var i := idx(m)
		if i < 0:
			return
		depth[i] = minf(depth[i] + v, PILE_MAX)
		var x := i % res.x
		for o in [[1, 0.5], [-1, 0.5], [res.x, 0.5], [-res.x, 0.5], [res.x + 1, 0.2], [res.x - 1, 0.2], [-res.x + 1, 0.2], [-res.x - 1, 0.2]]:   # a round flake
			var j: int = i + o[0]
			var jx := j % res.x
			if j >= 0 and j < depth.size() and absi(jx - x) <= 1:
				depth[j] = minf(depth[j] + v * o[1], PILE_MAX)

	## The blades swept from angle a0 to a1: scrape what they pass and push it ahead, a ridge along the rubber.
	func wipe(a0: float, a1: float, now: float) -> void:
		if is_equal_approx(a0, a1):
			return
		var dir := signf(a1 - a0)
		var lo := minf(a0, a1)
		var hi := maxf(a0, a1)
		var step := CELL * 0.8
		for p in pivots:
			var r := blade.x
			while r <= blade.y:
				var got := 0.0
				var a := lo
				var da := step / r
				while a <= hi + da * 0.5:
					var i := idx(p + Vector2(cos(a), sin(a)) * r)
					if i >= 0:
						wiped[i] = now
						if depth[i] > 0.0:   # the rubber takes it all: swept glass is clean, no specks or streaks left
							got += depth[i]
							depth[i] = 0.0
					a += da
				if got > 0.0:
					# the blade pushes a bank ahead of it, a ridge five cells wide that it scrapes up again next frame, so the
					# bank rides along and grows, losing a share per cell travelled (CARRY) as it rolls off past the rubber;
					# where the stroke turns it stays, a ridge along the fan's edge. The last 1.5 cm of rubber leaves its
					# share as a rim just past the tip, the round outer edge of the fan
					var carried := got * pow(0.5, (hi - lo) * r / CELL / CARRY)
					if r < blade.y - CELL * 3.0:
						# a ragged bank: where it starts and how wide it is change along the rubber
						var ah := (hi if dir > 0.0 else lo) + dir * CELL * randf_range(0.5, 2.0) / r
						var wide := randi_range(3, 6)
						for c in wide:
							var t := (c + 0.5) / wide
							add(p + Vector2(cos(ah), sin(ah)) * r, carried * 0.5 * 1.5 * t * (1.0 - t) * 4.0 / wide)
							ah += dir * CELL / r
					else:   # spread along the whole arc swept this frame, so the rim is a ridge, not a row of beads
						var cells := maxi(1, ceili((hi - lo) * blade.y / CELL))
						for c in cells:
							var am := lerpf(lo, hi, (c + randf()) / cells)
							add(p + Vector2(cos(am), sin(am)) * (blade.y + CELL * randf_range(0.8, 2.5)), carried * 0.2 / cells)
				r += step
		dirty = true
		wdirty = true

	func mean(cells: PackedInt32Array) -> float:
		var t := 0.0
		var n := 0
		for j in range(0, cells.size(), 3):
			t += minf(depth[cells[j]], 1.0)
			n += 1
		return t / maxf(n, 1.0)

	func upload() -> void:
		if not dirty:
			return
		dirty = false
		img.set_data(res.x, res.y, false, Image.FORMAT_RF, depth.to_byte_array())
		tex.update(img)
		if wdirty:
			wdirty = false
			wimg.set_data(res.x, res.y, false, Image.FORMAT_RF, wiped.to_byte_array())
			wtex.update(wimg)

	func upload_fog() -> void:
		if fdirty and fimg:
			fdirty = false
			fimg.set_data(fres.x, fres.y, false, Image.FORMAT_RF, fog.to_byte_array())
			ftex.update(fimg)


func _glass(mesh: String, size: Vector2, pivots: Array, blade: Vector2, span: float, hit: float) -> void:   ## blade: the rubber's reach (from, to), m
	var mi := model.find_child(mesh) as MeshInstance3D
	if mi == null:
		return
	var m := ShaderMaterial.new()
	m.shader = GLASS
	mi.material_override = m
	_mats.append(m)
	var p := Pane.new()
	p.mi = mi
	p.mat = m
	p.size = size
	p.res = Vector2i(ceili(size.x / CELL), ceili(size.y / CELL))
	p.pivots = pivots
	p.blade = blade
	p.span = span
	p.hit = hit
	p.depth.resize(p.res.x * p.res.y)
	p.img = Image.create_empty(p.res.x, p.res.y, false, Image.FORMAT_RF)
	p.tex = ImageTexture.create_from_image(p.img)
	p.wiped.resize(p.depth.size())
	p.wiped.fill(-1000.0)
	p.wimg = Image.create_empty(p.res.x, p.res.y, false, Image.FORMAT_RF)
	p.wtex = ImageTexture.create_from_image(p.wimg)
	for y in p.res.y:   # which cells the blades reach
		for x in p.res.x:
			var c := Vector2((x + 0.5) * CELL, (1.0 - (y + 0.5) / p.res.y) * size.y)
			var in_fan := false
			for pv in pivots:
				var d: Vector2 = c - pv
				var a := atan2(d.y, d.x)
				in_fan = in_fan or (d.length() >= blade.x and d.length() <= blade.y and a >= 0.0 and a <= span)
			if in_fan:
				p.fan.append(y * p.res.x + x)
			else:
				p.rest.append(y * p.res.x + x)
	p.fres = Vector2i(ceili(size.x / FOG_CELL), ceili(size.y / FOG_CELL))
	p.fog.resize(p.fres.x * p.fres.y)
	p.fog.fill(1.0)
	p.fimg = Image.create_empty(p.fres.x, p.fres.y, false, Image.FORMAT_RF)
	p.fimg.set_data(p.fres.x, p.fres.y, false, Image.FORMAT_RF, p.fog.to_byte_array())
	p.ftex = ImageTexture.create_from_image(p.fimg)
	m.set_shader_parameter("mist_map", p.ftex)
	m.set_shader_parameter("snow_map", p.tex)
	m.set_shader_parameter("wipe_map", p.wtex)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("pivot_a", pivots[0])
	m.set_shader_parameter("pivot_b", pivots[-1])
	m.set_shader_parameter("reach", blade)
	m.set_shader_parameter("span", span)
	m.set_shader_parameter("wet_for", WET_FOR)
	_panes.append(p)
	dust(START_SNOW, p)


## The snow brush at a world point: sweeps the snow off any pane it is on (the UVs span each pane's box: build_car pane_uv).
func brush_glass(at: Vector3, r: float) -> bool:
	var hit := false
	for p in _panes:
		var l: Vector3 = p.mi.global_transform.affine_inverse() * at
		var b: AABB = p.mi.get_aabb()
		if not b.grow(0.12).has_point(l):
			continue
		var u := (l.x - b.position.x) / b.size.x
		var v := (l.y - b.position.y) / b.size.y
		p.scrape(Vector2(u * p.size.x, v * p.size.y), r)
		p.upload()
		hit = true
	if hit:
		_stats()
	return hit


## The keeper's mitten on the inside of the windscreen at uv (0..1 across, 0..1 up from the bottom): clears the mist there.
func rub_inside(uv: Vector2, r: float, k: float) -> void:
	if _panes.is_empty():
		return
	var p: Pane = _panes[0]
	p.rub(Vector2(uv.x * p.size.x, uv.y * p.size.y), r, k)


## Snow over a whole pane (all of them if none is given): about `amt` deep, in drifts. The night parked, a check, a shot.
func dust(amt: float, only: Pane = null) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = randi()
	nz.frequency = 0.08
	for p in _panes:
		if only and p != only:
			continue
		for i in p.depth.size():
			var x := i % p.res.x
			var y := i / p.res.x
			p.depth[i] = maxf(0.0, amt * (1.0 + 0.55 * nz.get_noise_2d(x, y) + 0.4 * (float(y) / p.res.y)))   # banked up at the foot
		p.dirty = true
		p.upload()
	_stats()


## Shots: the blades stopped part way up their sweep (0..1), the snow scraped to there.
func sweep_to(k: float) -> void:
	for p in _panes:
		p.wipe(0.0, p.span * k, _clock)
		p.angle = 0.0
		p.upload()
	for w in _wipers:
		w.node.basis = w.rest * Basis(Vector3.UP, w.sign * w.span * k)
	_stats()


func _stats() -> void:
	var f := 0.0
	var g := 0.0
	for p in _panes:
		f = maxf(f, p.mean(p.fan))
		g = maxf(g, p.mean(p.rest))
	fresh = f
	glass_snow = g


func _wipe(dt: float) -> void:
	_clock += dt
	for m in _mats:
		m.set_shader_parameter("now", _clock)
	var spd := absf(car.forward_speed()) if car.driving else 0.0
	for p in _panes:   # flakes landing: more on the windscreen as you drive into the snow
		var n := FLAKES * Snowfall.amt * p.size.x * p.size.y * p.hit * (1.0 + spd / 5.0) * dt
		var count := int(n) + (1 if randf() < n - int(n) else 0)
		for i in count:
			p.add(Vector2(randf() * p.size.x, randf() * p.size.y), FLAKE * randf_range(0.6, 1.4))
		if count > 0:
			p.dirty = true
	_stat_t -= dt
	if _stat_t <= 0.0:
		_stat_t = 0.2
		if car.driving:   # the defroster and the wind keep the unwiped glass to a thin, patchy layer
			var rate := 0.2 * (MELT + MELT_SPD * spd)
			var keep := exp(-rate)
			var keep_fan := exp(-rate * FAN_MELT)
			var slump := exp(-0.2 * RIDGE_MELT)
			for p in _panes:
				for i in p.rest:
					var v := p.depth[i] * keep
					p.depth[i] = v if v <= RIDGE else RIDGE + (v - RIDGE) * slump
				for i in p.fan:
					var v := p.depth[i] * keep_fan
					p.depth[i] = v if v <= RIDGE else RIDGE + (v - RIDGE) * slump
				p.dirty = true
		_stats()
	if not wiping and car.driving and (wipers_on or fresh > WIPE_AT):
		wiping = true
		_phase = 0.0
		_stroke()
	if wiping:
		_phase += dt / STROKE
		if _phase >= 1.0:
			_phase = 0.0
			_stats()
			if car.driving and (wipers_on or fresh > WIPE_AT):
				_stroke()
			else:
				wiping = false
	var up := 0.5 - 0.5 * cos(_phase * TAU) if wiping else 0.0   # 0 at rest, 1 at the top
	for w in _wipers:
		w.node.basis = w.rest * Basis(Vector3.UP, w.sign * w.span * up)
	for p in _panes:
		var a := p.span * up
		p.wipe(p.angle, a, _clock)
		p.angle = a
		p.upload()
		p.refog(dt / 9.0 * car.cockpit.mist)   # a wiped streak mists over again while the air in the car is damp
		p.upload_fog()


func toggle_wipers() -> void:
	wipers_on = not wipers_on
	Sfx.play("knock", car.global_position + Vector3.UP, 0.25, 1.8)   # the dash switch clicks


func _stroke() -> void:
	strokes += 1
	Sfx.play("wiper", car.global_position + car.global_basis.z * -0.4 + Vector3.UP, 0.45, randf_range(0.95, 1.05))


# --- hood -------------------------------------------------------------------------------------------------------

func _hood_label() -> String:
	if car.driving or GameState.ui_open:
		return ""
	var t: String = car.trip.hood_label() if car.trip else ""
	if t != "":
		return t
	return "E: shut the hood" if hood_open else "E: open the hood"


func toggle_hood() -> void:
	if car.trip and car.trip.hood_use():
		return
	set_hood(not hood_open)


func set_hood(open: bool, instant := false) -> void:
	if hood == null or open == hood_open:
		return
	hood_open = open
	if instant:
		hood.rotation.x = HOOD_OPEN if open else hood_rest
		return
	var tw := create_tween()
	tw.tween_property(hood, "rotation:x", HOOD_OPEN if open else hood_rest, HOOD_TIME * (1.0 if open else 0.6)) \
		.set_trans(Tween.TRANS_SINE if open else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	var snd := AudioStreamPlayer3D.new()   # the recorded latch and lift, or the slam as she lands
	snd.stream = load("res://assets/sfx/car/" + ("hood_open.wav" if open else "hood_close.wav"))
	snd.bus = "SFX"
	snd.unit_size = 6.0
	snd.volume_db = -3.0 if open else -1.0
	snd.finished.connect(snd.queue_free)
	hood.add_child(snd)
	if open:
		snd.play()
	else:
		tw.tween_callback(snd.play)


func rest_hood(a: float) -> void:
	hood_rest = a
	if hood and not hood_open:
		hood.rotation.x = a


## The windscreen's crack, on or off (car_glass.gdshader).
func crack(on: bool) -> void:
	_panes[0].mat.set_shader_parameter("crack", 1.0 if on else 0.0)


# --- the cargo crate on its springs -------------------------------------------------------------------------------

func _rock(dt: float) -> void:
	if _cargo == null or dt <= 0.0:
		return
	var v := car.linear_velocity
	var acc := car.global_basis.inverse() * ((v - _last_v) / dt)
	_last_v = v
	# the crate leans back as the car pulls away (+Z is back) and out of a turn; a stiff, well damped spring
	var want := Vector2(clampf(acc.z * 0.012, -0.08, 0.08), clampf(-acc.x * 0.012, -0.08, 0.08))
	_tilt_v += ((want - _tilt) * 140.0 - _tilt_v * 9.0) * dt
	_tilt += _tilt_v * dt
	_cargo.rotation = Vector3(_tilt.x, 0, _tilt.y)


# --- supply crates on the roof ------------------------------------------------------------------------------------

func cargo() -> int:
	return int(GameState.g.get("carCargo", 0))


func _visitors() -> Node:
	return get_tree().get_first_node_in_group("visitors")


func _rack_label() -> String:
	if car.driving or GameState.ui_open:
		return ""
	var holding: bool = GameState.n.get("crate", false) == true
	if holding:
		return "E: load the crate on the roof" if cargo() < CARGO_MAX else "The roof rack is full"
	if cargo() > 0:
		var v := _visitors()
		if v and v.carrying_anything():
			return "Crates on the roof · your hands are full"
		return "E: lift a crate down"
	return ""


## E at the back: a crate in your arms goes up on the rack, otherwise one comes down into them.
func rack() -> bool:
	var n := GameState.n
	if n.get("crate", false) == true:
		if cargo() >= CARGO_MAX:
			return false
		n["crate"] = false
		GameState.g["carCargo"] = cargo() + 1
		Sfx.play("wood", _slot.global_position if _slot else null, 0.7)
	elif cargo() > 0:
		var v := _visitors()
		if v and v.carrying_anything():
			return false
		GameState.g["carCargo"] = cargo() - 1
		n["crate"] = true
		Sfx.play("pickup", _slot.global_position if _slot else null, 0.7)
	else:
		return false
	GameState.save_game()
	place_roof()
	return true


func place_roof() -> void:
	for c in _roof:
		c.queue_free()
	_roof.clear()
	if _slot == null:
		return
	var y := 0.0
	for i in mini(cargo(), CARGO_MAX):
		var m := Hands.clone_item("Item_shipcrate")
		if m == null:
			return
		_slot.add_child(m)
		m.position = Vector3(0, y, 0)
		m.rotation.y = 0.12 * (1 - 2 * (i % 2))   # stacked a little askew, as you'd sling them up
		y += _height(m)
		_roof.append(m)


static func _height(n: Node3D) -> float:
	var top := 0.0
	for mi in InnDress.meshes(n):
		var b: AABB = mi.get_aabb()
		top = maxf(top, b.end.y * mi.scale.y)
	return top if top > 0.05 else 0.32


# --- the name on the plates ---------------------------------------------------------------------------------------

func _plate(marker: Node3D, front: bool) -> void:
	var l := Label3D.new()
	l.font = UiStyle.font(UiStyle.PIXEL, 64)
	l.font_size = 64
	l.outline_size = 0
	l.modulate = Color(0.16, 0.12, 0.1)
	l.shaded = true
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	marker.add_child(l)
	# face out of the plate: the front one looks along the car's -Z, the rear along +Z (a Label3D shows its +Z side)
	var want := Basis(Vector3.UP, PI) if front else Basis.IDENTITY
	l.basis = (marker.global_basis.orthonormalized().inverse() * car.global_basis.orthonormalized()) * want
	l.position = l.basis * Vector3(0, 0, 0.004)
	_plates.append(l)


func car_name() -> String:
	return String(GameState.g.get("carName", ""))


func set_plate() -> void:
	var t := car_name().to_upper()
	for l in _plates:
		l.text = t
		var w := l.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x if t != "" else 1.0
		l.pixel_size = minf(PLATE_W / maxf(w, 1.0), PLATE_H / float(l.font_size))


## A small cream-on-dark panel with one line to type the car's name into (10 letters, Enter keeps it, Esc leaves it).
func ask_name() -> void:
	if _name_panel or GameState.ui_open:
		return
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var bd := UiStyle.backdrop()
	bd.set_anchors_preset(Control.PRESET_CENTER)
	bd.custom_minimum_size = Vector2(520, 220)
	bd.position = -bd.custom_minimum_size / 2.0
	root.add_child(bd)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(360, 0)
	box.position = Vector2(-180, -60)
	root.add_child(box)
	var title := UiStyle.label(UiStyle.PIXEL, 15, UiStyle.GOLD, 0.1)
	title.text = "NAME THE CAR"
	box.add_child(title)
	var line := LineEdit.new()
	line.max_length = NAME_MAX
	line.text = car_name()
	line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 22))
	line.add_theme_font_size_override("font_size", 22)
	line.add_theme_color_override("font_color", UiStyle.CREAM)
	line.add_theme_color_override("caret_color", UiStyle.GOLD)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiStyle.BAR, 0.85)
	sb.border_color = Color(UiStyle.CREAM, 0.3)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	for s in ["normal", "focus"]:
		line.add_theme_stylebox_override(s, sb)
	box.add_child(line)
	var hint := UiStyle.label(UiStyle.PIXEL, 11, Color(UiStyle.CREAM, 0.7), 0.06)
	hint.text = "ENTER  KEEP IT    ESC  NEVER MIND"
	box.add_child(hint)
	_name_panel = layer
	line.text_submitted.connect(func(t: String): _close_name(t))
	line.gui_input.connect(func(e: InputEvent):
		if e.is_action_pressed("ui_cancel"):
			line.accept_event()
			_close_name.call_deferred(null))
	line.grab_focus.call_deferred()
	line.caret_column = line.text.length()


func _close_name(t) -> void:
	if _name_panel == null:
		return
	if t is String:
		name_car(t)
	_name_panel.queue_free()
	_name_panel = null
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func name_car(t: String) -> void:
	t = t.strip_edges().substr(0, NAME_MAX)
	GameState.g["carName"] = t
	GameState.save_game()
	set_plate()
	if t != "":
		get_tree().call_group("hud", "note", "The car is called %s now. It suits her." % t)


# --- every frame --------------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_rock(dt)


func _process(dt: float) -> void:
	_wipe(dt)
	_light_t -= dt
	if car.driving and _light_t <= 0.0 and not car.lamps.manual:   # dusk can fall on the drive (until you switch them yourself, F)
		_light_t = 1.0
		if want_lights() != car.lights_on:
			car._set_lights(want_lights())
