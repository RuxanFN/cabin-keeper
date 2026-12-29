class_name HudHotbar
extends VBoxContainer
## What is in your hands, bottom right: a wooden square each, the picked one lit and raised, its key on one corner and
## how many on the other; the picked one's name hangs centred under it, so the squares stay evenly spaced. The first
## square is empty hands. With Biscuit in your arms there is only her.

const ICON := {"wood": "it_wood", "axe": "it_axe", "pick": "it_pick", "icepick": "it_pick", "shovel": "it_shovel", "rod": "it_rod", "lantern": "it_lantern", "log": "it_log",
	"cup": "it_cup", "blanket": "it_blanket", "dough": "it_dough", "tray": "it_dough", "cookies": "it_cookies", "veg": "it_veg", "crate": "it_crate",
	"brush": "it_brush", "thermos": "it_thermos", "cat": "it_cat", "vinyl": "it_vinyl", "guitar": "it_guitar",
	"broom": "it_broom", "shopbasket": "basket"}
const DISH := {"soup": "it_soup", "stew": "it_stew", "porridge": "it_porridge", "chowder": "it_chowder", "fishstew": "it_fishstew",
	"mushsoup": "it_mushsoup", "carrotsoup": "it_carrotsoup", "onionsoup": "it_onionsoup"}

var _slots: HBoxContainer
var _key := ""
var _items: Array = []   ## [{sel, lift, at, icon, base_y, phase, under}]
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	PixelHud.backing(self)


## The icon, count and name for a carried thing (1.0 `INV`).
static func describe(k: String) -> Array:
	var n: Dictionary = GameState.n
	var icon: String = ICON.get(k, "it_veg")
	var count := ""
	if k == "cat":
		return [icon, count, str(GameState.g.get("catName", "Biscuit"))]
	match k:
		"log", "cup", "blanket", "dough", "lantern", "crate", "vinyl":
			count = "1x"
		"food", "togo":
			icon = "fd_" + TownFood.top(k) if TownFood.top(k) != "groceries" else "fd_sack"
			count = "%dx" % TownFood.pile(k).size()
		"wood":
			count = "%dx" % int(n.get("wood", 0))   # 1.0 INV.wood: the three-log icon and how many you carry
		"cookies":
			count = "%dx" % int(n.get("cookies", 0))
		"treat":
			icon = "it_" + String(Treats.held().get("k", "pancakes"))
			count = "%dx" % int(Treats.held().get("left", 0))
		"veg":
			count = "%d/3" % n.get("basket", []).size()
		"bowl":
			icon = DISH.get(n.get("bowlDish", ""), "it_bowl")
			count = "%dx" % (1 + n.get("spareBowls", []).size())
	return [icon, count, Hands.item_name(k)]


func _process(dt: float) -> void:
	_t += dt
	var player := get_tree().get_first_node_in_group("player")
	var hands: Hands = player.hands if player and "hands" in player else null
	if hands == null:
		return
	var items: Array = ["cat"] if Hands.cat_in_arms() else hands.inv_items()
	var free := bool(GameState.n.get("handsFree", false))
	var vp := PixelHud.area(self)
	var sig := "%s|%s|%s|%s|%s" % [",".join(items), hands.held_key, free, PixelHud.sizes(), vp]
	for k in items:
		sig += "|" + str(describe(k))
	if sig != _key:
		_key = sig
		_rebuild(items, hands, free)
	var p := PixelUi.px()
	for it in _items:
		it.at = move_toward(it.at, 0.0 if it.sel else 4.0, dt * 30.0)
		it.lift.position.y = roundf(it.at) * p
		if it.icon:
			it.icon.position.y = it.base_y - (p if fmod(_t + it.phase, 2.6) < 1.3 else 0.0)   # a slow one-pixel bob
	reset_size()
	position = (vp - size).snapped(Vector2(p, p)) - Vector2(6, 6) * p
	for it in _items:   # the picked one's name stays on the screen at the row's end
		if it.sel and it.under.has_meta("name"):
			var m: Array = it.under.get_meta("name")
			var x: float = m[1]
			var right: float = it.under.global_position.x / PixelHud.zoom() + x + m[2]
			m[0].position.x = x - maxf(0.0, right - (vp.x - 5 * p))


func _rebuild(items: Array, hands: Hands, free: bool) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_items = []
	if items.is_empty():
		return
	add_theme_constant_override("separation", PixelUi.px())
	_slots = PixelHud.row(2)
	_slots.size_flags_horizontal = Control.SIZE_SHRINK_END
	add_child(_slots)
	if items == ["cat"]:
		var c := describe("cat")
		_add("E", c[0], c[1], c[2], true)
		return
	_add("X", "it_hand", "", "Empty hands" if free else "", free)
	for i in items.size():
		var d := describe(items[i])
		_add(str(i + 1), d[0], d[1], d[2], items[i] == hands.held_key and not free)


func _add(key: String, icon: String, count: String, label: String, sel: bool) -> void:
	var p := PixelUi.px()
	var w := 36
	var slot := PixelHud.column(0)
	slot.size_flags_vertical = Control.SIZE_SHRINK_END
	_slots.add_child(slot)
	var tile := Control.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(w, 42) * p
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.add_child(tile)
	var lift := Control.new()
	lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(lift)
	var pic := PixelHud.full(icon)
	pic.position = Vector2(4, 5) * p
	if sel:   # a gold edge round the picked one
		for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			var g := PixelHud.picture_of(PixelHud.silhouette(icon, PixelUi.GOLD, true))
			g.position = pic.position + d * p
			lift.add_child(g)
	else:
		pic.modulate = Color(0.84, 0.82, 0.82)
	lift.add_child(pic)
	if count != "" and count != "1x":
		var n := PixelHud.text(count.replace("x", ""))
		lift.add_child(n)
		n.position = Vector2(w - 1, 38) * p - n.get_combined_minimum_size()
	var under := Control.new()   # zero wide: a long name hangs over its neighbours' gaps, not pushes them apart
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.custom_minimum_size.y = 16 * PixelUi.text_px()   # the name's line under every square, so its neighbours' keys stay above it
	slot.add_child(under)
	var num := PixelHud.text(key, PixelUi.GOLD_HI if sel else Color("#CDBBA6"))
	under.add_child(num)
	num.position.x = roundf((w * p - num.get_combined_minimum_size().x) / 2.0 / p) * p
	if sel and label != "":
		var name := PixelHud.text(label, PixelUi.GOLD_HI)
		under.add_child(name)
		name.position.y = 8 * PixelUi.text_px()
		var tw := name.get_combined_minimum_size().x
		under.set_meta("name", [name, roundf((w * p - tw) / 2.0 / p) * p, tw])
	_items.append({"sel": sel, "lift": lift, "at": 0.0 if sel else 4.0, "icon": pic if key != "X" else null, "base_y": 5.0 * p, "phase": _items.size() * 0.4, "under": under})
