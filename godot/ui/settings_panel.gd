class_name SettingsPanel
extends VBoxContainer
## The settings, shared by the title and the pause menu: what goes inside the panel under "Settings" (ui/pixel_ui.gd). Five
## tabs (Audio, Display, Graphics, Controls, Keys), sliders with a log-slice knob, switches, the key list, "Replay tutorial" and Back.
## Values read and write `GameState.settings`, saved when the panel closes. Text size is 2.0's own (`PixelUi.TEXT_SIZES`).

signal back
signal replay_tutorial

const SLIDERS := {   ## key: [label, min, max, step, kind]
	"master_vol": ["Master", 0.0, 1.0, 0.05, "pct"],
	"music": ["Music", 0.0, 1.0, 0.05, "pct"], "amb": ["Ambience", 0.0, 1.0, 0.05, "pct"], "sfx": ["Effects", 0.0, 1.0, 0.05, "pct"],
	"menu_vol": ["Menu sounds", 0.0, 1.0, 0.05, "pct"],
	"fov": ["Field of view", 55.0, 95.0, 1.0, "deg"], "bob": ["Head bob", 0.0, 1.0, 0.1, "pct"], "snow": ["Snowfall", 0.25, 1.5, 0.05, "pct"],
	"sens": ["Mouse speed", 0.3, 2.5, 0.05, "pct"], "stick": ["Stick speed", 0.3, 2.5, 0.05, "pct"], "gfx": ["Quality", 0.0, 2.0, 1.0, "q"],
	"hud": ["HUD size", 1.0, 2.0, 0.5, "pct"], "bright": ["Brightness", 0.7, 1.4, 0.05, "pct"], "fps": ["Frame cap", 0.0, 4.0, 1.0, "fps"],
	"q_scale": ["Render scale", 0.5, 1.0, 0.05, "pct"],   # the Quality.ITEMS rows are added in _def()
}
const TABS := [["audio", "Audio", ["master_vol", "music", "amb", "sfx", "menu_vol"]], ["display", "Display", ["#res", "#full", "#text", "hud", "#vsync", "#fpsshow", "fps", "bright", "fov", "#calm", "bob"]],
	["graphics", "Graphics", ["gfx", "q_up", "q_scale", "q_shadow", "q_gi", "q_ssao", "q_ssil", "q_ssr", "q_fog", "q_aa", "q_tex", "q_lod", "q_crowd", "snow"]],
	["controls", "Controls", ["sens", "stick", "#rumble", "#invy", "#tap_run", "#tap_pour", "#tap_reel", "#gentle", "#helper"]], ["keys", "Keys", []]]
const KEYS := [   ## the Keys tab: one column per group
	["Moving", [["W", "forward"], ["A", "left"], ["S", "back"], ["D", "right"], ["Shift", "run"], ["Mouse", "look"], ["Space", "jump"], ["C", "crouch"]]],
	["Hands", [["E", "use / click"], ["F", "eat or drink"], ["Q", "switch item"], ["X", "empty hands"], ["G", "drop"]]],
	["Game", [["J", "notebook"], ["M", "map"], ["B", "shop"], ["P", "photo mode"], ["H", "hide UI"], ["Esc", "pause"], ["F11", "fullscreen"]]],
	["Driving", [["E", "get out"], ["V", "view"], ["Q", "wipers"], ["F", "headlights"], ["Z", "signal left"], ["C", "signal right"], ["RMB", "wipe glass"], ["H", "horn"], ["R", "radio"], ["L", "cabin lamp"], ["G", "window"], ["K", "controls"]]]]
const KEYS_AT := {"Driving": "car"}   ## where a group's controller buttons are looked up (Keys.PAD), walking if not here

var tab := "audio"
var _panes := {}
var _rows: Array = []   ## every pickable row, in order
var _sel := -1
var _outputs := {}
var _sliders := {}
var _tab_btns := {}
var _back_btn: MenuBtn
var _full: TToggle
var _res: OptionButton
var _scroll: ScrollContainer
var _body: VBoxContainer

