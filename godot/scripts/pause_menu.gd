class_name PauseMenu
extends Control
## Esc: freezes the game and shows the pause menu on a paper panel (ui/pixel_ui.gd) over a dark wash: "Night N · 10:00 PM",
## "Paused", Resume, Save game (six saves of your own), Settings, Photo mode, Unstuck (unstuck.gd), Guide, Main menu and Quit game (which asks first). Settings is the shared `SettingsPanel`, every value reading and
## writing `GameState.settings`, saved when you resume. Built by the HUD.

var is_open := false
var qa_away := false   ## tests: a check pauses for a lost window too
var _away := false     ## another window has the player
var _held := false     ## stopped for that without this menu: something else is up (a shop, a talk, the ride in)
var settings_panel: SettingsPanel
var guide: GuideScreen
var sliders: Dictionary:
	get:
		return settings_panel._sliders
var _song: SongSign   ## what is playing, at the top right of the first page
var _main: Control
var _settings: Control
var _quit: Control   ## "Quit the game?"
var _kick: Label
var _skip_tip: KbdLine   ## only while the first night's list is up
var _resume: MenuBtn
var _settings_btn: MenuBtn
var _quit_btn: MenuBtn   ## the one that really quits
var _save: Control       ## "Save game": your own saves, one under another
var _cards: SaveCard.List
var _save_note: Label    ## when tonight cannot be saved as it stands just now: where the save picks up instead
var _over: Control       ## "Save over ...?"
var _over_text: Label
var _over_btn: MenuBtn
var _slot := 0           ## the one being asked about


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused while it shows
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	add_child(UiStyle.veil())
	_main = _view("Paused")   # `#pauseMain`
	_main.get_child(0).set_meta("centred", true)
	PixelUi.fit(_main.get_child(0), Vector2(178, 0))   # wider than its title, for the first night's tip
	var col := _column(_main)
	_kick = PixelUi.label("Paused", "PxHead", HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_kick)
	col.add_child(PixelUi.gap(2))
	_resume = _btn(col, MenuBtn.main("Resume"))
	_resume.pressed.connect(close)
	col.add_child(PixelUi.gap(1))
	_btn(col, MenuBtn.quiet("Save game")).pressed.connect(show_saves)
	_settings_btn = _btn(col, MenuBtn.quiet("Settings"))
	_btn(col, MenuBtn.quiet("Photo mode")).pressed.connect(func():
		close()
		get_tree().call_group("photo_mode", "open"))
	_btn(col, MenuBtn.quiet("Unstuck")).pressed.connect(func():
		close()
		get_tree().call_group("hud", "note", Unstuck.go(get_tree())))
	guide = GuideScreen.new()   # the Guide page (port PR 20)
	var guide_btn := _btn(col, MenuBtn.quiet("Guide"))
	guide_btn.pressed.connect(guide.open)
	add_child(guide)
	var quit := _btn(col, MenuBtn.quiet("Main menu"))
	quit.pressed.connect(func():
		close()
		GameState.save_game()
		get_tree().change_scene_to_file("res://scenes/title.tscn"))
	_skip_tip = KbdLine.new("PxBody")
	_skip_tip.set_text("{T} skip a job · hold {T} skip the first night")
	_btn(col, MenuBtn.quiet("Quit game")).pressed.connect(_ask_quit)
	col.add_child(_skip_tip)
	_settings = _view("Settings")
	settings_panel = SettingsPanel.new()
	_column(_settings).add_child(settings_panel)
	settings_panel.back.connect(show_main)
	settings_panel.settings_changed.connect(func(_k): pass)
	_settings_btn.pressed.connect(func(): show_tab("audio"))
	_quit = _view("")
	var ask := _column(_quit)
	ask.add_child(PixelUi.label("Quit the game?", "PxBody", HORIZONTAL_ALIGNMENT_CENTER))
	ask.add_child(PixelUi.gap(4))
	_quit_btn = _btn(ask, MenuBtn.quiet("Quit"))
	_quit_btn.pressed.connect(func():
		close()
		GameState.save_game()
		get_tree().quit())
	_save = _view("Save game")
	var page := _column(_save)
	_cards = SaveCard.List.new()
	page.add_child(_cards)
	_save_note = PixelUi.label("", "PxBody", HORIZONTAL_ALIGNMENT_CENTER)
	page.add_child(_save_note)
	page.add_child(PixelUi.gap(2))
	_btn(page, MenuBtn.main("Back")).pressed.connect(show_main)
	_over = _view("")
	var sure := _column(_over)
	_over_text = PixelUi.label("", "PxBody", HORIZONTAL_ALIGNMENT_CENTER)
	sure.add_child(_over_text)
	sure.add_child(PixelUi.gap(4))
	_over_btn = _btn(sure, MenuBtn.main("Save here"))
	_over_btn.pressed.connect(func(): keep(_slot))
	_btn(sure, MenuBtn.quiet("Back")).pressed.connect(show_saves)
	show_main()
	for b in find_children("*", "BaseButton", true, false):   # every button in the menu, Settings and Guide clicks
		_clicky(b)
	get_tree().node_added.connect(func(n): if n is BaseButton and is_ancestor_of(n): _clicky(n))   # Guide rows built later


