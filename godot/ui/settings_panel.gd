class_name SettingsPanel
extends VBoxContainer
## 1.0's Settings view (`#tSettings`, `.tset`): one panel shared by the title and the pause menu, so both show exactly the same
## thing. A `.gkick` "Settings", four tabs (Audio, Graphics, Controls, Keys), slider rows (`.trow`), toggles (`.ttoggle`), the key list
## (`.tkeylist`), "Replay the tutorial" and Back with an Esc keycap. Every size is a multiple of `--u` (`UiStyle.u()`).
## Values read and write `GameState.settings`, saved when the panel closes.

signal back
signal replay_tutorial

const SLIDERS := {   ## key: [label, min, max, step, kind]
	"music": ["Music", 0.0, 1.0, 0.05, "pct"], "amb": ["Ambience", 0.0, 1.0, 0.05, "pct"], "sfx": ["Effects", 0.0, 1.0, 0.05, "pct"],
	"fov": ["Field of view", 55.0, 95.0, 1.0, "deg"], "bob": ["Head bob", 0.0, 1.0, 0.1, "pct"], "snow": ["Snowfall", 0.25, 1.5, 0.05, "pct"],
	"sens": ["Mouse speed", 0.3, 2.5, 0.05, "pct"], "gfx": ["Quality", 0.0, 2.0, 1.0, "q"],
	"bright": ["Brightness", 0.7, 1.4, 0.05, "pct"], "fps": ["Frame cap", 0.0, 4.0, 1.0, "fps"],
	"q_scale": ["Resolution", 0.5, 1.0, 0.05, "pct"],   # the Quality.ITEMS rows are added in _def()
}
const TABS := [["audio", "Audio", ["music", "amb", "sfx"]], ["graphics", "Graphics", ["#full", "#vsync", "#fpsshow", "gfx", "q_scale", "q_shadow", "q_gi", "q_ssao", "q_ssil", "q_ssr", "q_fog", "q_aa", "q_tex", "q_lod", "fps", "bright", "fov", "bob", "snow", "#keeper"]], ["controls", "Controls", ["sens", "#invy"]], ["keys", "Keys", []]]
const KEYS := [   ## the Keys tab: one column per group
	["Moving", [["WASD", "walk"], ["Shift", "run"], ["Mouse", "look"], ["Space", "jump"], ["C", "crouch"]]],
	["Hands", [["E", "use / click"], ["F", "eat or drink"], ["Q", "switch item"], ["X", "empty hands"], ["G", "drop"]]],
	["Game", [["J", "notebook"], ["B", "shop"], ["H", "hide UI"], ["Esc", "pause"], ["F11", "fullscreen"]]]]

var tab := "audio"
var show_keeper := true   ## the Keeper row only exists on the title in 1.0's Graphics tab (it is there in both; the pause menu keeps it)
var _u := 12.384
var _tabs := {}
var _panes := {}
var _rows: Array = []   ## every pickable row, in order
var _sel := -1
var _outputs := {}
var _sliders := {}
var _tab_btns := {}
var _back_btn: MenuBtn
var _scroll: ScrollContainer
var _body: VBoxContainer
var gm := false


func _init(in_game := false) -> void:
	gm = in_game
	_u = UiStyle.u()
	add_theme_constant_override("separation", roundi(_u * 0.35))
	alignment = BoxContainer.ALIGNMENT_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if gm:   # `.gkick.tsetk`: 1.0 hides it on the title
		var k := UiStyle.gkick("Settings")
		k.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(k)
		_spacer(_u * 1.1)   # `.gkick` margin-bottom 1.1u (the flex gap adds .35u)
	_build_tabs()
	_build_scroll()
	for t in TABS:
		_build_pane(t)
	_back_btn = _make_back()
	add_child(_back_btn)
	show_tab("audio")


## The tab body scrolls, so Back stays on screen under a long tab.
func _build_scroll() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	UiStyle.amber_scroll(_scroll)
	# the scroll clips the picked row's flame: the title hangs it left of the column, so rows line up with the tabs
	var inset := 8 if gm else 26
	var hang := MarginContainer.new()
	hang.add_theme_constant_override("margin_left", 0 if gm else -inset)
	hang.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if gm else Control.SIZE_SHRINK_BEGIN
	hang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hang.add_child(_scroll)
	add_child(hang)
	var pad := MarginContainer.new()   # room for the picked row's flame, which the scroll would clip
	pad.add_theme_constant_override("margin_left", inset)
	pad.add_theme_constant_override("margin_right", 8)
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(pad)
	_body = VBoxContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	pad.add_child(_body)


