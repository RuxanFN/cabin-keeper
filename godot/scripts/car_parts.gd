class_name CarParts
extends Node3D
## The keeper's car's working parts (PR 147), a child of drive_car made in its `_ready`: headlights that come on at dusk,
## snow settling on the glass and the wipers clearing it, the hood (the engine under it is `car_engine.py`), supply
## crates in the bed, the name on the plates, and the paint (Decor's `car` and
## `cartrim` categories). The snow on the windscreen and the rear glass is simulated (`Pane`): flakes land one by one
## (more at speed), and each blade scrapes the cells it sweeps and pushes the snow ahead of it as a bank that piles up at
## the ends of its stroke, clods of it flying off over the roof. The shader (car_glass.gdshader) draws the depth map. The horn, rattles, radio, sticky door and breakdowns are car_trip.gd.

const HOOD_OPEN := 1.05          ## rad, Hood opens with +X rotation
const HOOD_TIME := 0.7
const STROKE := 1.5              ## s for one wiper stroke, up and back
const FRONT_SPAN := deg_to_rad(100.0)   ## rad the driver's blade sweeps (the front pivots turn the negative way): flat, past upright to stand along the driver's pillar
const FAR_SPAN := deg_to_rad(133.0)     ## ...and the passenger's: on over the middle, so no wedge of snow is left between the two fans
const CELL := 0.005              ## m: one cell of the snow map on the glass
const FOG_CELL := 0.012          ## m: one cell of the breath-mist map (where a mitten has wiped)
const FLAKES := 1400.0           ## flakes per m2 per second on parked glass at Snowfall.amt 1
const FLAKE := 0.07              ## depth one flake adds at its cell (half that round it); 1 is a few mm of snow
const PILE_MAX := 1.8            ## snow on the glass never gets deeper than this: what a blade pushes on top of it flies off
const START_SNOW := 0.5          ## the glass starts snowed over (it sat out in the snow): the wipers clear it as you pull away
const MELT := 0.012              ## per second the glass outside the fans melts off (the heater), plus MELT_SPD per m/s the wind blows off:
const MELT_SPD := 0.002          ## at 13 m/s the corners the blades never reach hold a lasting layer, so the fans show against it
const MELT_T := 0.8              ## s the melting takes to go once over a pane (a slice of it each frame: all at once was a 15 ms frame)
const FAN_MELT := 0.1            ## the share of that inside the fans, so snow there builds up (about 15 s to WIPE_AT at 13 m/s, 5 in a blizzard)
const WIPE_AT := 0.2             ## the wipers start when the wiped fans hold this much (the road going milky), then stop once clear
const CARRY := 10.0              ## cells a blade pushes its bank of snow before half of it has flown off
const BANK := 1.1                ## how deep the bank stands on the glass: more snow makes it wider, up to BANK_MAX cells
const BANK_MAX := 10
const CLOD := 25.0               ## snow (cells x depth) that flies off as one clod
const RIDGE := 0.45              ## pushed-up snow above this depth slumps and melts away (RIDGE_MELT per s) while driving,
const RIDGE_MELT := 0.25         ## so a stroke's ridges last some seconds and sink into the layer round them
const WET_FOR := 9.0             ## s a swept band stays wet (a streaky film, then beads drying off); the shader times it
const SCRAPE_DB := Vector2(-16.0, -11.0)   ## the wipers' scrape over clean glass and over deep snow: under the engine, never over it (Kevin, 2026-12-21)
const CLUNK_DB := -15.0
const CARGO_MAX := 2
const BAY := ["Engine*", "AirLid", "Fan", "Lead*", "BattClamp"]   ## build_clay_engine.py
const FAN := 24.0                ## rad/s at idle: faster, and the frames make it look still
const PLATE_W := 0.36            ## m of plate the name may fill
const PLATE_H := 0.07
const NAME_MAX := 10
const GLASS := preload("res://shaders/car_glass.gdshader")

