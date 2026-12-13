extends Node
## tools/hitch_log.gd: stamps the end of every frame's _process (it runs last).

var t := 0


func _process(_dt: float) -> void:
	t = Time.get_ticks_usec()