## Caps the scroll at what the viewport has left under the logo and tabs and above Back.
func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	var top := 0.0 if gm else global_position.y   # the pause column is centred, so it has no fixed top
	var other := (_scroll.get_parent() as Control).position.y + _back_btn.size.y + get_theme_constant("separation") + (32.0 if gm else 8.0)
	var h := minf((_scroll.get_child(0) as Control).get_combined_minimum_size().y, maxf(get_viewport_rect().size.y - top - other, 120.0))
	_scroll.custom_minimum_size.y = floorf(h)


func _spacer(h: float) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(s)


func _build_tabs() -> void:
	var holder := VBoxContainer.new()   # `.ttabs`: the 1.5px rule runs under all three
	holder.add_theme_constant_override("separation", 0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if gm else Control.SIZE_SHRINK_BEGIN
	add_child(holder)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(_u * 2.4))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(row)
	var px := roundi(clampf(_u * 0.98, 11, 17))
	for t in TABS:
		var b := Button.new()
		b.flat = true
		b.text = t[1].to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, px, 0.14))
		b.add_theme_font_size_override("font_size", px)
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			var e := StyleBoxEmpty.new()
			e.content_margin_top = 2
			e.content_margin_bottom = _u * 0.85
			b.add_theme_stylebox_override(s, e)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, UiStyle.CREAM_DIM)
		UiStyle.glow(b)
		b.pressed.connect(show_tab.bind(t[0]))
		b.draw.connect(_draw_tab.bind(b, t[0]))
		row.add_child(b)
		_tab_btns[t[0]] = b
	var line := Control.new()   # border-bottom 1.5px rgba(255,246,232,.16), then a 1px shadow
	line.custom_minimum_size = Vector2(0, 2.5)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func():
		line.draw_rect(Rect2(0, 0, line.size.x, 1.5), Color(1, 0.965, 0.91, 0.16))
		line.draw_rect(Rect2(0, 1.5, line.size.x, 1), Color(0.18, 0.118, 0.102, 0.4)))
	holder.add_child(line)
	holder.set_meta("line", line)
	set_meta("tabs_holder", holder)
	var gap := Control.new()   # `.ttabs` margin-bottom 1.5u
	gap.custom_minimum_size = Vector2(0, _u * 1.5)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)


func _draw_tab(b: Button, name: String) -> void:
	var on := name == tab
	b.modulate.a = 1.0 if on else 0.58
	b.add_theme_color_override("font_color", UiStyle.CREAM if on else UiStyle.CREAM_DIM)
	if on:   # `::after`: 2px #FFC98A at bottom -2.5
		b.draw_rect(Rect2(0, b.size.y + 0.5, b.size.x, 2), UiStyle.AMBER)
		b.draw_rect(Rect2(0, b.size.y - 3.5, b.size.x, 10), Color(1, 0.67, 0.35, 0.05))


func _build_pane(t: Array) -> void:
	var pane := VBoxContainer.new()
	pane.add_theme_constant_override("separation", roundi(_u * 0.35))
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if gm else Control.SIZE_SHRINK_BEGIN
	pane.custom_minimum_size.x = minf(470.0, DisplayServer.window_get_size().x * 0.8)
	_body.add_child(pane)
	_panes[t[0]] = pane
	if t[0] == "keys":
		pane.add_child(_key_columns())
	for key in t[2]:
		match key:
			"#full":
				pane.add_child(_toggle_row("Fullscreen", func(): return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, func(on):
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)))
			"#vsync":
				pane.add_child(_toggle_row("Vsync", func(): return GameState.settings.get("vsync", true), func(on):
					GameState.settings["vsync"] = on
					Quality.display()))
			"#fpsshow":
				pane.add_child(_toggle_row("Show FPS", func(): return GameState.settings.get("fps_show", false), func(on):
					GameState.settings["fps_show"] = on
					Quality.display()))
			"#invy":
				pane.add_child(_toggle_row("Invert look", func(): return GameState.settings.get("invY", false), func(on): GameState.settings["invY"] = on))
			"#keeper":
				pane.add_child(_toggle_row("Keeper", func(): return GameState.g.get("keeper", "f") == "m", func(on): GameState.g["keeper"] = "m" if on else "f"))
			_:
				pane.add_child(_slider_row(key))
	if t[0] == "controls":
		var rep := MenuBtn.quiet("Replay tutorial")
		rep.gm = gm
		rep.flush = not gm   # on the title the text lines up with the tabs, the flame hangs outside
		rep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if gm else Control.SIZE_SHRINK_BEGIN
		rep.pressed.connect(func(): replay_tutorial.emit())
		pane.add_child(rep)
		_rows.append(rep)