var car: VehicleBody3D
var model: Node3D
var hood: Node3D
var hood_open := false
var fan_v := 0.0                 ## rad/s the engine's fan turns
var _fan: Node3D
var _bay: Array = []             ## the engine's pieces
var hood_rest := 0.0            ## rad the shut hood sits at: a wrecked nose leaves it ajar (car_dents.gd)
var glass_snow := 0.0            ## mean depth on the panes outside the wiper fans (measured, read only)
var fresh := 0.0                 ## mean depth inside the fans (measured): the wipers start above WIPE_AT
var wiping := false
var wipers_on := false           ## Q in the car: the wipers run on until Q again (else they come on by themselves at WIPE_AT)
var strokes := 0                 ## for the check
var clods_thrown := 0            ## for the check
var _clods: GPUParticles3D       ## snow off the blades, in the windscreen's own frame (x across, y out of the glass, z up it)
var _scrape: AudioStreamPlayer3D ## the blades dragging over the glass, one recording per half stroke (tools/bake_wiper_sfx.py)
var _clunk: AudioStreamPlayer3D  ## the linkage as they turn and as they park
var _phase := 0.0                ## 0..1 through a stroke
var _clock := 0.0                ## s, the wet map's clock (the shader's `now`)
var _wipers: Array = []          ## {node, rest, sign, span}
var _mats: Array[ShaderMaterial] = []
var _panes: Array[Pane] = []
const CRACKS := [preload("res://assets/car/windshield_crack_1.png"), preload("res://assets/car/windshield_crack_2.png"), preload("res://assets/car/windshield_crack_3.png")]
var _crack := ShaderMaterial.new()   ## the windshield's break, see crack()
var _stat_t := 0.0
var _slot: Node3D
var _crates: Array[Node3D] = []
var _plates: Array[Label3D] = []
var _light_t := 0.0
var _name_panel: CanvasLayer


