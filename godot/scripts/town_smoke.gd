class_name TownSmoke
extends Node3D
## Smoke from Maplewood Falls' chimneys (2.0, Kevin 2026-12-23; docs/superpowers/specs/2026-12-23-town-smoke-birds-gusts-design.md):
## inn's storybook puffs (ChimneySmoke, leaning with the wind), as much as the people under them make. A house has a good fire
## while someone is up in it, a bigger one at breakfast and supper, and a thin wisp off the banked fire while they sleep or are out
## (with the keeper in town most of them are out walking); a shop's goes with its opening hours. town.gd adds it as `Smoke`, in town space.

const POT := 0.25      ## the clay pot over the brickwork (build_houses.py)
## house key -> its chimney: x, how far back from the front wall, the brickwork's top (`chim` in blender/town_houses.py)
const HOUSES := {
	"house01": Vector3(2.45, 6.48, -4.34), "house02": Vector3(3.20, 6.11, -4.34), "house03": Vector3(-2.45, 9.25, -3.72),
	"house04": Vector3(-3.20, 6.45, -3.72), "house06": Vector3(-2.45, 8.57, -3.72), "house08": Vector3(-1.65, 6.68, -4.34),
	"house09": Vector3(2.45, 8.89, -3.72), "house12": Vector3(1.76, 9.25, -4.34), "house14": Vector3(-2.95, 8.74, -4.03),
	"house15": Vector3(-2.45, 6.48, -4.34), "mill": Vector3(-1.54, 9.49, -4.96),
}
## shop node -> its chimneys, in its own space (measured on the clay models)
const SHOPS := {
	"Bakery": [Vector3(0.0, 5.65, -6.45)], "Cafe": [Vector3(2.55, 5.2, -7.0)], "Grocery": [Vector3(2.8, 5.3, -7.2)],
	"Hardware": [Vector3(1.5, 5.45, -3.25)], "Records": [Vector3(1.5, 5.45, -3.25)], "Post": [Vector3(2.85, 6.1, -2.65)],
	"Gas": [Vector3(-2.3, 9.45, -5.1)], "Library": [Vector3(4.6, 8.6, -7.02)], "TownHall": [Vector3(-4.2, 12.2, -8.8), Vector3(4.2, 12.2, -8.8)],
	"Church": [Vector3(4.4, 9.0, -18.4)],
}
const FAR := 90.0      ## m: past this half the puffs do

var pots: Array = []   ## {key, kind ("home", "mill" or a shop's), p (ChimneySmoke), k (how much smoke now, 0..1)}
var _t := 0.0


func _ready() -> void:
	name = "Smoke"
	var town := get_parent()
	for b in town.layout.get("buildings", []):
		if HOUSES.has(b.key):
			var basis := Basis(Vector3.UP, float(b.yaw))
			var front := Vector3(float(b.x), TownHome.HOUSE_Y, float(b.z)) + basis.z * float(b.d) / 2.0
			_pot(String(b.key), "mill" if b.key == "mill" else "home", front + basis * (HOUSES[b.key] + Vector3.UP * POT), 0.8)
	for k in SHOPS:
		var shop := town.get_node(k) as Node3D
		for at in SHOPS[k]:
			_pot(k, String(shop.get("kind")) if shop.get("kind") != null else "gas", shop.transform * at, 0.8)


func _pot(key: String, kind: String, at: Vector3, size: float) -> void:
	var p := ChimneySmoke.make_puffs(6.5, 4.5, 0.8, size, 0.75)
	p.windy = true
	p.position = at
	Fx.vapor_mat(p).set_shader_parameter("warmth", 0.2)
	add_child(p)
	pots.append({"key": key, "kind": kind, "p": p, "k": -1.0})


## Breakfast and supper, in sky hours.
static func meal(h: float) -> bool:
	return h >= 5.5 and h < 8.5 or h >= 17.5 and h < 20.0


## How much smoke, 0 to 1. `home`: who is in (TownLife.at_home's list), for a house.
static func level(kind: String, h: float, home: Array = []) -> float:
	match kind:
		"home":
			if home.all(func(p): return p.asleep):   # or nobody in
				return 0.25
			return 1.0 if meal(h) else 0.6
		"mill":
			return 0.6 if h >= 7.0 and h < 18.0 else 0.0
		"bakery":   # the bread goes in early
			return 1.0 if h >= 5.0 and h < 11.0 else (0.5 if TownPlaces.is_open(kind, h) else 0.0)
		"diner", "cafe":
			return (1.0 if meal(h) else 0.6) if TownPlaces.is_open(kind, h) else 0.0
	return 0.5 if TownPlaces.is_open(kind, h) else 0.0


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.5
	var life := get_parent().get_node_or_null("Life") as TownLife
	var cam := get_viewport().get_camera_3d()
	var h := NightClock.sky_hour()
	for c in pots:
		var want := level(c.kind, h, life.homes._at.get("home_" + c.key, []) if life and c.kind == "home" else [])
		c.k = want if c.k < 0.0 else move_toward(c.k, want, 0.03)   # a fire takes its time to catch and to die down
		var p: ChimneySmoke = c.p
		var far := cam != null and cam.global_position.distance_to(p.global_position) > FAR
		p.emitting = c.k > 0.02
		p.amount_ratio = maxf(0.05, c.k * (0.5 if far else 1.0))


## --inn --check (--only air): smoke goes with the people, and every pot stands on its chimney.
func check() -> String:
	var up := [{"key": "a", "asleep": false}, {"key": "b", "asleep": true}]
	var bed := [{"key": "b", "asleep": true}]
	if level("home", 12.0) <= 0.0 or not level("home", 26.0, bed) < level("home", 12.0, up) or not level("home", 12.0, up) < level("home", 18.5, up):
		return "smoke: a banked fire, a waking house and supper should smoke more and more"
	if level("records", 25.0) != 0.0 or level("records", 12.0) <= 0.0 or level("bakery", 6.0) <= level("bakery", 15.0):
		return "smoke: a shop's chimney does not keep its hours"
	if pots.size() != HOUSES.size() + SHOPS.size() + 1:
		return "smoke: %d chimneys, wanted %d" % [pots.size(), HOUSES.size() + SHOPS.size() + 1]
	for c in pots:
		c.k = -1.0
	_t = 0.0
	_process(0.1)
	var life := get_parent().get_node("Life") as TownLife
	for c in pots:
		if c.kind == "home" and (not c.p.emitting or not is_equal_approx(c.k, level("home", NightClock.sky_hour(), life.homes._at.get("home_" + c.key, [])))):
			return "smoke: %s does not smoke by who is home" % c.key
	return ""