## The key list: three headed columns, keycaps one width, all in the pixel font.
func _key_columns() -> Control:
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", roundi(_u * 2.4))
	cols.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if gm else Control.SIZE_SHRINK_BEGIN
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for group in KEYS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cols.add_child(col)
		var head := UiStyle.label(UiStyle.PIXEL, 11, UiStyle.AMBER, 0.2, HORIZONTAL_ALIGNMENT_LEFT)
		head.text = group[0].to_upper()
		col.add_child(head)
		var rule := ColorRect.new()
		rule.color = Color(UiStyle.AMBER, 0.35)
		rule.custom_minimum_size.y = 2
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(rule)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 4)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(grid)
		for k in group[1]:
			var cap := UiStyle.kbd(k[0])
			cap.custom_minimum_size.x = 54
			grid.add_child(cap)
			var l := UiStyle.label(UiStyle.PIXEL, 11, UiStyle.CREAM_DIM, 0.06, HORIZONTAL_ALIGNMENT_LEFT)
			l.text = k[1].to_upper()
			grid.add_child(l)
	return cols


func _row_shell(label: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 18)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var px := roundi(clampf(_u * 0.92, 11, 16))
	var l := UiStyle.label(UiStyle.PIXEL, px, UiStyle.CREAM_DIM, 0.1, HORIZONTAL_ALIGNMENT_LEFT)
	l.text = label.to_upper()
	l.modulate.a = 0.78
	l.custom_minimum_size.x = ceilf(9.8 * px)
	r.add_child(l)
	r.set_meta("label", l)
	var pad := MarginContainer.new()   # padding .45u 0: the row is 35px tall at 1280x720
	pad.add_theme_constant_override("margin_top", 0)
	return r


