class_name GemBench
extends TreatPads
## The pads of the mine's workbench (gem_pad.gd): TreatPads away from the inn's kitchen. Walk off and it is put down, nothing used up.

var where := Vector3.ZERO   ## the bench, in the world


func close() -> void:
	super()
	queue_redraw()   # nothing redraws once the pad is gone: its card stayed on screen as a white box


func _process(dt: float) -> void:
	if pad == null:
		return
	if not GameState.ui_open:
		pad.step(dt)
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if pad.done:
			_hold -= dt
			if _hold <= 0.0:
				var was := pad
				close()
				Sfx.play("pad_close")
				_done.call(was)
		elif p == null or p.global_position.distance_to(where) > 3.2:
			close()
			get_tree().call_group("hud", "note", "You leave it for later.")
	queue_redraw()