const LABEL_W := 82    ## art pixels: the rows' name, control and value columns
const CTL_W := 112
const OUT_W := 40


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(self, Vector2.ZERO, 3)
	_build_tabs()
	_build_scroll()
	for t in TABS:
		_build_pane(t)
	add_child(PixelUi.gap(3))
	_back_btn = MenuBtn.quiet("Back")
	_back_btn.pressed.connect(func():
		Sfx.play("ui_back")
		back.emit())
	add_child(_back_btn)
	show_tab("audio")


## The tab body scrolls, so Back stays on screen under a long tab.
func _build_scroll() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	_body = PixelUi.fit(VBoxContainer.new(), Vector2(LABEL_W + CTL_W + OUT_W + 40, 0)) as VBoxContainer   # one width, whichever tab shows
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_body)


## Caps the scroll at what the window has left beside the tabs, Back and the panel's frame.
func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	var rest := get_combined_minimum_size().y - _scroll.custom_minimum_size.y + 70.0 * PixelUi.px()
	var h := floorf(minf(_body.get_combined_minimum_size().y, maxf(get_viewport_rect().size.y - rest, 60.0 * PixelUi.px())))
	if _scroll.custom_minimum_size.y != h:
		_scroll.custom_minimum_size.y = h


func _build_tabs() -> void:
	var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 2) as HBoxContainer
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for t in TABS:
		var b := Button.new()
		b.text = t[1]
		b.focus_mode = Control.FOCUS_NONE
		b.theme_type_variation = "PxTab"
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func():
			Sfx.play("ui_card")
			show_tab(t[0]))
		row.add_child(b)
		_tab_btns[t[0]] = b
	add_child(PixelUi.gap(1))


func _build_pane(t: Array) -> void:
	var pane := VBoxContainer.new()
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(pane, Vector2.ZERO, 1)
	_body.add_child(pane)
	_panes[t[0]] = pane
	if t[0] == "keys":
		pane.add_child(_key_columns())
	for key in t[2]:
		match key:
			"#text":
				pane.add_child(_text_row())
			"#full":
				var row := _toggle_row("Fullscreen", func(): return GameState.settings.get("full", false), func(on):
					GameState.settings["full"] = on
					if not on and GameState.settings.get("res", Vector2i.ZERO) == Quality.screen():
						GameState.settings["res"] = Quality.nearest(Quality.sizes(Quality.screen(), false).slice(0, -1), Quality.screen())
					_apply_window())
				_full = row.get_meta("ctl")
				pane.add_child(row)
			"#res":
				pane.add_child(_res_row())
			"#vsync":
				pane.add_child(_toggle_row("Vsync", func(): return GameState.settings.get("vsync", true), func(on):
					GameState.settings["vsync"] = on
					Quality.display()))
			"#fpsshow":
				pane.add_child(_toggle_row("Show FPS", func(): return GameState.settings.get("fps_show", false), func(on):
					GameState.settings["fps_show"] = on
					Quality.display()))
			"#calm":
				pane.add_child(_toggle_row("Steady camera", func(): return GameState.settings.get("calm", false), func(on): GameState.settings["calm"] = on))
			"#tap_run", "#tap_pour", "#tap_reel":   # one press starts it and the next stops it, instead of holding the button
				var job: String = key.substr(1)
				pane.add_child(_toggle_row({"tap_run": "Tap to run", "tap_pour": "Tap to pour", "tap_reel": "Tap to reel"}[job],
					func(): return GameState.settings.get(job, false), func(on): GameState.settings[job] = on))
			"#invy":
				pane.add_child(_toggle_row("Invert look", func(): return GameState.settings.get("invY", false), func(on): GameState.settings["invY"] = on))
			"#rumble":
				pane.add_child(_toggle_row("Rumble", func(): return GameState.settings.get("rumble", true), func(on):
					GameState.settings["rumble"] = on
					Keys.feel("axe_good", null)))
			"#gentle":
				pane.add_child(_toggle_row("Patient guests", func(): return GameState.settings.get("gentle", false), func(on): GameState.settings["gentle"] = on))
			"#helper":
				pane.add_child(_toggle_row("Biscuit's tips", func(): return GameState.settings.get("helper", true), func(on): GameState.settings["helper"] = on))
			_:
				pane.add_child(_slider_row(key))
				if key == "q_tex":   # SmallTextures: maps already loaded keep their size
					pane.add_child(PixelUi.label("  Textures change after a restart", "PxBody"))
	if t[0] == "keys":
		var reset := MenuBtn.quiet("Reset keys")
		reset.pressed.connect(Keys.reset_binds)
		var show := func(): reset.visible = not Keys.pad and not Keys._binds().is_empty()
		pane.add_child(reset)
		Keys.changed.connect(show)
		reset.tree_exiting.connect(func(): Keys.changed.disconnect(show))
		show.call()
	if t[0] == "controls":
		pane.add_child(PixelUi.gap(5))
		var rep := MenuBtn.quiet("Replay tutorial")
		rep.pressed.connect(func(): replay_tutorial.emit())
		pane.add_child(rep)
		_rows.append(rep)