var clicks := 0   ## counted for the check


func _clicky(b: BaseButton) -> void:
	if not b.pressed.is_connected(_click):
		b.pressed.connect(_click)


func _click() -> void:
	clicks += 1
	Sfx.play("ui_press")


## A centred paper panel over the wash; `_column` is the box inside it.
func _view(title: String) -> Control:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := PixelUi.panel(title)
	p.add_child(PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 2))
	c.add_child(p)
	add_child(c)
	return c


func _column(view: Control) -> VBoxContainer:
	return view.get_child(0).get_child(0)


func _btn(col: Control, b: MenuBtn) -> MenuBtn:
	b.size_flags_horizontal = Control.SIZE_FILL
	col.add_child(b)
	return b


func _only(view: Control) -> void:
	for v in [_main, _settings, _quit, _save, _over]:
		v.visible = v == view


## Your own saves. `done`: the one just written.
func show_saves(done := 0) -> void:
	_cards.clear()
	for i in range(1, GameState.KEPT + 1):
		var data := GameState.peek(GameState.kept_path(i))
		var b := SaveCard.make("Save %d" % i, data, SaveCard.picture(GameState.kept_path(i)), "Empty", "Saved" if i == done else "")
		b.pressed.connect(_pick_save.bind(i, data))
		_cards.col.add_child(b)
	_save_note.text = ""
	if NightSave.blocked(get_tree()):
		var was := GameState.night
		_save_note.text = "You will start from %s." % was.clock if int(was.get("night", -1)) == int(GameState.g.night) else "You will start from the beginning of the night."
	_save_note.visible = _save_note.text != ""
	_cards.fit()
	_only(_save)
	_cards.col.get_child(maxi(done, 1) - 1).grab_focus.call_deferred()


func _pick_save(i: int, data: Dictionary) -> void:
	if data.is_empty():
		keep(i)
		return
	_slot = i
	_over_text.text = "Save over %s?" % SaveCard.when(data)
	_only(_over)
	_over_btn.grab_focus.call_deferred()


func keep(i: int) -> void:
	if GameState.keep(i):
		Sfx.play("ui_wood")
		show_saves(i)
	else:
		show_saves()
		_save_note.text = "That did not save. Is the disk full?"
		_save_note.visible = true


func show_main() -> void:
	_only(_main)
	_resume.grab_focus.call_deferred()


func _ask_quit() -> void:
	_only(_quit)
	_quit_btn.grab_focus.call_deferred()


func show_tab(name: String) -> void:
	_only(_settings)
	settings_panel.show_tab(name)
	settings_panel.focus_first()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_away = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = false
		_let_go()
	elif what == NOTIFICATION_EXIT_TREE:
		_let_go()


## The player went to another window: the game waits. Not while it loads, which goes on behind their back and waits when it is done.
func _wait_for_player() -> void:
	if not _away or get_tree().paused or GameState._scratch and not qa_away:
		return
	if Boot.curtain != null or GameState.get_children().any(func(c): return c is LoadingScreen):
		return
	if GameState.ui_open:
		_held = true
		get_tree().paused = true
	else:
		open(true)


func _let_go() -> void:
	if _held:
		_held = false
		get_tree().paused = false


func open(quiet := false) -> void:
	if is_open:
		return
	is_open = true
	if not quiet:
		Sfx.play("ui_book")
	_kick.text = "Night %d · %s" % [int(GameState.g.get("night", 1)), NightClock.clock_text()]   # `Paused · ` + #clockT
	visible = true
	GameState.ui_open = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_skip_tip.visible = GameState.tut_active()
	show_main()


## The night's music plays on while the game is paused: the sign follows it, to the next song or to none.
func _process(_dt: float) -> void:
	_wait_for_player()
	var now := Sfx.now_playing() if is_open and _main.visible and not guide.is_open else ""   # the first page only (Kevin, 2026-12-25)
	if now == (_song.text if _song else ""):
		return
	if _song:
		_song.queue_free()
		_song = null
	if now != "":
		_song = SongSign.new(now, true)
		add_child(_song)
		move_child(_song, 1)   # over the wash, under the panels


func close() -> void:
	if not is_open:
		return
	if guide.is_open:   # the Guide page goes with the menu
		guide.close()
	is_open = false
	Sfx.play("ui_stop", null, 1.1, 0.85)
	visible = false
	GameState.save_settings()
	GameState.ui_open = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("ui_cancel"):
		return
	if is_open and _over.visible:
		Sfx.play("ui_back")
		show_saves()
	elif is_open and not _main.visible:
		Sfx.play("ui_back")
		show_main()
	elif is_open:
		close()
	elif not GameState.ui_open:   # a shop panel or the like takes Esc itself
		open()
	else:
		return
	get_viewport().set_input_as_handled()