func _slider_row(key: String) -> Control:
	var def := _def(key)
	var holder := MarginContainer.new()
	holder.add_theme_constant_override("margin_top", roundi(_u * 0.45))
	holder.add_theme_constant_override("margin_bottom", roundi(_u * 0.45))
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if gm else Control.SIZE_SHRINK_BEGIN
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := _row_shell(def[0])
	holder.add_child(r)
	var s := TSlider.new()
	s.min_v = def[1]
	s.max_v = def[2]
	s.step = def[3]
	s.custom_minimum_size = Vector2(250, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.set_value_no_signal(_value(key))
	r.add_child(s)
	var px := roundi(clampf(_u * 0.92, 11, 16))
	var out := UiStyle.label(UiStyle.PIXEL, px, UiStyle.AMBER, 0.06, HORIZONTAL_ALIGNMENT_RIGHT)
	out.custom_minimum_size.x = roundf(4.2 * px)
	r.add_child(out)
	_outputs[key] = out
	_sliders[key] = s
	s.changed.connect(func(v):
		GameState.settings[key] = roundi(v) if Quality.ITEMS.has(key) else v
		if key == "gfx":
			Quality.follow_preset()
			_refresh()
		else:
			_paint(key)
			if _sliders.has("gfx"):
				_paint("gfx")
		if key == "gfx" or key == "bright" or key.begins_with("q_"):
			Quality.apply(get_tree())
		elif key == "fps":
			Quality.display()
		settings_changed.emit(key))
	_hook_row(holder, r, s)
	_paint(key)
	return holder


signal settings_changed(key)


func _def(key: String) -> Array:
	if SLIDERS.has(key):
		return SLIDERS[key]
	var item: Array = Quality.ITEMS[key]
	return [item[0], 0.0, item[1].size() - 1.0, 1.0, "item"]


## What a slider shows: a per-effect row left on "follow the preset" shows the preset's pick.
func _value(key: String) -> float:
	if Quality.ITEMS.has(key):
		return Quality.pick(key)
	if key == "q_scale":
		return Quality.scale()
	return float(GameState.settings.get(key, GameState.SETTINGS_DEF.get(key, 1.0)))


func _refresh() -> void:
	for k in _sliders:
		_sliders[k].set_value_no_signal(_value(k))
		_paint(k)


func _paint(key: String) -> void:
	var def := _def(key)
	var v: float = _sliders[key].value
	if def[4] == "item":
		_outputs[key].text = Quality.ITEMS[key][1][roundi(v)].to_upper()
		return
	if def[4] == "q":
		_outputs[key].text = "CUSTOM" if Quality.custom() else Quality.NAMES[roundi(v)].to_upper()
		return
	if def[4] == "fps":
		var f: int = Quality.FPS[roundi(v)]
		_outputs[key].text = "OFF" if f == 0 else str(f)
		return
	_outputs[key].text = ("%d°" % int(v)) if def[4] == "deg" else ("%d%%" % roundi(v * 100.0))


func _toggle_row(label: String, getter: Callable, setter: Callable) -> Control:
	var holder := MarginContainer.new()
	holder.add_theme_constant_override("margin_top", roundi(_u * 0.45))
	holder.add_theme_constant_override("margin_bottom", roundi(_u * 0.45))
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if gm else Control.SIZE_SHRINK_BEGIN
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := _row_shell(label)
	holder.add_child(r)
	var t := TToggle.new()
	t.on = getter.call()
	t.toggled_to.connect(func(on): setter.call(on))
	t.custom_minimum_size = Vector2(46, 24)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cell := Control.new()   # the toggle is `justify-self: start` in a 250px column
	cell.custom_minimum_size = Vector2(250, 24)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(t)
	r.add_child(cell)
	var px := roundi(clampf(_u * 0.92, 11, 16))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(roundf(4.2 * px), 0)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(sp)
	_hook_row(holder, r, t)
	return holder


func _hook_row(holder: Control, r: HBoxContainer, ctl: Control) -> void:
	holder.set_meta("ctl", ctl)
	holder.set_meta("row", r)
	_rows.append(holder)
	ctl.focus_mode = Control.FOCUS_ALL
	ctl.focus_entered.connect(func(): _select(holder))
	holder.draw.connect(func():
		if _sel >= 0 and _rows[_sel] == holder:   # `.trow::before` flame at left -26
			holder.draw_texture_rect(preload("res://assets/ui/flame.svg"), Rect2(r.position.x - 26, holder.size.y * 0.5 - 7.5, 14, 14), false)
			(r.get_meta("label") as Label).modulate.a = 1.0
		else:
			(r.get_meta("label") as Label).modulate.a = 0.78)


func _select(h: Control) -> void:
	_sel = _rows.find(h)
	for r in _rows:
		if r is Control:
			r.queue_redraw()


func _make_back() -> MenuBtn:
	var b := MenuBtn.quiet("Back")
	b.gm = gm
	b.flush = not gm
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if gm else Control.SIZE_SHRINK_BEGIN
	var m := MarginContainer.new()
	var k := UiStyle.kbd("Esc", 9, Vector4(4, 3, 4, 1))   # `.tback kbd`
	k.modulate.a = 0.8
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.position = Vector2((30 if gm else 0) + b.get_theme_font("font").get_string_size("BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + 4 * 0.14 * 13 + 12, 0)
	b.add_child(k)
	b.set_meta("kbd", k)
	b.resized.connect(func():
		k.reset_size()   # outside a container it keeps the first, larger size
		k.position.y = (b.size.y - k.size.y) * 0.5)
	b.pressed.connect(func(): back.emit())
	var sb := b.get_theme_stylebox("normal").duplicate()
	sb.content_margin_right = 30.0 + 36.0
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(s, sb)
	return b


func show_tab(name: String) -> void:
	tab = name
	for k in _panes:
		_panes[k].visible = k == name
	for k in _tab_btns:
		_tab_btns[k].queue_redraw()
	_scroll.scroll_vertical = 0
	_rows.clear()
	for k in _panes[name].get_children():
		if k.has_meta("ctl") or k is MenuBtn:
			_rows.append(k)
	_rows.append(_back_btn)
	_refresh()
	_sel = -1


## Focus the first control of the current tab (the title does this on open).
func focus_first() -> void:
	if _rows.is_empty():
		return
	var f = _rows[0]
	(f.get_meta("ctl") if f.has_meta("ctl") else f).grab_focus.call_deferred()
	_scroll.set_deferred("scroll_vertical", 0)   # following the focus before the first layout would scroll past the top row


func _unhandled_key_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not (e is InputEventKey and e.pressed):
		return
	var step := 0
	if e.keycode in [KEY_UP, KEY_W]:
		step = -1
	elif e.keycode in [KEY_DOWN, KEY_S]:
		step = 1
	if step != 0:
		var i := clampi(maxi(_sel, 0) + step, 0, _rows.size() - 1)
		var f = _rows[i]
		(f.get_meta("ctl") if f.has_meta("ctl") else f).grab_focus()
		get_viewport().set_input_as_handled()


## `input[type=range]` in `.title`/`.gm`: a 4px track filled #E59658 up to the value, a 14px #FFF6E8 thumb with a 2px #2E1E1A border.
class TSlider extends Control:
	signal changed(v)
	var min_v := 0.0
	var max_v := 1.0
	var step := 0.05
	var value := 0.5:
		set(v):
			value = clampf(v, min_v, max_v)
			queue_redraw()
			if not _quiet:
				changed.emit(value)
	var _drag := false
	var _quiet := false

	func set_value_no_signal(v: float) -> void:
		_quiet = true
		value = v
		_quiet = false

	func _p() -> float:
		return (value - min_v) / (max_v - min_v)

	func _set_from_x(x: float) -> void:
		var f := clampf((x - 7.0) / maxf(size.x - 14.0, 1.0), 0.0, 1.0)
		var v := snappedf(min_v + f * (max_v - min_v), step)
		value = v

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			grab_focus()
			if e.pressed:
				_set_from_x(e.position.x)
		elif e is InputEventMouseMotion and _drag:
			_set_from_x(e.position.x)
		elif e is InputEventKey and e.pressed and e.keycode in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
			var d := -1.0 if e.keycode in [KEY_LEFT, KEY_A] else 1.0
			value = snappedf(value + d * step, step)
			accept_event()

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
			queue_redraw()

	func _draw() -> void:
		var y := size.y * 0.5
		draw_rect(Rect2(0, y - 2 + 1, size.x, 4), Color(0.18, 0.118, 0.102, 0.95))   # box-shadow 0 1px 0
		draw_rect(Rect2(-1, y - 3, size.x + 2, 6), Color(0.18, 0.118, 0.102, 0.55), false, 1.0)
		var px := 7.0 + (size.x - 14.0) * _p()
		draw_rect(Rect2(0, y - 2, size.x, 4), Color(1, 0.965, 0.91, 0.24))
		draw_rect(Rect2(0, y - 2, px, 4), Color("#E59658"))
		var sc := 1.18 if has_focus() else 1.0
		if has_focus():
			draw_circle(Vector2(px, y), 14, Color(1, 0.7, 0.39, 0.2))
		var r := Rect2(px - 7 * sc, y - 7 * sc, 14 * sc, 14 * sc)
		draw_rect(r, Color("#2E1E1A"))
		draw_rect(r.grow(-2), UiStyle.CREAM)


## `.ttoggle`: 46x24, radius 6, 2px rgba(255,246,232,.55) border, a 14px knob that slides 22px; on = #C9693A with a #FFC98A border.
class TToggle extends Control:
	signal toggled_to(on)
	var on := false
	var _k := 0.0

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventKey and e.pressed and e.keycode in [KEY_ENTER, KEY_SPACE, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]):
			grab_focus()
			on = not on
			toggled_to.emit(on)
			create_tween().tween_property(self, "_k", 1.0 if on else 0.0, 0.28)
			accept_event()

	func _ready() -> void:
		_k = 1.0 if on else 0.0

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#C9693A") if on else Color(1, 0.965, 0.91, 0.08)
		sb.border_color = UiStyle.AMBER if on else Color(1, 0.965, 0.91, 0.55)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.shadow_color = Color(1, 0.67, 0.35, 0.55) if has_focus() else Color(0.18, 0.118, 0.102, 0.9)
		sb.shadow_size = 8 if has_focus() else 0
		sb.shadow_offset = Vector2(0, 0 if has_focus() else 1)
		sb.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		var r := Rect2(3 + 22 * _k, 3, 14, 14)
		draw_rect(r.grow(2), Color("#2E1E1A"))
		draw_rect(r, UiStyle.CREAM)
