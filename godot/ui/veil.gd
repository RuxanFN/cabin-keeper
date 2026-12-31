class_name Veil
extends ColorRect
## A dark over the whole screen that some moment fades in and out by `color:a`. Clear, it is not drawn: five of them, always there and never seen,
## each cost the graphics card a full screen of pixels a frame.


func _init(c: Color) -> void:
	color = c
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000   # after whoever fades it
	visible = false


func _process(_dt: float) -> void:
	visible = color.a > 0.0
