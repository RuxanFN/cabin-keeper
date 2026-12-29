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
	PixelUi.fit(self, Vector2.ZERO, 3, true)


func set_color(c) -> void:
	_col = c


## `text` uses {KEY} for caps. It is split at spaces outside the braces; a word touching a cap ("({J})." or "{E}'s") stays
## one piece with it, so a line never breaks between a key and its brackets.
func set_text(text: String) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for word in words(text):
		var parts := []   # [text, is_key]
		var rest: String = word
		while rest != "":
			var a := rest.find("{")
			var b := rest.find("}", a)
			if a < 0 or b < 0:
				parts.append([rest, false])
				break
			if a > 0:
				parts.append([rest.substr(0, a), false])
			parts.append([rest.substr(a + 1, b - a - 1), true])
			rest = rest.substr(b + 1)
		var bits := []
		for pt in parts:
			bits.append(PixelUi.key(pt[0]) if pt[1] else _word(pt[0]))
		if bits.size() == 1:
			add_child(bits[0])
		else:
			var glued := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 0) as HBoxContainer
			glued.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for b in bits:
				glued.add_child(b)
			add_child(glued)


func _word(w: String) -> Label:
	var l := PixelUi.label(w, _variation)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _col != null:
		l.add_theme_color_override("font_color", _col)
	return l


## `text` cut at the spaces that are not inside {braces}.
static func words(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	var depth := 0
	for ch in text:
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth = maxi(0, depth - 1)
		if ch == " " and depth == 0:
			if cur != "":
				out.append(cur)
			cur = ""
		else:
			cur += ch
	if cur != "":
		out.append(cur)
	return out
