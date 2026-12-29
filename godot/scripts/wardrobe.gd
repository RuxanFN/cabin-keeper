class_name Wardrobe
## What the keeper wears (2.0): a coat, a hat and mittens, each in any of the dyes, picked at the peg rail (ui/wardrobe_screen.gd) for
## a few coins once each. `g.wear` {coat, hat, wool, mitts} holds what is on ("" is what the keeper came in: wool is the hat's dye),
## `g.wardrobe` what has been paid for ("coat:plum"). Another hat is another build of the keeper's model (tools/tripo/conv.sh
## grandson_muffs --sculpt). A dye goes over the body's own texture: <model>_dye_<part>.png (tools/tripo/dye_masks.py) says where
## that part is and how its cloth is shaded. The first-person sleeves and mittens (Hands) take the same dyes.

const DYES := {"red": ["Barn red", 0x9E3A2E], "green": ["Pine green", 0x3E6B4A], "blue": ["Midnight blue", 0x35507F], "gold": ["Mustard", 0xC28A2C],
	"plum": ["Plum", 0x74406A], "frost": ["Frost blue", 0x7FA6C0], "oat": ["Oatmeal", 0xD6C6A4], "coal": ["Charcoal", 0x46464A]}
const HATS := {"f": {"": "Bobble hat", "trapper": "Trapper hat", "muffs": "Earmuffs", "ski": "Ski hat"}, "m": {"": "Trapper hat", "bobble": "Bobble hat", "muffs": "Earmuffs", "ski": "Ski hat"}}
const WON := ["ski"]   ## hats no shop sells: the ski hat is won on the hill (ski_run.gd)
const OWN := {"f": {"coat": 0x3E6B4A, "wool": 0xC0392B, "mitts": 0xC0392B}, "m": {"coat": 0x9E3A2E, "wool": 0x4B4A4C, "mitts": 0x7A4A2A}}   ## the colours they came in
const HAT_WOOL := {"muffs": 0x3A5276, "bobble": 0x3A5276, "ski": 0x3A5276, "trapper": 0x4B4A4C}   ## and those of the wardrobe's hats
const COST := {"coat": 12, "hat": 10, "wool": 5, "mitts": 5}
const PARTS := {"coat": "coat", "wool": "hat", "mitts": "mitts"}   ## dye -> the mask's name
const KEPT := 4   ## dyed textures kept at a time

static var _dyed := {}      ## [model, dyes] -> its texture
static var _worn: Array = []   ## [weakref of a first-person material, "coat" or "mitts", how dark against the plain cloth, its own colour]


static func who() -> String:
	return "m" if GameState.g.get("keeper", "f") == "m" else "f"


## The keeper's model in this hat.
static func model(keeper: String, wear: Dictionary) -> String:
	var hat: String = wear.get("hat", "")
	return KeeperBody.MODEL[keeper] + ("_" + hat if hat != "" and HATS[keeper].has(hat) else "")


## The plain colour of a part as worn.
static func colour(keeper: String, part: String, wear: Dictionary) -> Color:
	var d: String = wear.get(part, "")
	if DYES.has(d):
		return Guest.c(DYES[d][1])
	return Guest.c(HAT_WOOL[wear.hat] if part == "wool" and wear.get("hat", "") != "" else OWN[keeper][part])


static func owned(part: String, id: String) -> bool:
	return id == "" or "%s:%s" % [part, id] in GameState.g.get("wardrobe", [])


## The coins still to pay for `wear`.
static func cost(wear: Dictionary) -> int:
	var c := 0
	for part in COST:
		if not owned(part, wear.get(part, "")):
			c += COST[part]
	return c


## Pays for what is not owned yet and puts it all on. False: too dear.
static func put_on(wear: Dictionary, tree: SceneTree) -> bool:
	var c := cost(wear)
	if c > int(GameState.g.coins):
		return false
	GameState.g.coins = int(GameState.g.coins) - c
	var mine: Array = GameState.g.get("wardrobe", [])
	for part in COST:
		if not owned(part, wear.get(part, "")):
			mine.append("%s:%s" % [part, wear[part]])
	GameState.g["wardrobe"] = mine
	GameState.g["wear"] = wear.duplicate()
	GameState.save_game()
	tree.call_group("keeper_wear", "redress")
	redye()
	return true


## The body texture of `key` with these dyes in it; null when it is as it came.
static func texture(key: String, wear: Dictionary) -> Texture2D:
	var id := [key]
	for part in PARTS:
		id.append(wear.get(part, "") if DYES.has(wear.get(part, "")) else "")
	if id.slice(1).all(func(d): return d == ""):
		return null
	if _dyed.has(id):
		return _dyed[id]
	var base := "res://assets/models/tripo/%s_" % key
	var img := (load(base + "BodyTex.webp") as Texture2D).get_image().duplicate() as Image   # headless hands out its own
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var all := Rect2i(Vector2i.ZERO, img.get_size())
	for part in PARTS:
		var d: String = wear.get(part, "")
		if not DYES.has(d):
			continue
		var shade := (load(base + "dye_%s.png" % PARTS[part]) as Texture2D).get_image().duplicate() as Image   # headless hands out its own
		shade.clear_mipmaps()
		shade.convert(Image.FORMAT_RGBA8)
		var plain := Image.create(all.size.x, all.size.y, false, Image.FORMAT_RGBA8)
		plain.fill(Guest.c(DYES[d][1]))
		img.blit_rect_mask(plain, shade, all, Vector2i.ZERO)
		img.blend_rect(shade, all, Vector2i.ZERO)
	img.generate_mipmaps()
	if _dyed.size() >= KEPT:
		_dyed.erase(_dyed.keys()[0])
	_dyed[id] = ImageTexture.create_from_image(img)
	return _dyed[id]


## A first-person arm's material (its own copy): the sleeve and its cuff take the coat's dye, the mitten the mittens'.
static func dye_arm(m: BaseMaterial3D) -> void:
	var nm := m.resource_name
	var part := "mitts" if nm.begins_with("Mitt") or nm == "CuffStripeRed" else ("coat" if nm.begins_with("Sleeve") or nm == "CuffDark" else "")
	if part == "":
		return
	var own := m.albedo_color
	if nm.begins_with("Sleeve"):
		own = colour(who(), "coat", {})   # as the body's coat
	_worn = _worn.filter(func(w): return w[0].get_ref() != null)
	_worn.append([weakref(m), part, 0.6 if nm == "CuffDark" else (0.78 if nm.begins_with("MittRib") else 1.0), own])
	_dye(_worn[-1])


static func _dye(w: Array) -> void:
	var m: BaseMaterial3D = w[0].get_ref()
	if m == null:
		return
	var wear: Dictionary = GameState.g.get("wear", {})
	if DYES.has(wear.get(w[1], "")):
		var c := colour(who(), w[1], wear)
		m.albedo_color = Color(c.r * w[2], c.g * w[2], c.b * w[2])
	else:
		m.albedo_color = w[3]


static func redye() -> void:
	for w in _worn:
		_dye(w)