func _ready() -> void:
	car = get_parent()
	model = car.get_node("Model")
	hood = model.find_child("Hood")
	_fan = model.find_child("Fan")
	for n in BAY:
		_bay.append_array(model.find_children(n, "MeshInstance3D"))
	_bay_shade()
	_slot = model.find_child("CargoSlot")
	var front := [["WiperL", -1.0, FRONT_SPAN], ["WiperR", -1.0, FAR_SPAN]]
	for w in front:
		var n: Node3D = model.find_child(w[0])
		if n:
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # turned every frame: smoothed, the blades trailed the snow they push
			_wipers.append({"node": n, "rest": n.basis, "sign": w[1], "span": w[2]})
	# build_car.py's numbers: the hubs on the cowl 3 cm under the glass, the rubber from-to out and how far over the arm is cranked
	_glass("Windshield", Vector2(1.28, 0.625), [Vector2(0.235, -0.03), Vector2(0.66, -0.03)], [Vector3(0.07, 0.575, 0.085), Vector3(0.12, 0.575, 0.055)], [FRONT_SPAN, FAR_SPAN], 1.0)
	_glass("RearGlass", Vector2(1.24, 0.401), [], [], [], 0.45)   # no wiper: it thaws, or you brush it
	_crack.shader = preload("res://shaders/windshield_crack.gdshader")
	_crack.render_priority = 1   # over the glass
	_crack.set_shader_parameter("snow_map", _panes[0].tex)
	_wiper_fx()
	var late := Late.new()
	late.process_priority = 900
	add_child(late)
	var h := _use(0, _hood_label, func(_p): toggle_hood())
	h.cover(car, AABB(Vector3(-1.0, 0.3, -2.1), Vector3(2.0, 0.94, 1.5)))   # the whole nose, wings and grille
	if hood:
		h.cover(car, AABB(Vector3(-0.77, 1.08, -1.86), Vector3(1.54, 0.18, 1.28)), hood)   # and the hood itself, up in the air too
	_use(1, _crate_label, func(_p): crate_use()).cover(car, AABB(Vector3(-0.98, 0.66, 0.9), Vector3(1.96, 0.75, 1.4)))
	var plates := _use(1, func(): return "" if car.driving or GameState.ui_open else "E: name", func(_p): ask_name())
	plates.cover(car, AABB(Vector3(-0.28, 0.34, 2.46), Vector3(0.56, 0.27, 0.14)))
	plates.cover(car, AABB(Vector3(-0.28, 0.34, -2.13), Vector3(0.56, 0.28, 0.16)))
	for k in ["PlateTextF", "PlateTextR"]:
		var m: Node3D = model.find_child(k)
		if m:
			_plate(m, k == "PlateTextF")
	set_plate()
	place_crates()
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
	var blades: Array            ## Vector3 each: the rubber's reach from the pivot (from, to) and how far to its side it lies, metres
	var spans: Array             ## rad each blade sweeps
	var hit: float               ## how much of the falling snow strikes it (the windscreen faces the drive)
	var at := 0.0                ## how far up their sweep the blades were last frame, 0..1
	var in_fan: PackedByteArray  ## per cell: 1 where a blade reaches
	var clods: Array = []        ## {at, vel} of the snow that flew off the blades (metres on the pane), for CarParts to throw
	var thrown := 0.0            ## the snow the blades moved since the stroke turned: how loud the scrape is
	var _melt_i := 0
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
	var _mist := 0.0   ## owed to it
	var _clear := 0    ## how many of its cells a mitten left clear, or clearer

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
		_clear = 1
		fdirty = true

	func refog(amt: float) -> void:
		_mist += amt
		if _clear == 0 or _mist < 0.015:   # misted all over, or too little to see yet
			_mist = 0.0 if _clear == 0 else _mist
			return
		_clear = 0
		for i in fog.size():
			if fog[i] < 1.0:
				fog[i] = minf(1.0, fog[i] + _mist)
				_clear += 1
		_mist = 0.0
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

	## The blades swept from k0 to k1 of their spans: scrape what they pass and push it ahead, a bank along the rubber.
	func wipe(k0: float, k1: float, now: float) -> void:
		if is_equal_approx(k0, k1):
			return
		var dir := signf(k1 - k0)
		var step := CELL * 0.8
		for n in pivots.size():
			var p: Vector2 = pivots[n]
			var lo: float = minf(k0, k1) * spans[n]
			var hi: float = maxf(k0, k1) * spans[n]
			var bl: Vector3 = blades[n]
			var tip := Vector2(bl.y, bl.z).length()
			var x := bl.x
			while x <= bl.y:
				var r := Vector2(x, bl.z).length()   # this bit of rubber's circle round the pivot, and how far round it is from the arm's angle
				var lead := atan2(bl.z, x)
				var front := (hi if dir > 0.0 else lo) + lead
				var got := 0.0
				var cells := ceili((hi - lo) * r / step)
				var arm := Vector2.from_angle(lo + lead) * r   # turned a step at a time: cos and sin at each were half the time this takes
				var turn := Vector2.from_angle((hi - lo) / cells)
				for c in cells + 1:
					var i := idx(p + arm)
					if i >= 0:
						wiped[i] = now
						got += depth[i]   # the rubber takes it all: swept glass is clean, no specks or streaks left
						depth[i] = 0.0
					arm = Vector2(arm.x * turn.x - arm.y * turn.y, arm.x * turn.y + arm.y * turn.x)
				if got > 0.0:
					# the bank rides ahead of the rubber: scraped up again next frame with what lies under it, it grows with the snow
					# it meets and loses a share per cell travelled (CARRY) that flies off. Where the stroke turns it stays, a ridge
					# along the fan's edge
					thrown += got
					var keep := got * pow(0.5, (hi - lo) * r / CELL / CARRY)
					var off := got - keep
					if x > bl.y - CELL * 3.0:   # the tip leaves a rim just past it, along the whole arc swept this frame
						var rim := maxi(1, ceili((hi - lo) * tip / CELL))
						for c in rim:
							var am := lerpf(lo, hi, (c + randf()) / rim) + lead
							var j := idx(p + Vector2(cos(am), sin(am)) * (tip + CELL * randf_range(0.8, 2.5)))
							if j >= 0 and in_fan[j] == 0:   # never on glass the other blade keeps clear
								depth[j] = minf(depth[j] + off * 0.5 / rim, PILE_MAX)
						off *= 0.5
					# lumpy: how far it reaches ahead wanders along the rubber
					var lump := 1.0 + 0.4 * sin(x * 170.0 + n * 2.0 + front * 3.0) * sin(x * 71.0 - front * 5.0)
					var wide := clampi(ceili(keep / BANK * lump), 2, BANK_MAX)
					for c in wide:
						var t := (c + 0.5) / wide
						var ah := front + dir * CELL * (c + 1.2) / r
						var j := idx(p + Vector2(cos(ah), sin(ah)) * r)
						var v := keep * 6.0 * t * (1.0 - t) / wide
						if j >= 0:
							var room := maxf(PILE_MAX - depth[j], 0.0)
							depth[j] += minf(v, room)
							v = maxf(v - room, 0.0)
						off += v
					if clods.size() < 8 and randf() < off / CLOD:
						var along := Vector2(-sin(front), cos(front)) * dir
						clods.append({"at": p + Vector2(cos(front), sin(front)) * r + along * CELL * wide, "vel": along * randf_range(0.3, 1.0)})
				x += step
		dirty = true
		wdirty = true

	## The defroster and the wind: the next `cells` cells of the pane thin out, the unwiped ones to a lasting patchy layer.
	func melt(cells: int, keep: float, keep_fan: float, slump: float) -> void:
		for c in cells:
			var v := depth[_melt_i]
			if v > 0.0:
				v *= keep_fan if in_fan[_melt_i] else keep
				depth[_melt_i] = v if v <= RIDGE else RIDGE + (v - RIDGE) * slump
			_melt_i = (_melt_i + 1) % depth.size()
		dirty = true

	func mean(cells: PackedInt32Array) -> float:
		var t := 0.0
		var n := 0
		for j in range(0, cells.size(), 7):
			t += minf(depth[cells[j]], 1.0)
			n += 1
		return t / maxf(n, 1.0)

	## Turns what changed into pictures, new ones: the render thread may still be reading the last.
	func paint() -> void:
		if dirty:
			dirty = false
			img = Image.create_from_data(res.x, res.y, false, Image.FORMAT_RF, depth.to_byte_array())
		if wdirty:
			wdirty = false
			wimg = Image.create_from_data(res.x, res.y, false, Image.FORMAT_RF, wiped.to_byte_array())
		if fdirty and fres.x > 0:
			fdirty = false
			fimg = Image.create_from_data(fres.x, fres.y, false, Image.FORMAT_RF, fog.to_byte_array())

	func upload() -> void:
		paint()
		if img:
			tex.update(img)
			img = null
		if wimg:
			wtex.update(wimg)
			wimg = null

	func upload_fog() -> void:
		paint()
		if fimg:
			ftex.update(fimg)
			fimg = null


