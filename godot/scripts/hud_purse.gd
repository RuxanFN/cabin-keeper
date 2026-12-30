class_name HudPurse
extends Control
## Top right: the coins in big gold letters, and under them how many of tonight's guests are still to come. Their pictures share one column at
## the screen's edge, the words end beside it.

const SIZE := Vector2(130, 34)
static var foot := 0.0   ## screen pixels down to the end of the block; Biscuit's list and the guest's card keep below it

var _sig := ""
var _purse := -1.0   ## the coins as shown, rolling towards g.coins
var _had := 0        ## g.coins last frame
var _guests := ""
var _hop := 0.0      ## s the coin still hops


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	var k := PixelUi.px()
	size = SIZE * k
	position = Vector2((floorf(PixelHud.area(self).x / k) - PixelHud.MARGIN - SIZE.x) * k, PixelHud.MARGIN * k)
	var have := float(GameState.g.get("coins", 0))
	if _purse >= 0.0 and int(have) > _had:
		_hop = 0.24
		if (get_parent() as CanvasItem).visible:   # the morning's money has the ledger's own sound
			Sfx.earn(int(have) - _had)
	_had = int(have)
	if _purse < 0.0:
		_purse = have
	elif is_visible_in_tree():   # what was spent in a menu rolls off once the HUD is back
		_purse = move_toward(_purse, have, dt * maxf(30.0, absf(have - _purse) * 5.0))
	_hop = maxf(0.0, _hop - dt)
	var gm := get_tree().get_first_node_in_group("guests_mgr") as Guests
	_guests = ""
	if gm != null and not gm.guests.is_empty():
		var all: int = gm.guests.size()
		var left: int = gm.guests.filter(func(g): return is_instance_valid(g) and g.state in ["none", "knocking", "lost"]).size()
		_guests = ("%d %sguest%s to come" % [left, "" if left == all else "more ", "" if left == 1 else "s"]) if left > 0 else ("Your guest is in" if all == 1 else "All %d guests are in" % all)
	foot = (position.y + (34 if _guests else 16) * k) * PixelHud.zoom()
	var sig := "%d|%s|%s|%d" % [roundi(_purse), _guests, _hop > 0.0, k]
	if sig != _sig:
		_sig = sig
		queue_redraw()


func _draw() -> void:
	var x := SIZE.x
	PixelHud.put(self, "coin", Vector2(x - 8, 7 - (2 if _hop > 0.0 else 0)))
	PixelHud.big(self, Vector2(x - 21, 0), str(roundi(_purse)), true, 1)
	if _guests:
		PixelHud.put(self, "house", Vector2(x - 8, 27))
		PixelHud.say(self, Vector2(x - 21, 24), _guests, PixelUi.CREAM_HI, 1)
