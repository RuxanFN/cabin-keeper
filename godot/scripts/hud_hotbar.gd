class_name HudHotbar
extends VBoxContainer
## What is in your hands, bottom right: a wooden square each, the picked one lit and raised, its key on one corner and
## how many on the other; the picked one's name hangs centred under it, so the squares stay evenly spaced. The first
## square is empty hands. The first night the keys are written under the row.

const ICON := {"wood": "it_wood", "axe": "it_axe", "shovel": "it_shovel", "rod": "it_rod", "lantern": "it_lantern", "log": "it_log",
	"cup": "it_cup", "blanket": "it_blanket", "dough": "it_dough", "cookies": "it_cookies", "veg": "it_veg", "crate": "it_crate",
	"brush": "it_brush", "thermos": "it_thermos"}
const DISH := {"soup": "it_soup", "stew": "it_stew", "porridge": "it_porridge", "chowder": "it_chowder", "fishstew": "it_fishstew"}

var hint: PixelHud.Words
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
	match k:
		"log", "cup", "blanket", "dough", "lantern", "crate":
			count = "1x"
		"wood":
			count = "%dx" % int(n.get("wood", 0))   # 1.0 INV.wood: the three-log icon and how many you carry
		"cookies":
			count = "%dx" % int(n.get("cookies", 0))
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
	var items: Array = hands.inv_items()
	var free := bool(GameState.n.get("handsFree", false))
	var vp := get_viewport_rect().size
	var sig := "%s|%s|%s|%s|%s" % [",".join(items), hands.held_key, free, PixelHud.sizes(), vp]
	for k in items:
		sig += "|" + str(describe(k))
	if sig != _key:
		_key = sig
		_rebuild(items, hands, free)
	var p := PixelUi.px()
	for it in _items:
		it.at = move_toward(it.at, 0.0 if it.sel else 3.0, dt * 30.0)
		it.lift.position.y = roundf(it.at) * p
		if it.icon:
			it.icon.position.y = it.base_y - (p if fmod(_t + it.phase, 2.6) < 1.3 else 0.0)   # a slow one-pixel bob
	if hint:
		hint.visible = GameState.g.get("night", 1) == 1
	reset_size()
	position = vp - size - Vector2(6, 6) * p
	for it in _items:   # the picked one's name stays on the screen at the row's end
		if it.under.has_meta("name"):
			var m: Array = it.under.get_meta("name")
			var x: float = m[1]
			var right: float = it.under.global_position.x + x + m[2]
			m[0].position.x = x - maxf(0.0, right - (vp.x - 5 * p))


func _rebuild(items: Array, hands: Hands, free: bool) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_items = []
	hint = null
	if items.is_empty():
		return
	add_theme_constant_override("separation", PixelUi.px())
	_slots = PixelHud.row(2)
	_slots.size_flags_horizontal = Control.SIZE_SHRINK_END
	add_child(_slots)
	_add("X", "it_hand", "", "Empty hands" if free else "", free)
	for i in items.size():
		var d := describe(items[i])
		_add(str(i + 1), d[0], d[1], d[2], items[i] == hands.held_key and not free)
	hint = PixelHud.text("Scroll · Q · 1-%d · X hands" % items.size())
	hint.size_flags_horizontal = Control.SIZE_SHRINK_END
	add_child(hint)


func _add(key: String, icon: String, count: String, label: String, sel: bool) -> void:
	var p := PixelUi.px()
	var slot := PixelHud.column(0)
	slot.size_flags_vertical = Control.SIZE_SHRINK_END
	_slots.add_child(slot)
	var tile := Control.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(35, 39) * p
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.add_child(tile)
	var lift := Control.new()
	lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(lift)
	lift.add_child(PixelHud.picture("hud_tile_lit" if sel else "hud_tile"))
	var pic := PixelHud.picture(icon)
	pic.position = Vector2(3, 3) * p
	lift.add_child(pic)
	var kl := PixelHud.text(key, PixelUi.GOLD_HI)
	kl.position = Vector2(-1, -1) * p
	lift.add_child(kl)
	if count != "":
		var n := PixelHud.text(count)
		lift.add_child(n)
		n.position = Vector2(35, 35) * p - n.get_combined_minimum_size()
	var under := Control.new()   # zero wide: a long name hangs over its neighbours' gaps, not pushes them apart
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.custom_minimum_size.y = 7 * PixelUi.text_px()
	slot.add_child(under)
	if sel:
		var name := PixelHud.text(label, PixelUi.GOLD_HI)
		under.add_child(name)
		var w := name.get_combined_minimum_size().x
		var x := roundf((35 * p - w) / 2.0 / p) * p
		under.set_meta("name", [name, x, w])
	_items.append({"sel": sel, "lift": lift, "at": 0.0 if sel else 3.0, "icon": pic if key != "X" else null, "base_y": 3.0 * p, "phase": _items.size() * 0.4, "under": under})