func _glass(mesh: String, size: Vector2, pivots: Array, blades: Array, spans: Array, hit: float) -> void:   ## see Pane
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
	p.blades = blades
	p.spans = spans
	p.hit = hit
	p.depth.resize(p.res.x * p.res.y)
	p.img = Image.create_empty(p.res.x, p.res.y, false, Image.FORMAT_RF)
	p.tex = ImageTexture.create_from_image(p.img)
	p.wiped.resize(p.depth.size())
	p.wiped.fill(-1000.0)
	p.in_fan.resize(p.depth.size())
	p.wimg = Image.create_empty(p.res.x, p.res.y, false, Image.FORMAT_RF)
	p.wtex = ImageTexture.create_from_image(p.wimg)
	for y in p.res.y:   # which cells the blades reach
		for x in p.res.x:
			var c := Vector2((x + 0.5) * CELL, (1.0 - (y + 0.5) / p.res.y) * size.y)
			var in_fan := false
			for n in pivots.size():
				var d: Vector2 = c - pivots[n]
				var bl: Vector3 = blades[n]
				var out := sqrt(maxf(d.length_squared() - bl.z * bl.z, 0.0))   # how far along the rubber
				var a := wrapf(d.angle() - atan2(bl.z, out), -PI / 2.0, TAU - PI / 2.0)
				in_fan = in_fan or (out >= bl.x and out <= bl.y and a >= 0.0 and a <= spans[n])
			if in_fan:
				p.fan.append(y * p.res.x + x)
				p.in_fan[y * p.res.x + x] = 1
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
	m.set_shader_parameter("wet_for", WET_FOR)
	_panes.append(p)
	dust(START_SNOW, p)


## The snow brush at a world point: sweeps the snow off any pane it is on (the UVs span each pane's box: build_car pane_uv).
func brush_glass(at: Vector3, r: float) -> bool:
	_beside.join()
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
	_beside.join()
	var p: Pane = _panes[0]
	p.rub(Vector2(uv.x * p.size.x, uv.y * p.size.y), r, k)


## Snow over a whole pane (all of them if none is given): about `amt` deep, in drifts. The night parked, a check, a shot.
func dust(amt: float, only: Pane = null) -> void:
	_beside.join()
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
	_beside.join()
	for p in _panes:
		for i in 24:   # in frame-sized steps, so the bank rides up with the blade
			p.wipe(k * i / 24.0, k * (i + 1) / 24.0, _clock)
		p.at = 0.0
		p.clods.clear()
		p.upload()
	for w in _wipers:
		w.node.basis = w.rest * Basis(Vector3.UP, w.sign * w.span * k)
	_stats()


