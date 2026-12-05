class_name KeeperPrints
extends Node
## The keeper's own boot prints in the yard snow (1.0 `footprint()`): one print per stride, left and right foot alternating,
## pointing the way you are walking (not where you look). They share NpcPrints' MultiMesh machinery (the "boot" kind: dent,
## chunky rim, fade as snow fills them in, none on bare boards or stones). Add anywhere; it finds the player and NpcPrints.

const STRIDE := 0.78      ## metres between prints (1.0 steps every 1.25 s of walking at ~2.4 m/s about)

var prints: NpcPrints
var player: Node3D
var _last := Vector3.INF
var _acc := 0.0
var _side := 1.0
var _yaw := 0.0
var placed := 0           ## for the check


func _physics_process(_dt: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	if prints == null or not is_instance_valid(prints):
		prints = get_tree().root.find_child("NpcPrints", true, false) as NpcPrints
	if player == null or prints == null:
		return
	for c in get_tree().get_nodes_in_group("player_car"):
		if c.driving:   # the keeper rides along with the wagon: no boots in the snow
			_last = Vector3.INF
			return
	var p := player.global_position
	if _last == Vector3.INF:
		_last = p
		return
	var d := Vector2(p.x - _last.x, p.z - _last.z)
	_last = p
	if d.length() > 2.0 or (player.has_method("is_on_floor") and not player.is_on_floor()):
		return   # a teleport or a jump
	if d.length() > 0.001:
		_yaw = atan2(-d.x, -d.y)
	_acc += d.length()
	if _acc < STRIDE:
		return
	_acc = 0.0
	_side = -_side
	var x := p.x + cos(_yaw) * 0.1 * _side
	var z := p.z - sin(_yaw) * 0.1 * _side
	if prints.print_at("boot", x, z, _yaw, _side):
		placed += 1
