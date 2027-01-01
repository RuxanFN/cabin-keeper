class_name HudShopping
extends VBoxContainer
## The shopping list, under the clock while you are in the grocery: what the pantry at home is running out of (Pantry.to_buy).
## What is in your basket already is ticked off. Not on the first night, which has Ada's own list (tutorial.gd).

const TOP := 82   ## art px down: under the clock, the weather and the guests
const MOST := 6   ## rows
var _said := "-"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	var cart := get_tree().get_first_node_in_group("shop_basket") as ShopBasket
	var p := get_tree().get_first_node_in_group("player") as Node3D
	visible = cart != null and p != null and not GameState.tut_active() and cart.indoors(p.global_position)
	if not visible:
		return
	var rows := lines(cart.taken)
	var said := "%s|%s" % [rows, PixelHud.sizes()]
	var k := PixelUi.px()
	if said != _said:
		_said = said
		for c in get_children():
			remove_child(c)
			c.queue_free()
		add_theme_constant_override("separation", 4 * k)
		for r in rows:
			var w := PixelHud.text(r[0], r[1])
			add_child(w)
	reset_size()
	position = Vector2(PixelHud.MARGIN, TOP) * k


## [words, colour] for each line; none when the pantry is full enough.
static func lines(taken: Array) -> Array:
	var buy := Pantry.to_buy()
	if buy.is_empty():
		return []
	var out := [["Shopping list", PixelUi.GOLD_HI]]
	var crate := false
	for k in buy.slice(0, MOST):
		var shelf: Array = Pantry.BOUGHT.keys().filter(func(b): return Pantry.BOUGHT[b][0] == k)   # empty: only in the crate
		crate = crate or shelf.is_empty()
		var n := Pantry.of(k)
		var got: bool = shelf.any(func(b): return b in taken or b in GameState.g.get("bag", []))
		out.append([String(k).capitalize() + (", got it" if got else ", none left" if n == 0 else ", %d left" % n), Color("91AE78") if got else PixelUi.CREAM])
	if crate:
		out.append(["Walt sells the rest by the crate.", Color("#F3E3CC")])
	return out