func _stats() -> void:
	_beside.join()
	var f := 0.0
	var g := 0.0
	for p in _panes:
		f = maxf(f, p.mean(p.fan))
		g = maxf(g, p.mean(p.rest))
	fresh = f
	glass_snow = g


func _wipe(dt: float) -> void:
	_clock += dt
	_owed += dt
	var work: bool = Paced.spare or dt >= 0.011   # the snow on the glass; the blades turn on every frame
	var gone := _owed   # s since the glass was last worked on
	if work:
		_owed = 0.0
	for m in _mats:
		m.set_shader_parameter("now", _clock)
	var spd := absf(car.forward_speed()) if car.driving else 0.0
	var snow: float = Snowfall.amt
	var strokes_now := []   # [from, to]: how far the blades went this time
	_stat_t -= dt
	if _stat_t <= 0.0:
		_stat_t = 0.2
		_stats()
	if not wiping and car.driving and (wipers_on or fresh > WIPE_AT):
		wiping = true
		_phase = 0.0
		_stroke()
	if wiping:
		var was := _phase
		_phase += dt / STROKE
		if was < 0.5 and _phase >= 0.5:   # the top falls between two frames: take the blades all the way there first
			strokes_now.append(1.0)
			_turn(true)
		if _phase >= 1.0:
			_phase = 0.0
			strokes_now.append(0.0)
			_stats()
			_turn(false)
			if car.driving and (wipers_on or fresh > WIPE_AT):
				_stroke()
			else:
				wiping = false
	var up := 0.5 - 0.5 * cos(_phase * TAU) if wiping else 0.0   # 0 at rest, 1 at the top
	for w in _wipers:
		w.node.basis = w.rest * Basis(Vector3.UP, w.sign * w.span * up)
	if work:
		strokes_now.append(up)
	if work or strokes_now:
		_spd = spd
		_beside.run(_glass_step.bind(gone if work else 0.0, snow, spd, car.driving, strokes_now, _clock, car.cockpit.mist))
	if _scrape and _scrape.playing:   # louder the more snow the blades are pushing
		var want := lerpf(SCRAPE_DB.x, SCRAPE_DB.y, clampf(_panes[0].thrown / 5000.0, 0.0, 1.0))
		_scrape.volume_db = move_toward(_scrape.volume_db, want, dt * 40.0)


## The snow on the glass and what the blades do to it: numbers only, on a thread beside the frame (0.5 ms of it). `_glass_done` shows it.
func _glass_step(gone: float, snow: float, spd: float, driving: bool, to: Array, now: float, mist: float) -> void:
	var rate := MELT_T * (MELT + MELT_SPD * spd)
	for p in _panes:
		if gone > 0.0:   # flakes landing: more on the windscreen as you drive into the snow
			var n: float = FLAKES * snow * p.size.x * p.size.y * p.hit * (1.0 + spd / 5.0) * gone
			var count := int(n) + (1 if randf() < n - int(n) else 0)
			for i in count:
				p.add(Vector2(randf() * p.size.x, randf() * p.size.y), FLAKE * randf_range(0.6, 1.4))
			if count > 0:
				p.dirty = true
			if driving:
				p.melt(mini(ceili(p.depth.size() * gone / MELT_T), p.depth.size()), exp(-rate), exp(-rate * FAN_MELT), exp(-MELT_T * RIDGE_MELT))
		for k in to:
			p.wipe(p.at, k, now)
			p.at = k
		if gone > 0.0:
			p.refog(gone / 9.0 * mist)   # a wiped streak mists over again while the air in the car is damp
		p.paint()


## Just before the frame is drawn: the glass as the thread left it.
func _glass_done() -> void:
	_beside.join()
	for p in _panes:
		p.upload()
		p.upload_fog()
	if _panes and _panes[0].clods:
		_throw(_spd)


func _exit_tree() -> void:
	_beside.stop()


func toggle_wipers() -> void:
	wipers_on = not wipers_on
	Sfx.play("dash_switch", null, 0.82, 1.05)   # the dash switch clicks


func _stroke() -> void:
	strokes += 1
	_drag()


## The blades at an end of their stroke: the linkage clunks, and from the top they drag back down.
func _turn(top: bool) -> void:
	_clunk.volume_db = CLUNK_DB - (3.0 if top else 0.0)
	_clunk.pitch_scale = randf_range(0.96, 1.04)
	_clunk.play()
	if top:
		_drag()