## The key list: headed columns, keycaps one width. A cap that can be changed is pressed, then the new key.
func _key_columns() -> Control:
	var cols := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 12) as HBoxContainer
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for group in KEYS:
		var col := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 3) as VBoxContainer
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cols.add_child(col)
		col.add_child(PixelUi.label(group[0], "PxHead"))
		col.add_child(PixelUi.stitches(false, true))
		var grid := PixelUi.fit(GridContainer.new(), Vector2.ZERO, 3) as GridContainer
		grid.columns = 2
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(grid)
		for k in group[1]:
			var cap := KeyPick.new(k[0], KEYS_AT.get(group[0], "foot"))
			grid.add_child(PixelUi.fit(cap, Vector2(36, 0), -1, true))
			var l := PixelUi.label(k[1], "PxText")
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			grid.add_child(l)
			cap.beside = l
	return cols


## A key cap to press and change. With a controller in hand it shows that button, and hides if there is none.
class KeyPick extends PixelUi.KeyCap:
	var beside: Label:
		set(v):
			beside = v
			paint()
	var _wait := false

	func _init(text: String, place: String) -> void:
		super(text, place)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func():
			if focus_mode == Control.FOCUS_ALL:
				grab_focus())
		focus_exited.connect(func():
			if _wait:
				Keys.listen(Callable())
				_wait = false
			paint())
		focus_entered.connect(paint)

	func paint() -> void:
		super()
		var key := Keys.from_cap(cap)
		var can: bool = not Keys.pad and key > 0 and key not in Keys.FIXED
		focus_mode = Control.FOCUS_ALL if can else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can else Control.CURSOR_ARROW
		if _wait:
			(get_child(0) as Label).text = "press"
		modulate = Color("#FFD98C") if can and has_focus() else Color.WHITE
		if beside:
			visible = not Keys.pad or cap == "Mouse" or Keys.button(key, at) >= 0 and cap not in ["A", "S", "D"]   # one stick, one row
			beside.visible = visible
			if cap == "W":
				beside.text = "walk" if Keys.pad else "forward"

	func _gui_input(e: InputEvent) -> void:
		if _wait or focus_mode != Control.FOCUS_ALL or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e.is_action_pressed("ui_accept")):
			return
		accept_event()
		grab_focus()
		_wait = true
		Sfx.play("ui_wood")
		paint()
		Keys.listen(func(to: int):
			_wait = false
			if to != KEY_NONE:
				Sfx.play("ui_press" if Keys.bind(Keys.from_cap(cap), to) else "ui_no")
			paint())


## A row: its name, its control in one column, its value (or nothing) in the last.
func _row(label: String, ctl: Control, out: Label = null) -> Control:
	var holder := MarginContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := PixelUi.fit(HBoxContainer.new(), Vector2(0, 16), 6) as HBoxContainer
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.add_child(r)
	r.add_child(PixelUi.gap(0))   # keeps the name off the strip's edge
	var name_ := PixelUi.fit(PixelUi.label(label, "PxText"), Vector2(LABEL_W, 0), -1, true) as Control
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(name_)
	var cell := PixelUi.fit(HBoxContainer.new(), Vector2(CTL_W, 0)) as HBoxContainer
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.add_child(ctl)
	r.add_child(cell)
	if out == null:
		out = PixelUi.label("", "PxText")
	r.add_child(PixelUi.fit(out, Vector2(OUT_W, 0), -1, true))
	r.add_child(PixelUi.gap(0))   # keeps the value off the strip's edge
	_hook_row(holder, ctl)
	return holder


