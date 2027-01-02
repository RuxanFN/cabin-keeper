class_name CatCase
extends CatAway
## Night 10's scene (Christian, 2027-01-02): everybody has eaten, and Biscuit sits before the bookcase on the front wall and meows at it. She puts a paw to it, a book tips out,
## and the floor opens beside her. LostCat starts it; from then on you can pull the book yourself (Cellar). The trapdoor is shut again before you are back.

const TURNS := [0.0, 4.6, 9.2, 15.6]
const TO_CASE := [Vector3(0.55, 0, 0.75), Vector3(0.0, 0, 1.35), Vector3(-0.5, 0, 1.85), Vector3(-0.60, 0, 2.38)]
const ASIDE := [Vector3(-0.35, 0, 2.34), Vector3(0.1, 0, 2.32), Vector3(0.50, 0, 2.15), Vector3(0.56, 0, 1.86)]   ## off the trapdoor, and round to look in
const BOOK := Vector3(-0.62, 1.5, 2.63)
const GIVES := 2.6       ## s into the second picture: the book tips
const DROPS := 2.2       ## s into the third: the catch lets go

var cell: Cellar


func _cuts() -> Array:
	return TURNS


func _pictures() -> Array:
	return [_to_case, _at_case, _opens]


func _light() -> void:
	_fill.light_color = Color("ffc890")
	_fill.light_energy = [0.35, 0.45, 0.25][_shot] * NightSky.I2E


func _begin() -> void:
	cell = Cellar.inst
	cell._dig()
	super()


func _give_back() -> void:
	if _cam == null:
		return
	if is_instance_valid(cell):
		cell.hinge.rotation.x = 0.0
		cell.hinge.position.y = 0.0
		cell._book.rotation.x = 0.0
		cell._books.position = Vector3.ZERO
		cell._glow.light_energy = 0.0
		cell._show_room(false)
	super()


func _cut(k: int) -> void:
	_shot = k
	_d = 0.0
	_y = NAN
	match k:
		0:
			_way = _curve(TO_CASE)
			c.pose = "stand"
			c.rig.p = CatRig.POSES.stand.duplicate()
			_walk(0.0, 0.0)
		1:
			c.speed = 0.0
			c.pose = "sit"
			_place(TO_CASE[-1], _toward_case())
		2:
			_way = _curve(ASIDE)
			c.pose = "stand"
			c.act = ""
			_walk(0.0, 0.0)


func _toward_case() -> float:
	return -PI / 2.0


func _to_case(s: float, dt: float) -> void:
	var left := _way.get_baked_length() - 0.16 - _d
	if left > 0.03:
		_walk(dt, minf(0.95, left * 3.0 + 0.1))
	else:
		c.speed = 0.0
		c.face = lerp_angle(c.face, _toward_case(), 1.0 - exp(-dt * 6.0))
		c.rotation.y = c.face
		c.pose = "sit"
		c.look_to = BOOK
	if _at(0, s, 3.5):
		c.meow("meow")
	var e := smoothstep(0.0, 4.6, s)
	_look(Vector3(1.05, 0.95, -0.15).lerp(Vector3(0.75, 0.85, 0.15), e), Vector3(-0.35, 0.62, 2.3), 50.0)


func _at_case(s: float, _dt: float) -> void:
	c.look_to = BOOK if s < 3.4 else Vector3(-0.6, 0.0, 1.8)
	if _at(1, s, 0.5):
		c.meow("long")
	if _at(2, s, 1.7):
		c.pose = "stand"
		c.act = "bat"
		c.act_t = 0.0
		c.act_d = 1.1
	if _at(3, s, GIVES):
		Sfx.play("book_tip", cell.to_global(BOOK))
		c.act = ""
	if _at(4, s, GIVES + 0.55):
		Sfx.play("secret_gears", cell.to_global(BOOK))
		cell._puff(0, 3)
		c.rig.twitch(0, true)
	cell._book.rotation.x = 0.62 * smoothstep(GIVES, GIVES + 0.5, s)
	_works(smoothstep(GIVES + 0.5, GIVES + 0.6, s))
	var up := smoothstep(GIVES - 0.5, GIVES + 0.2, s)   # from her up to the book
	_look(Vector3(0.50, 0.55, 1.20).lerp(Vector3(0.12, 1.25, 1.45), up), Vector3(-0.58, 0.55, 2.62).lerp(BOOK, up), 54.0)


## The works in the case run, and the books on it tremble.
func _works(k: float) -> void:
	cell._books.position = Vector3(sin(t * 71.0), absf(sin(t * 53.0)), 0) * 0.0016 * k


func _opens(s: float, dt: float) -> void:
	cell._book.rotation.x = 0.62
	_works(1.0 - smoothstep(DROPS - 0.1, DROPS, s))
	var left := _way.get_baked_length() - 0.16 - _d
	if left > 0.03:
		_walk(dt, minf(1.2, left * 3.0 + 0.1))
	else:
		c.speed = 0.0
		c.face = lerp_angle(c.face, _toward(_cam.position) if s > 5.0 else PI, 1.0 - exp(-dt * 6.0))   # into the hole, then to you
		c.rotation.y = c.face
		c.pose = "crouch" if s > DROPS + 1.0 and s < 4.7 else "sit"
	c.look_to = Vector3(-0.7, -1.0, 1.7) if s > 1.2 and s < 4.8 else lc.inn.to_local(_cam.global_position) if s >= 4.8 else null
	var over := cell.to_global(Vector3(Cellar.HOLE.get_center().x, 0.1, Cellar.HOLE.get_center().y))
	if _at(5, s, 0.9):
		Sfx.play("secret_gears", over)
		cell._puff(2, 2)
	if _at(6, s, DROPS):
		cell._show_room(true)
		Sfx.play("hatch_drop", over)
		cell._puff(0, 6)
	if _at(7, s, DROPS + 0.42):
		Sfx.play("hatch_open", over)
	if _at(8, s, 5.1):
		c.meow("meow")
	var a := smoothstep(DROPS + 0.45, DROPS + 1.95, s)
	cell.hinge.rotation.x = Cellar.OPEN * a
	cell.hinge.position.y = -Cellar.DROP * smoothstep(DROPS, DROPS + 0.09, s) * (1.0 - smoothstep(0.0, 0.25, a))
	cell._glow.light_energy = 2.4 * smoothstep(0.02, 0.6, a)
	_look(Vector3(0.95, 1.30, 0.20).lerp(Vector3(0.75, 1.45, 0.35), smoothstep(0.0, 6.0, s)), Vector3(-0.42, 0.15, 1.95), 52.0)