func _drag() -> void:
	_panes[0].thrown = 0.0
	_scrape.volume_db = SCRAPE_DB.x
	_scrape.play()


## The sounds ride on the car (a sound left where the stroke began is 10 m behind at its end), and the snow the blades throw.
func _wiper_fx() -> void:
	if _wipers.is_empty():
		return
	var w: Node3D = _wipers[0].node
	_scrape = AudioStreamPlayer3D.new()
	_clunk = AudioStreamPlayer3D.new()
	for s in [[_scrape, "wiper", 4], [_clunk, "wiper_clunk", 2]]:
		var st := AudioStreamRandomizer.new()   # never the same take twice running
		st.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		for i in s[2]:
			st.add_stream(-1, load("res://assets/sfx/baked/%s_%d.wav" % [s[1], i]))
		var p: AudioStreamPlayer3D = s[0]
		p.stream = st
		p.bus = "SFX"
		p.unit_size = 2.0   # small: a big one hits max_db at the seat, and every stroke plays as loud as the next
		add_child(p)
		p.global_position = car.to_global(Vector3(0, 1.3, -0.6))
	var bead := SphereMesh.new()
	bead.radius = 0.007
	bead.height = 0.011
	bead.radial_segments = 10
	bead.rings = 5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.95, 0.99)
	m.roughness = 1.0
	m.emission_enabled = true   # snow lets light through: from the seat they are seen against the sky
	m.emission = Color(0.5, 0.53, 0.58)
	bead.material = m
	var pm := ParticleProcessMaterial.new()
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	var fade := Curve.new()   # they break up as they go
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(0.6, 0.8))
	fade.add_point(Vector2(1, 0))
	pm.scale_curve = CurveTexture.new()
	pm.scale_curve.curve = fade
	_clods = GPUParticles3D.new()
	_clods.amount = 256
	_clods.lifetime = 0.8
	_clods.emitting = false
	_clods.local_coords = true   # they fly in the car's own frame, so none is left hanging in the road or in the cabin
	_clods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clods.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(5, 4, 6))
	_clods.process_material = pm
	_clods.draw_pass_1 = bead
	w.get_parent().add_child(_clods)
	_clods.transform = w.transform


## The clods the blades knocked off: out from the glass, then up over the roof on the wind at speed, or sliding down when parked.
func _throw(spd: float) -> void:
	if _clods == null:
		return
	var p: Pane = _panes[0]
	(_clods.process_material as ParticleProcessMaterial).gravity = Vector3(0, 0.6, clampf(spd * 0.9, 0.0, 14.0) - 3.0)
	for c in p.clods:
		var m: Vector2 = c.at - p.pivots[0]
		var v := Vector3(c.vel.x, randf_range(0.25, 0.9), c.vel.y + spd * 0.06)
		_clods.emit_particle(Transform3D(Basis.IDENTITY, Vector3(m.x, 0.0, m.y)), v, Color.WHITE, Color.WHITE,
			GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY)
	clods_thrown += p.clods.size()
	for q in _panes:
		q.clods.clear()


# --- hood -------------------------------------------------------------------------------------------------------

func _hood_label() -> String:
	if car.driving or GameState.ui_open or car.trip and car.trip.fix.on:
		return ""
	var t: String = car.trip.hood_label() if car.trip else ""
	if t != "":
		return t
	if CarBrush.in_hand():
		return CarBrush.SWEEP
	return "E: close hood" if hood_open else "E: open hood"


func toggle_hood() -> void:
	if car.trip and car.trip.hood_use():
		return
	if CarBrush.in_hand():
		return
	set_hood(not hood_open)


