class_name Usable
extends Node3D
## Something the keeper can press E on: shows `label.call()` as the prompt when the player is within `radius` (an empty
## string hides it), and emits `used` on E. Same `interactables` group pattern as the car and the shop counter.
## The player picks by look ray first (1.0 "Interaction"): the Usable whose point (this node, `pick_height` above it) the
## crosshair passes within `pick_radius` of wins, so a hearth, a mug and a head can sit close together; nothing aimed
## at falls back to the nearest one in range.
## Something big (the car's hood, its tailgate) covers boxes instead (`cover`): looking anywhere on them picks it, nearest first.

signal used(player: Node3D)

## E works from further than `radius` and a wider cone than `pick_radius`, like 1.0's 2.7 m ray against whole meshes.
const REACH := 1.5
const PICK_MIN := 0.3
const PICK_GROW := 0.07 ## the cone widens by this much per metre of distance
var radius := 1.4
var label := Callable()
var pick_radius := 0.5
var pick_height := 0.0
const LOOK := 2.7        ## m, how far off a covered part can be used (1.0's ray)
const BOX_LEAD := 0.3    ## m a covered part is taken as nearer per step of priority: the plate over the door it is on
var boxes: Array = []    ## [node it rides on, AABB in that node's space]
var depth := WALL_GAP   ## m its point lies inside its own thing (a gas pump): a wall that close before it does not hide it
var priority := 0   ## aimed at, a higher one wins over a lower one: what sits in front of another's point (the sign on the door)


func _ready() -> void:
	add_to_group("interactables")


func prompt_for(p: Node3D, reach := 1.0) -> String:
	if not label.is_valid() or p.global_position.distance_to(global_position) > radius * reach:
		return ""
	return label.call()


## The point the look ray is tested against.
func pick_point() -> Vector3:
	if boxes:
		return boxes[0][0].global_transform * (boxes[0][1] as AABB).get_center()
	return global_position + Vector3.UP * pick_height


## True for a job you hold the button for: a click begins it on the press. Everything else is used as the button comes up.
var hold := false
func takes_press() -> bool:
	return hold or label.is_valid() and String(label.call()).begins_with("Hold ")


## E or the left mouse button is down: every job you hold a button for asks this, so both always work.
static func held() -> bool:
	return Input.is_action_pressed("interact") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## The same for the tool in your hands (shovel, snow brush). E counts only if it was not pressed to use something (player.gd `e_tool`).
static func tool_held(tree: SceneTree) -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	var p := tree.get_first_node_in_group("player")
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or p != null and p.get("e_tool") == true and Input.is_action_pressed("interact")


## What you do with a tool or your hands, by a prompt's first word: these show the left mouse button. So does every "Hold E:".
const WORK := ["add", "boil", "break", "cast", "chip", "chop", "cook", "crack", "cut", "dig", "grind", "ice", "knead", "load", "make", "pick", "place", "pour", "put", "rev", "scrub", "stack", "stir", "take", "throw"]

## The key cap a prompt shows (Christian, 2027-01-01): the left button for work and for whatever you pick up or put somewhere, the key for the rest. Both always work;
## `click` false is the driver's seat, where the left button does something else.
static func cap(text: String, click := true) -> String:
	var say := text.trim_prefix("Hold ")
	var work := say != text or say.substr(3).get_slice(" ", 0).to_lower() in WORK
	return "LMB" if click and work and say[0] == "E" else say[0]


func interact(p: Node3D) -> void:
	used.emit(p)


## Adds a part: `box` is in `frame`'s space as things stand now, and from then on it moves with `on` (a hinge).
func cover(frame: Node3D, box: AABB, on: Node3D = null) -> void:
	on = on if on else frame
	boxes.append([on, on.global_transform.affine_inverse() * frame.global_transform * box])


## Metres along the look ray to the nearest covered part, INF if it meets none within LOOK. One you stand inside of doesn't count.
func box_hit(from: Vector3, fwd: Vector3) -> float:
	var best := INF
	for b in boxes:
		var inv: Transform3D = b[0].global_transform.affine_inverse()
		var o := inv * from
		if b[1].has_point(o):
			continue
		var at = b[1].intersects_ray(o, inv.basis * fwd)
		if at != null:
			best = minf(best, o.distance_to(at))
	return best if best <= LOOK else INF


## The covered part under the crosshair that has something to offer: [Usable or null, its prompt, metres along the ray].
static func under(tree: SceneTree, p: Node3D, from: Vector3, fwd: Vector3, among := []) -> Array:
	var out := [null, "", INF]
	var best := INF
	for n in among if among else tree.get_nodes_in_group("interactables"):
		if not is_instance_valid(n) or not n is Usable or n.boxes.is_empty():
			continue
		var along: float = n.box_hit(from, fwd)
		if along - BOX_LEAD * n.priority >= best:
			continue
		var t: String = n.prompt_for(p, REACH)
		if t != "" and sees(p, from, from + fwd * along, n.depth):
			best = along - BOX_LEAD * n.priority
			out = [n, t, along]
	return out


const WALL_GAP := 0.3    ## m, the usual `depth`: a counter, a stove
const PANE_GAP := 0.13   ## the same for a window: only the frost on it can be reached, not the plant on its sill

## Is `to` in plain sight of `from`, with no wall, floor, shut door or window between? Only big hollow meshes (StaticCollision's
## trimeshes) and the inn's door and panes hide things: a jar sits inside its shelf's hull, a mug inside the table's.
static func sees(p: Node3D, from: Vector3, to: Vector3, gap := WALL_GAP) -> bool:
	var wall := wall_before(p, from, to)
	return wall[0] <= (PANE_GAP if wall[1] and wall[1].has_meta("pane") else gap)


## [m from the first wall in the way to `to`, that wall], [0, null] when nothing is.
static func wall_before(p: Node3D, from: Vector3, to: Vector3) -> Array:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | Fire.DOOR_BLOCK)
	var skip: Array[RID] = []
	if p is CollisionObject3D:
		skip.append(p.get_rid())
	for i in 12:
		q.exclude = skip
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		var kind := PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(hit.rid, hit.shape))
		if (hit.collider as CollisionObject3D).collision_layer & Fire.DOOR_BLOCK or kind == PhysicsServer3D.SHAPE_CONCAVE_POLYGON or kind == PhysicsServer3D.SHAPE_HEIGHTMAP:
			return [hit.position.distance_to(to), hit.collider]
		skip.append(hit.rid)
	return [0.0, null]


## How far off the look ray the point may be and still count, at `along` metres from the eye.
func pick_reach(along: float) -> float:
	return maxf(pick_radius, PICK_MIN) * 1.3 + along * PICK_GROW
