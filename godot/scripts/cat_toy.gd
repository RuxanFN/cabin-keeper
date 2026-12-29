class_name CatToy
extends Node3D
## Biscuit's knitted mouse, on the mantel from the first night. E on it on the mantel (StoryProps) tosses it across the room, and Cat.chase
## takes it from there: she stalks, pounces, bats it about and may bring it back. E on it on the floor tosses it again. It is
## back on the mantel each night (Cat.place_cat); where it lies is not saved. A child of Cat, moved in the inn's space.

const SIZE := 1.3        ## as on the mantel

var cat: Cat
var st := "home"         ## home (on the mantel), fly, floor, mouth
var at := Vector3.ZERO   ## inn space
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _t := 0.0
var _air := .5
var _arc := .5
var _by_you := false
var _usable: Usable


func _init(c: Cat) -> void:
	cat = c
	name = "CatToy"


func _ready() -> void:
	top_level = true
	add_to_group("cat_toy")
	var m := Hands.clone_item("Keep_mouse", true)
	if m:
		m.scale = Vector3.ONE * SIZE
		add_child(m)
	_usable = Usable.new()
	_usable.radius = 1.7
	_usable.pick_radius = .3
	_usable.label = func(): return "E: toss the mouse" if st == "floor" and cat.play == 0 and not cat.aloft() and not GameState.ui_open else ""
	_usable.used.connect(func(_p): toss())
	add_child(_usable)
	home()


func home() -> void:
	st = "home"
	_show()


func _show() -> void:
	visible = st != "home"
	for m in get_tree().get_nodes_in_group("mantel_mouse"):
		m.visible = st == "home"


## Over the room from your hand: the way you face if there is floor there, else the nearest way round that has some.
func toss() -> void:
	var pl := cat.player_local()
	var ry := cat._player().rotation.y
	var best = null
	var far := 0.0
	for turn in [0.0, .6, -.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6, PI]:
		var p = _reach(Vector3(pl.x, 0, pl.z), Vector3(-sin(ry + turn), 0, -cos(ry + turn)), 2.6)
		if p != null and Vector2(p.x - pl.x, p.z - pl.z).length() > far + .3:
			best = p
			far = Vector2(p.x - pl.x, p.z - pl.z).length()
		if far > 1.6:
			break
	if best == null:
		best = cat.spot_near(pl.x, pl.z)
	if best == null:
		return
	_by_you = true
	_fly(Vector3(pl.x, 1.2, pl.z) if st == "home" else at + Vector3(0, .5, 0), best, .35, .6)


## The furthest open floor from `a` along `dir`, up to `most` metres and in a clear line. Null when there is none.
func _reach(a: Vector3, dir: Vector3, most: float) -> Variant:
	var d := most
	while d >= .5:
		var p := a + dir * d
		if cat.is_free(p.x, p.z, .25) and cat.line_clear(a, p):
			return p
		d -= .2
	return null


## Batted by her paw: off it skids, away from her.
func knock(dir: float) -> bool:
	for turn in [cat._rng.randf_range(-.7, .7), 1.2, -1.2, 2.2, -2.2]:
		var p = _reach(at, Vector3(cos(dir + turn), 0, -sin(dir + turn)), cat._rng.randf_range(.8, 1.4))
		if p != null:
			_by_you = false
			_fly(at, p, .07, .4)
			return true
	return false


func _fly(a: Vector3, b: Vector3, arc: float, air: float) -> void:
	_from = a
	_to = b
	_arc = arc
	_air = air
	_t = 0.0
	st = "fly"
	at = a
	if not _by_you:
		Sfx.play("toy_squeak", _world(a), 1.0, 1.0, "SFX", 2.5)
	_show()


func _world(p: Vector3) -> Vector3:
	return (cat.get_parent() as Node3D).to_global(p)


func drop(p: Vector3) -> void:
	at = Vector3(p.x, 0, p.z)
	rotation.z = 0.0
	st = "floor"


func update(dt: float) -> void:
	if st == "home":
		return
	var inn := cat.get_parent() as Node3D
	if st == "mouth":
		if not cat.dyn.get("fetch", false):   # she was called away: she lets go of it where she is
			drop(cat.position)
		else:
			global_transform = cat.rig.head.global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(.14, -.045, 0))   # crosswise in her teeth
			return
	if st == "fly":
		_t = minf(1.0, _t + dt / _air)
		at = _from.lerp(_to, _t) + Vector3(0, sin(_t * PI) * _arc, 0)
		rotation = Vector3(0, rotation.y + dt * 9.0, 0)
		if _t >= 1.0:
			drop(_to)
			Sfx.play("toy_toss", _world(_to), 1.0, 1.0, "SFX", 2.5)
			cat.chase(_by_you)
	global_position = inn.to_global(at)
