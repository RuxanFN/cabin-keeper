class_name SaveCard
extends Button
## One save as a row: its picture in a little frame, its name over the night and hour it stops at, and the coins at the far end.
## They stand one under another (Kevin, 2027-01-01: a vertical list, never side by side), in a `List`.
## The title's Saves page (title.gd) and the pause menu's Save game (pause_menu.gd) are made of these.

const SIZE := Vector2(290, 41)


## `data`: GameState.peek of the file; {} for an empty one, which says `empty`. `tag`: a word on a label beside the name.
static func make(title: String, data: Dictionary, pic: Texture2D, empty: String, tag := "") -> SaveCard:
	var b := SaveCard.new()
	b.theme_type_variation = "PxCard"
	PixelUi.fit(b, SIZE, -1, true)   # a Button doesn't size to its children
	PixelUi.wire(b)
	var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 8) as HBoxContainer
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3 * PixelUi.px())
	b.add_child(h)
	var frame := PanelContainer.new()   # the picture in a little wooden frame; an empty slot gets a sketch
	frame.theme_type_variation = "PxPhoto"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p := TextureRect.new()
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(p, Vector2(43, 24))
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pic == null else CanvasItem.TEXTURE_FILTER_LINEAR   # the sketch is pixel art
	p.texture = pic if pic else load(PixelUi.ART % "empty")
	frame.add_child(p)
	h.add_child(frame)
	var v := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 1) as VBoxContainer
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var top := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6) as HBoxContainer
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(PixelUi.label(title, "PxText"))
	if tag != "":
		var t := PanelContainer.new()
		t.theme_type_variation = "PxTag"
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var word := PixelUi.label(tag, "PxText")
		word.add_theme_color_override("font_color", PixelUi.CREAM)
		t.add_child(word)
		top.add_child(t)
	v.add_child(top)
	if data.is_empty():
		v.add_child(PixelUi.label(empty, "PxBody"))
		return b
	v.add_child(PixelUi.label(when(data), "PxBody"))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var coins := PixelUi.label("%d coins" % int(data.g.get("coins", 0)), "PxBody")
	coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(coins)
	h.add_child(PixelUi.gap(0))   # keeps them off the card's edge
	return b


## "Night 5, 9:40 PM"; a save without its night in it starts that night over, so it names no hour.
static func when(data: Dictionary) -> String:
	var night: Dictionary = data.get("night", {}) if data.get("night") is Dictionary else {}
	var hour := String(night.get("clock", "")) if int(night.get("night", -1)) == int(data.g.night) else ""
	return "Night %d%s" % [int(data.g.night), ", " + hour if hour != "" else ""]


## The picture beside save file `save`, at the card's size; null without one.
static func picture(save: String) -> Texture2D:
	var p := GameState.thumb_path(save)
	return fitted(Image.load_from_file(ProjectSettings.globalize_path(p))) if FileAccess.file_exists(p) else null


static func fitted(img: Image) -> Texture2D:
	if img == null or img.is_empty():
		return null
	var size := Vector2(43, 24) * PixelUi.px()   # a photo, not pixel art: one picture pixel per screen pixel (Kevin, 2026-12-24)
	var k := maxf(size.x / img.get_width(), size.y / img.get_height())
	img.resize(ceili(img.get_width() * k), ceili(img.get_height() * k), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


## The saves one under another. It scrolls when the window is too low for all of them, so what is under it stays on screen.
class List extends ScrollContainer:
	const REST := 92   ## art px the page needs beside it: its heading, a note, Back and the panel's frame
	var col: VBoxContainer

	func _init() -> void:
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		follow_focus = true
		col = PixelUi.fit(VBoxContainer.new(), Vector2(SIZE.x + 12, 0), 3) as VBoxContainer   # and room for the scroll bar
		col.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(col)

	func clear() -> void:
		for c in col.get_children():
			col.remove_child(c)
			c.queue_free()

	func fit() -> void:
		var room := get_viewport_rect().size.y - REST * PixelUi.px()
		custom_minimum_size.y = floorf(minf(col.get_combined_minimum_size().y, room))

	func _process(_dt: float) -> void:
		if is_visible_in_tree():
			fit()
