class_name HudHotbar
extends HBoxContainer
## 1.0's hands tiles, bottom right (`.hands`, `refreshHands`). CSS: `.hands` right/bottom 16, gap 10, items align to the bottom; `.item`
## min-width 64, gap 2, 48px tile with a 48px pixel icon that floats (2.6s, 3px); `.n` Silkscreen 12; `small` Nunito 800 11 #F3E3CC;
## unpicked .55 opacity; picked lifts 7px with a #FFD9A6 ring and warm glow; `.key` Silkscreen 10 #FFE3A3 at top -4 left 2; the empty-hands
## slot is smaller (46 wide, 30px hand) and only labelled when picked; `.inv-hint` Silkscreen 9, .7 opacity, 14px below, first night only.

const ICON := {"wood": "wood", "axe": "axe", "shovel": "shovel", "rod": "rod", "lantern": "lantern", "log": "log", "cup": "cocoa", "blanket": "quilt",
	"dough": "dough", "cookies": "cookie", "veg": "basket", "crate": "basket"}
const DISH := {"soup": "d_soup", "stew": "d_stew", "porridge": "porridge", "chowder": "d_chowder", "fishstew": "d_fishstew"}

var hint: Label
var _key := ""
var _items: Array = []   ## [{box, sel, icon_float?}]
var _t := 0.0


func _init() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_right = -16
	offset_bottom = -16
	offset_left = -16
	offset_top = -16
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hint = UiStyle.label(UiStyle.PIXEL, 9, UiStyle.CREAM_2, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	hint.modulate.a = 0.7
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_right = -16
	hint.offset_bottom = 0
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _enter_tree() -> void:
	if hint.get_parent() == null:
		get_parent().add_child.call_deferred(hint)


## The icon, count and name for a carried thing (1.0 `INV`).
static func describe(k: String) -> Array:
	var n: Dictionary = GameState.n
	var icon: String = ICON.get(k, "basket")
	var count := ""
	match k:
		"log", "cup", "blanket", "dough", "lantern", "crate":
			count = "1x" if k not in ["lantern"] else "1x"
		"wood":
			count = "%dx" % int(n.get("wood", 0))   # 1.0 INV.wood: the three-log icon and how many you carry
		"cookies":
			count = "%dx" % int(n.get("cookies", 0))
		"veg":
			count = "%d/3" % n.get("basket", []).size()
		"bowl":
			icon = DISH.get(n.get("bowlDish", ""), "bowl")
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
	var sig := ",".join(items) + "|" + str(hands.held_key) + "|" + str(free)
	for k in items:
		sig += "|" + str(describe(k))
	if sig != _key:
		_key = sig
		_rebuild(items, hands, free)
	for it in _items:
		var lift: float = lerpf(it.box.position.y, -7.0 if it.sel else 0.0, minf(1.0, dt * 14.0))
		it.box.position.y = lift
		if it.has("icon"):
			it.icon.position.y = (it.base_y - 1.5 - 1.5 * cos(_t * TAU / 2.6))   # `float`: up 3px at the midpoint
	var show_hint: bool = visible and GameState.g.get("night", 1) == 1 and items.size() > 0
	if hint.visible != show_hint:
		hint.visible = show_hint
	var ht := "Scroll · Q · 1-%d · X hands" % items.size()
	if hint.text != ht:
		hint.text = ht


func _rebuild(items: Array, hands: Hands, free: bool) -> void:
	for c in get_children():
		c.queue_free()
	_items = []
	if items.size() > 0:
		_add("X", "hand", "", "Empty hands" if free else "", free, true)
	for i in items.size():
		var d := describe(items[i])
		_add(str(i + 1), d[0], d[1], d[2], items[i] == hands.held_key and not free, false)


func _add(key: String, icon: String, count: String, label: String, sel: bool, bare: bool) -> void:
	var wrap := Control.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.size_flags_vertical = Control.SIZE_SHRINK_END
	add_child(wrap)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate.a = 1.0 if sel else 0.55
	wrap.add_child(box)
	var tile := Panel.new()
	tile.custom_minimum_size = Vector2(48, 48)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	if sel:
		sb.set_border_width_all(2)
		sb.set_expand_margin_all(2.0)   # box-shadow 0 0 0 2px sits outside the tile
		sb.border_color = Color("#FFD9A6")
		sb.set_corner_radius_all(10)
		tile.draw.connect(func():   # glow 0 0 14px, outside the ring only (a StyleBox shadow would tint the inside)
			for i in range(1, 15):
				var g := StyleBoxFlat.new()
				g.draw_center = false
				g.set_border_width_all(1)
				g.set_corner_radius_all(10 + i)
				g.border_color = Color(1, 0.745, 0.47, 0.45 * pow(1.0 - i / 15.0, 2.0) * 0.55)
				g.draw(tile.get_canvas_item(), Rect2(-2 - i, -2 - i, 52 + 2 * i, 52 + 2 * i)))
	tile.add_theme_stylebox_override("panel", sb)
	box.add_child(tile)
	var r := TextureRect.new()
	var sz := 30.0 if bare else 48.0
	r.texture = load("res://assets/ui/hand.svg") if bare else load("res://assets/px/%s.png" % icon)
	if bare:
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = Vector2(sz, sz)
	r.position = Vector2(24.0 - sz / 2.0, 24.0 - sz / 2.0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(r)
	var kl := UiStyle.label(UiStyle.PIXEL, 10, Color("#FFE3A3"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	kl.text = key
	kl.position = Vector2(2, -4)
	tile.add_child(kl)
	if not bare:
		var n := UiStyle.label(UiStyle.PIXEL, 12, Color("#FFF6E8"), 0.0)
		n.text = count
		n.visible = count != ""
		box.add_child(n)
	var s := UiStyle.label(UiStyle.UI_800, 11, UiStyle.CREAM_2, 0.0)
	s.text = label
	box.add_child(s)
	wrap.custom_minimum_size = Vector2(maxf(46.0 if bare else 64.0, s.get_minimum_size().x + (8.0 if bare else 0.0)), 0)
	wrap.custom_minimum_size.y = box.get_combined_minimum_size().y
	box.size = wrap.custom_minimum_size
	var d := {"box": box, "sel": sel}
	if not bare:
		d["icon"] = r
		d["base_y"] = r.position.y
	_items.append(d)
