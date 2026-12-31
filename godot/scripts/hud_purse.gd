class_name HudPurse
extends Control
## Top right: the coins in big gold letters, the coin at the screen's edge.

const SIZE := Vector2(130, 16)
static var foot := 0.0   ## screen pixels down to the end of the block; Biscuit's list and the guest's card keep below it

var _sig := ""
var _purse := -1.0   ## the coins as shown, rolling towards g.coins
var _had := 0        ## g.coins last frame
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
	foot = (position.y + SIZE.y * k) * PixelHud.zoom()
	var sig := "%d|%s|%d" % [roundi(_purse), _hop > 0.0, k]
	if sig != _sig:
		_sig = sig
		queue_redraw()


func _draw() -> void:
	var x := SIZE.x
	PixelHud.put(self, "coin", Vector2(x - 8, 7 - (2 if _hop > 0.0 else 0)))
	PixelHud.big(self, Vector2(x - 21, 0), str(roundi(_purse)), true, 1)
