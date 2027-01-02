class_name HudHotbar
extends Control
## What is in your hands, bottom right: a picture each with its key under it, the picked one raised and gold-marked, how many beside it.
## The first is empty hands. With Biscuit in your arms there is only her. The picked one's name comes up over it when it changes, then fades.

const ICON := {"wood": "it_wood", "axe": "it_axe", "pick": "it_pick", "icepick": "it_pick", "shovel": "it_shovel", "rod": "it_rod", "lantern": "it_lantern", "log": "it_log",
	"cup": "it_cup", "blanket": "it_blanket", "dough": "it_dough", "tray": "it_dough", "cookies": "it_cookies", "veg": "it_veg", "crate": "it_crate",
	"brush": "it_brush", "thermos": "it_thermos", "cat": "it_cat", "vinyl": "it_vinyl", "guitar": "it_guitar", "rocket": "it_rocket",
	"broom": "it_broom", "shopbasket": "it_basket"}
const DISH := {"soup": "it_soup", "stew": "it_stew", "porridge": "it_porridge", "chowder": "it_chowder", "fishstew": "it_fishstew",
	"mushsoup": "it_mushsoup", "carrotsoup": "it_carrotsoup", "onionsoup": "it_onionsoup"}

const STEP := 33         ## art pixels from one to the next
const TALL := 58         ## the name, the pictures (their middle 18 above the keys) and the keys
const NAME_FOR := 3.5    ## s the name stays

var _items: Array = []   ## [{key, icon, count, name, sel, lift}]
var _key := ""
var _picked := ""
var _named := 0.0        ## s the name still shows
var _drawn := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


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


var _idle := 0.0   ## s until it looks again, while nothing on it moves
var _gone := 0.0

func _process(dt: float) -> void:
	_idle -= dt
	_gone += dt
	if _idle > 0.0:
		return
	dt = _gone
	_gone = 0.0
	var player := get_tree().get_first_node_in_group("player")
	var hands: Hands = player.hands if player and "hands" in player else null
	if hands == null:
		return
	var items: Array = ["cat"] if Hands.cat_in_arms() else hands.inv_items()
	var free := bool(GameState.n.get("handsFree", false))
	var sig := "%s|%s|%s" % [",".join(items), hands.held_key, free]
	for i in items:
		sig += "|" + str(describe(i))
	if sig != _key:
		_key = sig
		_rebuild(items, hands, free)
	_named = maxf(0.0, _named - dt)
	var k := PixelUi.px()
	var area := (PixelHud.area(self) / k).floor()
	size = Vector2(_items.size() * STEP, TALL) * k
	position = Vector2(area.x - PixelHud.MARGIN + 3 - _items.size() * STEP, area.y - PixelHud.MARGIN + 4 - TALL) * k
	var now := "%s|%d|%d" % [_key, k, ceili(clampf(_named / 0.5, 0.0, 1.0) * 8.0)]
	for it in _items:
		it.lift = move_toward(it.lift, 4.0 if it.sel else 0.0, dt * 30.0)
		now += "|%d" % roundi(it.lift)
	_idle = 0.05 if now == _drawn else 0.0
	if now != _drawn:
		_drawn = now
		queue_redraw()


func _rebuild(items: Array, hands: Hands, free: bool) -> void:
	var was := {}
	for it in _items:
		was[it.id] = it.lift
	_items = []
	if items == ["cat"]:
		_add("cat", "E", describe("cat"), true, was)
	elif not items.is_empty():
		_add("hand", "X", ["it_hand", "", "Empty hands"], free, was)
		for i in items.size():
			_add(items[i], str(i + 1), describe(items[i]), items[i] == hands.held_key and not free, was)
	for it in _items:
		if it.sel and it.id + it.name != _picked:
			_picked = it.id + it.name
			_named = NAME_FOR


func _add(id: String, key: String, d: Array, sel: bool, was: Dictionary) -> void:
	_items.append({"id": id, "key": key, "icon": d[0], "count": "" if d[1] == "1x" else String(d[1]).replace("x", ""), "name": d[2], "sel": sel, "lift": was.get(id, 0.0)})


func _draw() -> void:
	var k := PixelUi.px()
	for i in _items.size():
		var it: Dictionary = _items[i]
		var x := i * STEP + STEP / 2
		PixelHud.put(self, it.icon, Vector2(x, 29 - roundi(it.lift)), not it.sel)
		if it.count:
			PixelHud.say(self, Vector2(x + 16, 35), it.count, PixelUi.CREAM_HI, 1)
		PixelHud.say(self, Vector2(x + 1, 46), it.key, PixelUi.GOLD_HI if it.sel else Color("#D9CBBB"), 0)
		if it.sel:
			draw_rect(Rect2(Vector2(x - 9, 56) * k, Vector2(19, 2) * k), PixelUi.GOLD)
			var a := ceilf(clampf(_named / 0.5, 0.0, 1.0) * 8.0) / 8.0
			if a > 0.0:   # over its picture, but never off the screen
				var half := PixelHud.wide(it.name) / 2
				PixelHud.say(self, Vector2(minf(x, _items.size() * STEP - 3 - half), 1), it.name, Color(PixelUi.GOLD_HI, a), 0)