## Text size: a button that steps through the sizes, every open menu following at once. (Not a slider: it would move under the mouse.)
func _text_row() -> Control:
	var b := BuyBtn.new()
	var show := func(): b.text = PixelUi.TEXT_SIZES[int(GameState.settings.get("text", 0))]
	show.call()
	b.pressed.connect(func():
		GameState.settings["text"] = (int(GameState.settings.get("text", 0)) + 1) % PixelUi.TEXT_SIZES.size()
		Sfx.play("ui_wood")
		show.call()
		PixelUi.refresh()
		settings_changed.emit("text"))
	var row := _row("Text size", b)
	PixelUi.fit(row.get_child(0), Vector2(0, 22), 6)   # room for the plank on the picked strip
	return row


## The resolution: a list of those this screen can show (Quality.sizes).
func _res_row() -> Control:
	_res = PixelUi.drop_down()
	PixelUi.fit(_res, Vector2(80, 0))
	_res.item_selected.connect(func(i: int):
		GameState.settings["res"] = _res.get_item_metadata(i)
		if i == _res.item_count - 1:   # the screen's own size is fullscreen
			GameState.settings["full"] = true
		Sfx.play("ui_wood")
		_apply_window())
	var row := _row("Resolution", _res)
	PixelUi.fit(row.get_child(0), Vector2(0, 22), 6)   # as Text size
	return row


func _fill_res() -> void:
	var on := Quality.screen()
	var full: bool = GameState.settings.get("full", false)
	var now: Vector2i = GameState.settings.get("res", Vector2i.ZERO)
	if not full and is_inside_tree():
		now = get_tree().root.size   # as it is, also after it was dragged larger
	elif now == Vector2i.ZERO:
		now = on
	now = Quality.nearest(Quality.sizes(on, full), now)
	_res.clear()
	for s: Vector2i in Quality.sizes(on, full):
		_res.add_item("%d x %d" % [s.x, s.y])
		_res.set_item_metadata(_res.item_count - 1, s)
		_res.get_popup().set_item_as_radio_checkable(_res.item_count - 1, false)
		if s == now:
			_res.select(_res.item_count - 1)


func _apply_window() -> void:
	Quality.window()
	Quality.apply(get_tree())
	_refresh()


func _slider_row(key: String) -> Control:
	var def := _def(key)
	var s := TSlider.new()
	s.min_v = def[1]
	s.max_v = def[2]
	s.step = def[3]
	PixelUi.fit(s, Vector2(CTL_W, 11))
	s.set_value_no_signal(_value(key))
	var out := PixelUi.label("", "PxText", HORIZONTAL_ALIGNMENT_RIGHT)
	_outputs[key] = out
	_sliders[key] = s
	s.changed.connect(func(v):
		var changed_value := not is_equal_approx(float(v), _value(key))
		GameState.settings[key] = roundi(v) if Quality.ITEMS.has(key) else v
		if key == "gfx":
			Quality.follow_preset()
			_refresh()
		else:
			_paint(key)
			if _sliders.has("gfx"):
				_paint("gfx")
			if key == "q_up":   # it picks the render scale too
				_sliders["q_scale"].set_value_no_signal(_value("q_scale"))
				_paint("q_scale")
		if key == "gfx" or key == "bright" or key.begins_with("q_"):
			Quality.apply(get_tree())
		elif key == "fps":
			Quality.display()
		settings_changed.emit(key)
		if key in ["master_vol", "menu_vol", "sfx"]:
			Sfx.apply_volumes()
		if changed_value:
			Sfx.play("ui_dial", null, 1.0, 0.92 + 0.16 * s._p()))
	var row := _row(def[0], s, out)
	_paint(key)
	return row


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
		return Quality.scale_picked()
	return float(GameState.settings.get(key, GameState.SETTINGS_DEF.get(key, 1.0)))


func _refresh() -> void:
	_fill_res()
	if _full.on != GameState.settings.get("full", false):   # F11
		_full.on = not _full.on
		_full._k = 1.0 if _full.on else 0.0
	for k in _sliders:
		_sliders[k].set_value_no_signal(_value(k))
		_paint(k)


