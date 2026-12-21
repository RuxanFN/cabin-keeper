class_name KbdLine
extends HFlowContainer
## A centred line of words with key caps in it: "{E} open the door" draws E on a pixel key cap (`PixelUi.key`). Words are
## separate labels in the theme variation `variation`, so long lines wrap like the page.

var _variation := "PxBody"
var _col = null   ## a colour over the variation's, or null


func _init(variation := "PxBody") -> void:
	_variation = variation
	alignment = FlowContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(self, Vector2.ZERO, 2)


func set_color(c) -> void:
	_col = c


## `text` uses {KEY} for caps. Plain stretches are split into words.
func set_text(text: String) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var rest := text
	while rest != "":
		var a := rest.find("{")
		var b := rest.find("}", a)
		var plain := rest if a < 0 or b < 0 else rest.substr(0, a)
		for w in plain.split(" ", false):
			var l := PixelUi.label(w, _variation)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if _col != null:
				l.add_theme_color_override("font_color", _col)
			add_child(l)
		if a < 0 or b < 0:
			break
		add_child(PixelUi.key(rest.substr(a + 1, b - a - 1)))
		rest = rest.substr(b + 1)
