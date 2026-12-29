class_name LakePond
extends Pond
## Fishing anywhere on the valley's lake, off the pier, the quay, the shore or the launch: the same Fishing as Ada's pond (fishing.gd),
## which works round `Pond.HOLE`. This is a Pond with none of its ice, dock or pail: a bare node that moves so that HOLE lies on the open
## water you are looking at, and holds still while your line is out. Its rings go on the lake (lake.gd); a catch goes in the inn's pail.
## Up the southern arm the water is deep and the rare ones bite (`luck`).

const NEAR := 1.7      ## m off you the bobber can lie, nearest and furthest (Fishing drops the line past 3.5)
const FAR := 3.1
const DEEP := Vector2(30.0, 58.0)   ## m from the lake's middle: where the deep water starts, and where it is deepest

var village: FishingVillage
var aimed := false     ## there is open water where you look
var _look := 0.0


func _init(v: FishingVillage) -> void:
	village = v
	name = "LakePond"


func _ready() -> void:   # none of Pond's own: no super()
	position.y = -1000.0   # nowhere till _aim lays it on the lake: at zero its HOLE is Ada's, and its Fishing undid the rod's pose there
	fishing = Fishing.new(self)
	add_child(fishing)


func _process(dt: float) -> void:
	_look -= dt
	if fishing.on and Lake.inst:   # the bobber rides the waves
		position.y = Lake.inst.height(position.x + fishing.at.x, position.z + fishing.at.z)
	if fishing.busy() or _look > 0.0:   # nor while the line winds in or the catch hangs on it
		return
	_look = 0.08
	var p := get_tree().get_first_node_in_group("player") as Node3D
	aimed = p != null and _aim(p)


func is_open() -> bool:
	return true


func ring(x: float, z: float, amp := 1.0) -> void:
	var at := transform * Vector3(x, 0, z)
	if Lake.inst:
		Lake.inst.ring(at.x, at.z, amp)


func sync_pail() -> void:   # the pail stands in the inn's pantry
	GameState.n["fishStock"] = Pond.bag().size()
	get_tree().call_group("pond", "sync_pail")


func luck() -> float:
	var at := transform * Vector3(HOLE.x, 0, HOLE.y) - LakeSink.road_valley()
	return smoothstep(DEEP.x, DEEP.y, Vector2(at.x, at.z).length())


func no_rod() -> String:
	return "Your rod is in the car's trunk." if CarTrunk.away("rod") else "You'll need a rod. The bait shop lends them for free."


## Lay HOLE on the water ahead of the keeper. False where there is none: too far off, ice, planks or a hull in the way.
func _aim(p: Node3D) -> bool:
	var lake := Lake.inst
	var zone := village.global_transform.affine_inverse()
	var me := zone * p.global_position
	if lake == null or me.y > Lake.Y + 1.6 or lake.shore(me) < -4.0 or (village.boat.aboard and not village.boat.still()):
		return false
	var cam: Camera3D = p.cam
	var d := zone.basis * -cam.global_basis.z
	if d.y > -0.05:
		return false
	var flat := Vector3(d.x, 0, d.z)
	var hit := (me.y + cam.position.y - Lake.Y) / -d.y * flat.length()
	flat = flat.normalized()
	var r := clampf(hit, NEAR, FAR)
	while r <= FAR + 0.01:
		var at := Vector3(me.x, Lake.Y, me.z) + flat * r
		if _clear(lake, at) and _clear(lake, at + flat * 0.6) and _clear(lake, at - flat * 0.6):
			position = at - Vector3(HOLE.x, 0, HOLE.y)
			return true
		r += 0.3
	return false


func _clear(lake: Lake, at: Vector3) -> bool:
	if lake.open(at) < 0.3 or village.boat.covers(at):
		return false
	var from := village.global_transform * (at + Vector3.UP * 1.5)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.35, 1)).is_empty()