func _paint(key: String) -> void:
	var def := _def(key)
	var v: float = _sliders[key].value
	if def[4] == "item":
		_outputs[key].text = Quality.ITEMS[key][1][roundi(v)]
		return
	if def[4] == "q":
		_outputs[key].text = "Custom" if Quality.custom() else Quality.NAMES[roundi(v)]
		return
	if def[4] == "fps":
		var f: int = Quality.FPS[roundi(v)]
		_outputs[key].text = "Off" if f == 0 else str(f)
		return
	_outputs[key].text = ("%d°" % int(v)) if def[4] == "deg" else ("%d%%" % roundi(v * 100.0))


func _toggle_row(label: String, getter: Callable, setter: Callable) -> Control:
	var t := TToggle.new()
	t.on = getter.call()
	t.toggled_to.connect(func(on):
		Sfx.play("ui_switch", null, 1.0, 1.08 if on else 0.89)
		setter.call(on))
	PixelUi.fit(t, Vector2(25, 11))
	return _row(label, t)


func _hook_row(holder: Control, ctl: Control) -> void:
	holder.set_meta("ctl", ctl)
	_rows.append(holder)
	ctl.focus_mode = Control.FOCUS_ALL
	ctl.focus_entered.connect(func(): _select(holder))
	holder.draw.connect(func():
		if _sel >= 0 and _sel < _rows.size() and _rows[_sel] == holder:   # gold light on the picked row
			PixelUi.glow_row(holder))


func _select(h: Control) -> void:
	_sel = _rows.find(h)
	for r in _rows:
		if r is Control:
			r.queue_redraw()


func show_tab(name: String) -> void:
	tab = name
	for k in _panes:
		_panes[k].visible = k == name
	for k in _tab_btns:
		_tab_btns[k].theme_type_variation = "PxTabOn" if k == name else "PxTab"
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
	if e.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:   # LB and RB on a controller
		var names := TABS.map(func(t): return t[0])
		Sfx.play("ui_card")
		show_tab(names[posmod(names.find(tab) + (1 if e.keycode == KEY_PAGEDOWN else -1), names.size())])
		focus_first()
		get_viewport().set_input_as_handled()
		return
	if e.keycode in [KEY_UP, KEY_W]:
		step = -1
	elif e.keycode in [KEY_DOWN, KEY_S]:
		step = 1
	if step != 0:
		var i := clampi(maxi(_sel, 0) + step, 0, _rows.size() - 1)
		var f = _rows[i]
		(f.get_meta("ctl") if f.has_meta("ctl") else f).grab_focus()
		get_viewport().set_input_as_handled()


## A trough filled with gold up to the value, and a small knob.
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

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func set_value_no_signal(v: float) -> void:
		_quiet = true
		value = v
		_quiet = false

	func _p() -> float:
		return (value - min_v) / (max_v - min_v)

	func _set_from_x(x: float) -> void:
		var half := 4.5 * PixelUi.px()   # the knob's
		var f := clampf((x - half) / maxf(size.x - half * 2.0, 1.0), 0.0, 1.0)
		var v := snappedf(min_v + f * (max_v - min_v), step)
		value = v

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if _drag and not e.pressed:
				Sfx.play("ui_stop")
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
		var w := size.x / PixelUi.px()
		var x := roundf((w - 9.0) * _p())
		PixelUi.draw_art(self, "glass_groove", Rect2(0, 3, w, 6), 2, 2, 2, 2)
		if x >= 1.0:
			PixelUi.draw_art(self, "groove_fill", Rect2(0, 3, x + 4, 6), 2, 2, 2, 2)
		draw_texture(PixelUi.icon("knob_lit" if has_focus() else "knob"), Vector2(x, 1) * PixelUi.px())


## A carved switch: the log slice slides right and the groove turns green with a tick.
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
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_k = 1.0 if on else 0.0

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		draw_texture(PixelUi.icon("switch_on" if on else "switch_off"), Vector2.ZERO)
		draw_texture(PixelUi.icon("knob_lit" if has_focus() else "knob"), Vector2(1 + roundf(14 * _k), 1) * PixelUi.px())
