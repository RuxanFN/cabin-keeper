extends "res://scripts/static_collision.gd"
## A shop: its door swings for anyone close, and E at the counter opens the shop panel. The general store is the street's
## (main.tscn); Maplewood Falls has a grocery (pantry stock), a hardware store (the upgrade board), a record shop, a library and the
## post office (a supply crate by mail: Hob brings it up to the inn, as the upgrade board's Supplies row does).

const ITEMS := [
	{"id": "firewood", "name": "Firewood bundle", "price": 5},
	{"id": "cocoa", "name": "Tin of cocoa", "price": 8},
	{"id": "record", "name": "Record: Winter Lofi", "price": 15},
]
## hud._buy: "stock" adds pantry baskets (g.stock), "gift" sets g.gifts[...] (the record player plays once you own records)
const STOCK := {
	"grocery": [
		{"id": "basket", "name": "Pantry basket", "price": 6, "stock": 1},
		{"id": "crate", "name": "Crate of groceries", "price": 25, "stock": 5},
		{"id": "cocoa", "name": "Tin of cocoa", "price": 8},
	],
	"diner": [   # a coffee you drink at the counter (hud._buy); pies to go fill the pantry like the grocery's baskets
		{"id": "coffee", "name": "Cup of coffee", "price": 1, "drink": "coffee"},
		{"id": "pie", "name": "A pie to go", "price": 7, "stock": 1},
		{"id": "pies", "name": "Box of three pies", "price": 18, "stock": 3},
	],
	"cafe": [   # the coffee shop: cups drunk at the counter, pastries to go fill the pantry
		{"id": "coffee", "name": "Cup of coffee", "price": 2, "drink": "coffee", "line": "Strong and hot. Just what the cold called for."},
		{"id": "cappuccino", "name": "Cappuccino", "price": 3, "drink": "cappuccino", "line": "Warm foam on a snowy day. Lovely."},
		{"id": "pastries", "name": "Box of pastries", "price": 8, "stock": 1},
	],
	"bakery": [   # a roll eaten warm at the counter (hud._buy's "drink" path); bread and cookies to go fill the pantry
		{"id": "roll", "name": "Cinnamon roll", "price": 2, "drink": "roll", "line": "Still warm from the oven. Worth the drive."},
		{"id": "loaf", "name": "Loaf of bread", "price": 4, "stock": 1},
		{"id": "cookies", "name": "Box of cookies", "price": 9, "stock": 2},
	],
	"gas": [   # Hollis Oil & Gas's counter (gas_station.gd): a coffee or a slush drunk on the spot, snacks to go fill the pantry
		{"id": "coffee", "name": "Cup of gas station coffee", "price": 1, "drink": "coffee", "line": "Burnt, bitter and hot. Exactly right on a cold road."},
		{"id": "slush", "name": "Cherry slush", "price": 1, "drink": "slush", "line": "Brain freeze in a snowstorm. Worth it."},
		{"id": "snacks", "name": "Bag of road snacks", "price": 4, "stock": 1},
	],
	"icecream": [   # The Scoop on Shore Lane: a cone or a sundae eaten at the counter, a pint to go fills the pantry
		{"id": "cone", "name": "Soft-serve cone", "price": 2, "drink": "cone", "line": "Ice cream in a snowstorm. No regrets."},
		{"id": "sundae", "name": "Hot fudge sundae", "price": 4, "drink": "sundae", "line": "Hot fudge, cold hands. Perfect."},
		{"id": "shake", "name": "Maple milkshake", "price": 3, "drink": "shake", "line": "Thick enough to stand a spoon in. Tastes like the trees out front."},
		{"id": "pint", "name": "Pint to take home", "price": 5, "stock": 1},
	],
	"records": [
		{"id": "records", "name": "Records for the player", "price": 30, "gift": "record"},
	],
	"library": [   # free: read on the spot (hud._buy's "drink" path), the keeper says a line
		{"id": "read", "name": "Read a chapter by the window", "price": 0, "drink": "read", "line": "A chapter of an old mountain mystery. The snow can wait."},
		{"id": "maps", "name": "Look through the old maps", "price": 0, "drink": "maps", "line": "Maps older than the mountain. Well. Nearly."},
	],
}

## Dressing meshes nobody walks into (static_collision.gd build() skips names starting with these): their hulls slowed the
## town's streaming enough that the check's car reached the bay before the town (and its ground) was there.
const NO_COLLIDE := ["Nails", "Bolts", "CartonTape", "CartonPrint", "CartonLabels", "Sleeves", "CoverArt", "Posters", "PegHoles",
	"CandySticks", "PoShelfLabels", "PoShelfStamps", "PoParcelLabel", "PoShelfTwine", "PoParcelTwine", "PoNotes", "PoPins", "PoSortedMail",
	"CanLabels", "ToolHandles", "ToolSteel", "ToolGrips", "ToolLevel", "WallDisc", "GenreText", "SectionText", "PriceText", "CashierText"]

@export var title := "General Store"
@export var kind := ""   ## "" (ITEMS), "grocery", "diner", "cafe", "bakery", "library", "icecream" or "records" (STOCK), "hardware" (the upgrade board), "post" (a crate)
@export var counter := Vector3(1.4, 0, -2.6)   ## where you stand to buy, in the shop's own space


func _ready() -> void:
	add_to_group("interactables")
	add_child(DoorSwing.new($Model.find_children("ShopDoor*", "", true, false)[0]))   # Blender names the copies ShopDoor.001...
	for mi in $Model.find_children("*", "MeshInstance3D", true, false):   # real windows: you see the street from inside and in from out
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m and m.resource_name.begins_with("ClearGlass"):
				var g := m.duplicate() as BaseMaterial3D
				g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				g.albedo_color.a = 0.14
				g.roughness = 0.05
				g.metallic_specular = 0.9
				mi.set_surface_override_material(i, g)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	super()


func prompt_for(player: Node3D) -> String:
	if player.global_position.distance_to(to_global(counter)) >= 1.4:
		return ""
	if kind == "hardware":
		return "E: look at the upgrades" if _board() else ""
	if kind == "post":
		return "E: order a supply crate by mail (%d coins)" % Visitors.CRATE_COST if _visitors() else ""
	if kind == "diner" or kind == "cafe" or kind == "bakery" or kind == "icecream":
		return "E: order at the counter"
	if kind == "library":
		return "E: ask at the desk"
	return "E: browse the shelves"


func interact(_player: Node3D) -> void:
	if kind == "hardware":
		var b := _board()
		if b:
			b.open()
		return
	if kind == "post":
		var v := _visitors()
		if v and not v.buy_crate():
			v.note("The porch can't take another crate yet." if v.crates_owed() >= Visitors.CRATE_MAX else "Not enough coins for a crate.")
		return
	get_tree().call_group("hud", "open_shop", title, STOCK.get(kind, ITEMS))


func _visitors() -> Visitors:
	return get_tree().get_first_node_in_group("visitors") as Visitors


## The mountain inn's upgrade board (mountain_inn.gd); the town is a zone of that scene.
func _board() -> UpgradeBoard:
	for n in get_tree().current_scene.get_children():
		if n is UpgradeBoard:
			return n
	return null