func set_hood(open: bool, instant := false) -> void:
	if hood == null or open == hood_open:
		return
	hood_open = open
	_bay_shade()
	if instant:
		hood.rotation.x = HOOD_OPEN if open else hood_rest
		return
	var tw := create_tween()
	tw.tween_property(hood, "rotation:x", HOOD_OPEN if open else hood_rest, HOOD_TIME * (1.0 if open else 0.6)) \
		.set_trans(Tween.TRANS_SINE if open else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	if open:
		hood_sound(true)
	else:
		tw.tween_callback(hood_sound.bind(false))


## The recorded latch and lift, or the slam as she lands.
func hood_sound(open: bool) -> void:
	var snd := AudioStreamPlayer3D.new()
	snd.stream = load("res://assets/sfx/car/" + ("hood_open.wav" if open else "hood_close.wav"))
	snd.bus = "SFX"
	snd.unit_size = 6.0
	snd.volume_db = -3.0 if open else -1.0
	snd.finished.connect(snd.queue_free)
	hood.add_child(snd)
	snd.play()


## The engine is all in the shade of a shut hood: its own shadows are only drawn while you can see them.
func _bay_shade() -> void:
	for m: MeshInstance3D in _bay:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if hood_open else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func rest_hood(a: float) -> void:
	hood_rest = a
	if hood and not hood_open:
		hood.rotation.x = a


## The windshield's break: 0 whole, 1 a stone chip, 2 a few long cracks, 3 broken (windshield_crack.gdshader).
func crack(stage: int) -> void:
	_panes[0].mat.next_pass = _crack if stage > 0 else null
	if stage > 0:
		_crack.set_shader_parameter("crack_map", CRACKS[stage - 1])


# --- supply crates in the bed ------------------------------------------------------------------------------------

func cargo() -> int:
	return int(GameState.g.get("carCargo", 0))


func _visitors() -> Node:
	return get_tree().get_first_node_in_group("visitors")


func _crate_label() -> String:
	if car.driving or GameState.ui_open:
		return ""
	var holding: bool = GameState.n.get("crate", false) == true
	if holding:
		return "E: load" if cargo() < CARGO_MAX else "No room for more crates"
	if cargo() > 0:
		var v := _visitors()
		if v and v.carrying_anything():
			return "Your hands are full"
		return "E: take crate"
	return ""


## E at the bed: a crate in your arms goes in the back, otherwise one comes out into them.
func crate_use() -> bool:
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
	place_crates()
	return true


func place_crates() -> void:
	for c in _crates:
		c.queue_free()
	_crates.clear()
	if _slot == null:
		return
	var y := 0.0
	for i in mini(cargo(), CARGO_MAX):
		var m := InnDress.bit("Item_shipcrate")
		_slot.add_child(m)
		m.position = Vector3(0, y, 0)
		m.rotation.y = 0.12 * (1 - 2 * (i % 2))   # stacked a little askew, as you'd sling them up
		y += _height(m)
		_crates.append(m)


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


## A paper panel with one line to type the car's name into (10 letters, Enter keeps it, Esc leaves it).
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
	root.theme = PixelUi.theme()
	layer.add_child(root)
	root.add_child(UiStyle.veil())
	var cc := PixelUi.on_grid(CenterContainer.new())
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var sheet := PixelUi.panel("Name the car")
	cc.add_child(sheet)
	var box := PixelUi.fit(VBoxContainer.new(), Vector2(200, 0), 6, true)
	sheet.add_child(box)
	var line := LineEdit.new()
	line.max_length = NAME_MAX
	line.text = car_name()
	line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_override("font", PixelUi.pixel_font())
	line.add_theme_font_size_override("font_size", PixelUi.theme().get_font_size("font_size", "PxBig"))
	line.add_theme_color_override("font_color", PixelUi.TEXT)
	line.add_theme_color_override("caret_color", PixelUi.TEXT)
	for s in ["normal", "focus"]:
		line.add_theme_stylebox_override(s, PixelUi.theme().get_stylebox("panel", "PxField"))
	box.add_child(line)
	var hint := KbdLine.new()
	hint.set_text("{ENTER} keep it · {ESC} never mind")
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
		get_tree().call_group("hud", "note", "The car is called %s now." % t)


# --- every frame --------------------------------------------------------------------------------------------------

var _owed := 0.0
var _beside := Beside.new()   ## the windscreen's snow
var _spd := 0.0


class Late extends Node:   ## the last thing in the frame
	func _process(_dt: float) -> void:
		(get_parent() as CarParts)._glass_done()


func _process(dt: float) -> void:
	_wipe(dt)
	fan_v = move_toward(fan_v, FAN * (1.0 + car.rpm) if car._engine_on > 0.3 else 0.0, dt * 9.0)
	if fan_v > 0.0:
		_fan.rotate_object_local(Vector3.FORWARD, fan_v * dt)
	_light_t -= dt
	if car.driving and _light_t <= 0.0 and not car.lamps.manual:   # dusk can fall on the drive (until you switch them yourself, F)
		_light_t = 1.0
		if want_lights() != car.lights_on:
			car._set_lights(want_lights())
