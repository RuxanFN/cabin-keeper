extends Node
## Autoload: the run (`g`, saved) and the night (`n`, saved as night_save.gd has it), as 1.0's `G` and `N` ("Game state" in
## cabin-keeper.html). Also the settings, the key bindings, travel between scenes and whether a menu has the mouse.

## One entry per save format change: MIGRATIONS[i] takes a version i+1 `g` to version i+2, in place.
## The save's version is MIGRATIONS.size() + 1, so adding one bumps it.
var MIGRATIONS: Array[Callable] = [
	func(s: Dictionary): s.hasMap = true,   # 2: the map came to be picked up at the station; whoever was here already has it
	func(s: Dictionary):   # 3: the first night came to have shovelling on its list; whoever was past it goes on where they were
		var w: Dictionary = s.get("wake", {})
		if w.get("keys", false):
			w.shoveled = true,
	func(s: Dictionary):   # 4: the pond came to be frozen over; whoever has fished in it, or has the rod for it, finds it open
		if s.get("hasRod", false) or int((s.get("fish", {}) as Dictionary).get("total", 0)) > 0:
			s.ice = 3
			s.icePick = "back"
			if s.get("learned") is Dictionary:
				s.learned.ice = true,
	func(s: Dictionary): s.rank = Rank.of(Rank.fed(s)),   # 5: the cabin came to have a name and a yard to earn; whoever has fed guests has theirs
	func(s: Dictionary):   # 6: the first night came to have a dead engine on its list; whoever has the car keys already goes on where they were
		var w: Dictionary = s.get("wake", {})
		if w.get("keys", false) or w.get("bought", false):
			w.engine = true,
]

const SETTINGS_DEF := {"master_vol": 1.0, "music": 0.55, "amb": 0.8, "sfx": 0.8, "menu_vol": 0.85, "sens": 1.0, "fov": 68.0, "bob": 1.0, "calm": false, "tap_run": false, "tap_pour": false, "tap_reel": false, "snow": 1.0, "hudOff": false, "gfx": 2,
	"bright": 1.0, "invY": false, "vsync": true, "fps": 0, "slot": 1, "full": false, "res": Vector2i.ZERO, "keys": {}, "stick": 1.0, "rumble": true, "text": 0, "hud": 0.75, "hud75": true, "gentle": false, "helper": true, "car_keys": false, "menu_song": "",   ## 2.0 extras: changed keys (Keys.bind), stick speed, rumble, fullscreen and the resolution (Quality.window; zero until one is picked), gentle mode (guests wait four times as long, Guest.update_needs), brightness, inverted look, vsync, frame cap (Quality.FPS index), save slot, text size (PixelUi.TEXT_SIZES index), HUD size (PixelHud.zoom; `hud75`: the file is from after 75% became the default), the song the menu last opened with (Sfx.menu_songs)
	"fps_show": false, "q_scale": -1.0, "q_shadow": -1, "q_gi": -1, "q_ssao": -1, "q_ssil": -1, "q_ssr": -1, "q_fog": -1, "q_aa": -1, "q_tex": 1, "q_lod": -1, "q_crowd": -1}   ## per-effect graphics (Quality.ITEMS), -1 follows the preset; Med textures at first, as High ones fill an 8 GB card
const SLOTS := 3          ## runs, each saving itself as you play
const KEPT := 6           ## saves you make yourself (pause menu, Save game), which nothing else writes over
const AUTOSAVE := 120.0   ## s of play between autosaves
const CHEATS := "res://scripts/cheats.gd"
const TITLE_SCENE := "res://scenes/title.tscn"
const NIGHT_LEN := 360.0   ## seconds from 8 PM to 5 AM (NightClock.NIGHT_HOURS)
const FINAL_NIGHT := 21

var _check := "--check" in OS.get_cmdline_user_args()
var _scratch := _check or "--parity" in OS.get_cmdline_user_args() or Array(OS.get_cmdline_user_args()).any(func(a: String): return a.begins_with("--qa") or a.begins_with("--perf") or a.contains("shots") or a in ["--cat-motion", "--cat-film", "--car-inspect", "--arrival"])   ## parity, QA, timing and screenshot runs start from a fresh game and never write a real save
var _compiled := false   ## the scripts of the whole game are in (load_ahead)
var dir := "user://check/%d/" % OS.get_process_id() if _scratch else "user://"   ## --check never touches a real save, nor another check's: each run has its own folder, gone when it ends
var save_path := dir + "save.json"
var settings_path := dir + "settings.cfg"

var g := {}          ## the whole run, saved: same keys as 1.0's G
var n := {}          ## this night only, rebuilt by fresh_night()
var night := {}      ## the night in the save (night_save.gd), put back by begin_night()
var settings := {}
var _busy_ahead := false
var ahead := false     ## the road and the town are built, for the menu's drone or the game (load_ahead)
var arriving := false  ## a new game is on its way in: the inn starts with the ride on the train (arrival.gd). Not saved
var ui_open := false   ## true while a panel is up: the player stops walking and looking
signal hour_struck(count: int)   ## the wall clock strikes (port PR 4, night_clock.gd)
signal dawn   ## the night ran out (1.0 endNight)


func _ready() -> void:
	if Boot.is_curtain():   # curtain_show.gd: it only draws, and must leave the saves alone
		load_settings()
		g = fresh_game()
		n = fresh_night()
		set_process(false)
		return
	if _scratch:   # every --check starts from no save, whatever an earlier one with this process id left
		_sweep(dir)
		DirAccess.make_dir_recursive_absolute(dir)
		for d in DirAccess.get_directories_at("user://check"):   # and runs that were killed clear nothing up: a day old, they are over
			if Time.get_unix_time_from_system() - FileAccess.get_modified_time("user://check/" + d) > 86400.0:
				_sweep("user://check/%s/" % d)
	load_settings()
	save_path = slot_path(int(settings.slot))
	Quality.renderer(get_tree().root)
	PixelUi.cursors()
	if not load_game():
		g = fresh_game()
	if "--inn" in OS.get_cmdline_user_args():   # straight into the cabin; the title starts its own (title.gd _go)
		begin_night()
	else:
		n = fresh_night()


func _process(dt: float) -> void:
	NightClock.tick(dt)   # the night clock keeps running between scenes (port PR 4)
	var cs := get_tree().current_scene
	if cs and cs.scene_file_path != TITLE_SCENE and not get_tree().paused and not g.is_empty():
		g.playtime = float(g.get("playtime", 0.0)) + dt   # shown in the title's Saves
		_auto_t += dt
		if _auto_t > AUTOSAVE and not _check and not ui_open and not NightSave.blocked(get_tree()):
			if save_game(false):
				get_tree().call_group("hud", "saved")


## The window's own close button saves too.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not Boot.is_curtain():
		var cs := get_tree().current_scene
		if cs and cs.scene_file_path != TITLE_SCENE and get_tree().get_first_node_in_group("night_flow"):
			save_game(false)


## Tonight, as the save left it, or from its start.
func begin_night() -> void:
	n = fresh_night()
	n.merge(NightSave.back(night), true)
	var kept := _logs()
	if kept and not kept.has("treeHp"):
		n.erase("treeHp")
	n.merge(kept, true)   # as new as `g`; the night in the save can be an older picture (NightSave.blocked)


## The firewood and the logs, which stay as they are from night to night (Christian, 2027-01-01): in hand, on the block, in both holders and
## lying in the yard. Written into `g.logs` with every save and before a new night.
const LOGS := ["wood", "birchWood", "pile", "rack", "log", "blockLog", "logKind", "chops", "gLogs", "pines", "treeHp"]


func keep_logs() -> void:
	var cs := get_tree().current_scene
	if cs and cs.scene_file_path == TITLE_SCENE:   # there `n` may be another save's
		return
	var kept := {"night": 0 if n.get("over", false) else int(g.night)}   # 0: that night is done
	for k in LOGS:
		if n.has(k):
			kept[k] = n[k]
	g.logs = Marshalls.variant_to_base64(kept)   # numbers come back as they were, as in night_save.gd


## What keep_logs kept, for `n`. On a new night the pines that were left standing are whole, and those cut up have grown back.
func _logs() -> Dictionary:
	var kept = Marshalls.base64_to_variant(g.logs) if g.get("logs", "") else {}
	if not kept is Dictionary:
		return {}
	if kept.get("night") != int(g.night):
		kept.erase("treeHp")
		kept["pines"] = (kept.get("pines", []) as Array).map(func(P): return P if P and int(P.lie) > 0 else null)
	kept.erase("night")
	return kept


## 1.0 freshGame(), plus every key 1.0 adds later with `G.x = G.x || ...`, at that default (null where 1.0 starts it unset).
func fresh_game() -> Dictionary:
	return {
		"keepsakes": [], "journal": {}, "regulars": [], "pantry": Pantry.FULL.duplicate(), "trust": 0.2, "kittens": 0, "night": 1, "gifts": {},
		"catName": "Biscuit", "ended": false, "served": 0, "petted": 0, "keys": 0, "coins": 0, "up": {}, "recipe": "soup",
		"earned": 0, "guestsServed": 0, "rank": 0, "starSum": 0, "ratings": 0,
		# set lazily in 1.0
		"arcs": {}, "consts": {}, "crateOrder": 0, "crates": 0, "critics": 0, "curtains": [], "decoAt": {},
		"decor": {"own": {}, "sel": {}}, "fish": {"total": 0, "caught": {}, "golden": 0, "sold": 0}, "fishBag": [], "lineCatch": "",
		"friends": {}, "hasAxe": false, "hasMap": false, "hasRod": false, "hasShovel": false, "ice": 0, "icePick": "", "moss": "", "fenceMended": false, "caseShown": false, "hints": {}, "wear": {}, "wardrobe": [], "keeper": "m" if "--grandson" in OS.get_cmdline_user_args() else "f",
		"kittenNames": [], "learnTries": {}, "learned": {}, "logbook": {}, "mail": [], "mailVisits": 0, "met": {},
		"metNight": {}, "milestones": [], "morningPick": null, "needsMet": 0, "oddMet": {}, "painting": null, "plan": null,
		"plunges": 0, "porchFed": 0, "postcards": [], "potty": [], "quests": {}, "reviews": [], "route": {}, "sale": null, "snow": null,
		"starsSeen": 0, "sword": null, "tutDone": false, "tutReplay": false, "tutStep": 0, "visitGifts": {}, "visitMet": {}, "townMet": {}, "townMetDay": {},
		"wishTaught": {}, "wishTutDone": false,
		"playtime": 0.0,   # 2.0: seconds played, for the title's Saves
		"wake": {}, "shelves": null, "bag": [],   # 2.0: the first night (wake.gd), and a bag of groceries on its way home (shop_basket.gd)
		"food": [], "togo": [],   # 2.0: bought in town, in your hands and to carry home (town_food.gd)
		"logs": "",   # 2.0: the firewood and the logs (keep_logs)
		"gold": {"last": -99, "seen": []},   # the golden guest (golden_guest.gd)
		"rockets": 0,   # fireworks you have not lit yet (fireworks.gd)
		"tipJar": {"n": 0, "size": 0, "due": 0},   # 2.0: the tip jar (tip_jar.gd)
		"tickets": 0, "prizes": {}, "photos": [],   # 2.0: PhotoMode's album, and the arcade's tickets (arcade.gd) and what they bought (id -> count)
	}


## 1.0 freshNight().
func fresh_night() -> Dictionary:
	var tut: bool = g.night == 1 and not g.tutDone
	var fresh := {
		"time": 0.0, "day": day_start(), "fire": 70.0, "cabin": 62.0, "body": 75.0, "wood": 4, "rack": [],   # until there are logs kept from the night before
		"pile": 3 if g.night == 1 else 2, "bowlDish": null, "potDish": null, "turnedAway": 0, "log": false, "veg": null,
		"vegIdx": 0, "potCount": 0, "pot": "empty", "cook": 0.0, "bowls": 0, "bowl": false,
		"blockLog": false, "chops": 0, "drafts": [], "nextDraft": 99999.0 if tut else (110.0 if g.night == 1 else 55.0 + randf() * 30.0),
		"doorOpen": false, "chores": {"fire": false, "soup": false, "cocoa": false, "cookies": false, "door": false, "guest": false},
		"faint": 0.0, "slept": false, "kettle": "empty", "kheat": 0.0, "cup": false, "blanket": false, "lantern": false,
		"dough": false, "oven": "empty", "ovenT": 0.0, "cookies": 0, "cozy": 0.0, "whistleT": 0.0, "treat": null, "bread": "", "breadT": 0.0,
		"pot2": {"state": "empty", "dish": null, "ings": [], "cook": 0.0, "bowls": 0, "readyT": 0.0},
		"readNote": false, "fedFire": false, "chopped": false, "drankCocoa": false, "petted": false, "minFire": 100.0,
		"cozyT": 0.0, "petCount": 0, "drift": 0.0, "driftAt": 0.0, "lateDone": false,
	}
	fresh.merge(_logs(), true)
	return fresh


## 1.0 U(id): has this upgrade been bought.
func has_up(id: String) -> bool:
	return bool(g.get("up", {}).get(id, 0))


## How much the picture may sway, dip, shake and widen with speed: the head bob setting, 0 with "Steady camera" on.
func sway() -> float:
	return 0.0 if settings.get("calm", false) else float(settings.get("bob", 1.0))


func tut_active() -> bool:
	return not g.tutDone and (g.night == 1 or g.tutReplay)


## 1.0 dayStart(): the hour the afternoon starts (20 = 8 PM, no afternoon).
func day_start() -> float:
	return 20.0 if tut_active() else NightClock.WAKE   # 2.0 (Christian): every day after the first starts at 5 AM


func save_version() -> int:
	return MIGRATIONS.size() + 1


## Written through a temp file and a rename, so a crash mid-write leaves the old save whole.
## `picture` false: no new thumbnail, which holds the game up for 50 to 200 ms. For saves in the middle of the action.
func save_game(picture := true) -> bool:
	if Array(OS.get_cmdline_user_args()).any(func(x: String): return x.begins_with("--bake")):   # a bake runs on the real save (what stands in the world is what it bakes) but never writes it
		return true
	get_tree().call_group("snow", "save_snow")   # port PR 5: G.snow is written with every save
	_auto_t = 0.0
	keep_logs()
	night = NightSave.take(get_tree(), night)
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify({"version": save_version(), "g": g, "night": night, "slot": int(settings.slot)}, "\t"))
	var err := f.get_error()
	f.close()
	if err == OK:
		err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path))
	if err != OK:
		push_error("Could not save: %s" % error_string(err))
	elif picture:
		_save_thumb()
	return err == OK


var _thumb_at := -1e9
var _auto_t := 0.0

## A small picture of where you are, beside the save (slot.png), for the title's Saves list. At most every 20 s.
func _save_thumb() -> void:
	var cs := get_tree().current_scene
	if _scratch or cs == null or cs.scene_file_path == TITLE_SCENE or DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _thumb_at < 20.0:
		return
	_thumb_at = now
	# draw one unshown frame with every UI layer off, so the picture is the room and not the menu that saved it
	var layers := get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(c: CanvasLayer): return c.visible)
	for c in layers:
		c.visible = false
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	for c in layers:
		c.visible = true
	if img == null or img.is_empty():
		return
	img.resize(320, roundi(320.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	img.save_png(thumb_path(save_path))


## Slot 1 is the old single save, so an existing save is slot 1. Checks and shots get scratch slots.
func slot_path(i: int) -> String:
	return dir + ("save.json" if i <= 1 else "save-%d.json" % i)


static func thumb_path(path: String) -> String:
	return path.get_basename() + ".png"


func kept_path(i: int) -> String:
	return dir + "kept-%d.json" % i


## A save file without loading it ({g, night, slot}): {} when empty or unreadable.
func peek(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(p))
	return data if data is Dictionary and data.get("g") is Dictionary and data.g.get("night") else {}


## The game as it is now into kept save `i`, and into its own slot.
func keep(i: int) -> bool:
	var own := save_path
	save_path = kept_path(i)
	_thumb_at = -1e9   # always with its picture
	var ok := save_game()
	save_path = own
	return ok and save_game(false)


## Kept save `i` into the slot of the run it was made in, which the title then continues.
func use_kept(i: int) -> bool:
	var from := kept_path(i)
	var data := peek(from)
	if data.is_empty():
		return false
	var slot := clampi(int(data.get("slot", 1)), 1, SLOTS)
	for f in [[from, slot_path(slot)], [thumb_path(from), thumb_path(slot_path(slot))]]:
		if not FileAccess.file_exists(f[0]):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f[1]))   # no picture of its own: not the other save's
			continue
		var tmp: String = f[1] + ".tmp"
		var err := DirAccess.copy_absolute(ProjectSettings.globalize_path(f[0]), ProjectSettings.globalize_path(tmp))
		if err == OK:
			err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(f[1]))
		if err != OK:
			push_error("Could not load the save: %s" % error_string(err))
			return false
	return use_slot(slot)


## Switch the save the title continues and New game writes.
func use_slot(i: int) -> bool:
	settings.slot = clampi(i, 1, SLOTS)
	save_settings()
	save_path = slot_path(int(settings.slot))
	if load_game():
		return true
	g = fresh_game()
	night = {}
	return false


## Like 1.0's `Object.assign(freshGame(), s)`: saved keys win, keys added since come in at their defaults.
## False (and `g` untouched) when there is no usable save.
func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (data is Dictionary and data.get("g") is Dictionary and data.g.get("night")):
		push_warning("Save file unreadable, starting fresh")
		return false
	var v := int(data.get("version", 1))
	if v > save_version():
		push_warning("Save is from a newer version (%d), loading what this one knows" % v)
	var saved: Dictionary = data.g
	for i in range(v - 1, MIGRATIONS.size()):
		MIGRATIONS[i].call(saved)
	var fresh := fresh_game()
	for k in saved:   # JSON reads every number back as a float: whole numbers go back to int where 1.0 starts an int
		if fresh.get(k) is int and saved[k] is float:
			saved[k] = int(saved[k])
	if not saved.has("pantry"):   # from before it was counted thing by thing
		saved["pantry"] = Pantry.from_stock(int(saved.get("stock", 10)))
	for k in saved.pantry:
		saved.pantry[k] = int(saved.pantry[k])
	fresh.merge(saved, true)
	g = fresh
	night = data.night if data.get("night") is Dictionary else {}
	return true


func load_settings() -> void:
	settings = SETTINGS_DEF.duplicate()
	var cf := ConfigFile.new()
	if cf.load(settings_path) != OK:
		return
	for k in SETTINGS_DEF:
		settings[k] = cf.get_value("settings", k, SETTINGS_DEF[k])
	if not cf.has_section_key("settings", "hud75") and settings.hud == 1.0:   # the old default, not a choice (Kevin, 2027-01-02: 100% is too big)
		settings.hud = SETTINGS_DEF.hud
	if not Boot.is_curtain():
		Quality.window()
		Quality.display()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F11 and not Boot.is_curtain():
		settings.full = not settings.full
		Quality.window()
		Quality.apply(get_tree())
		save_settings()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings:
		cf.set_value("settings", k, settings[k])
	var err := cf.save(settings_path)
	if err != OK:
		push_error("Could not save settings: %s" % error_string(err))


## --check: save round-trip, the version and its migrations, and the settings file. Uses the scratch paths.
## Returns "" when all is well, otherwise what failed. Leaves g, settings and the scratch files as it found them.
func self_check() -> String:
	var keep_g := g
	var keep_s := settings
	var fail := ""
	# round-trip: every key survives, ints stay ints, unknown keys are kept
	g = fresh_game()
	g.coins = 37
	g.night = 4
	g.trust = 0.45
	g.up = {"shed": 1}
	g.quests = {"sven": {"s": 1, "st": "active"}}
	g.futureKey = "kept"
	g.tickets = 42
	g.prizes = {"plush": 2}
	save_game()
	g = {}
	if not load_game():
		fail = "save did not load back"
	elif not (g.coins is int and g.coins == 37 and g.night == 4 and is_equal_approx(g.trust, 0.45) and has_up("shed")
			and g.quests.sven.st == "active" and g.futureKey == "kept" and g.catName == "Biscuit"
			and g.tickets is int and g.tickets == 42 and int(g.prizes.plush) == 2
			and g.size() == fresh_game().size() + 1):
		fail = "save round-trip came back as %s" % g
	elif FileAccess.file_exists(save_path + ".tmp"):
		fail = "the temp save file was left behind"
	# version: the file says which; an old save runs the migrations and a missing key is filled in
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if fail == "" and int(data.version) != save_version():
		fail = "save version is %s, expected %d" % [data.version, save_version()]
	if fail == "":
		data.g.erase("catName")
		var f := FileAccess.open(save_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		MIGRATIONS.append(func(s: Dictionary): s.migrated = true)
		var loaded := load_game()
		MIGRATIONS.pop_back()
		if not (loaded and g.get("migrated") and g.catName == "Biscuit"):
			fail = "a version 1 save was not migrated (%s)" % g
	# a save of your own comes back into the slot it was made in, whatever was played there since
	if fail == "":
		var own := save_path
		settings = SETTINGS_DEF.duplicate()
		settings.slot = 2
		save_path = slot_path(2)
		g = fresh_game()
		g.coins = 11
		var made := keep(3)
		g.coins = 99
		save_game()
		settings.slot = 1
		if not made or not use_kept(3) or g.coins != 11 or int(settings.slot) != 2 or save_path != slot_path(2) or peek(kept_path(1)) != {}:
			fail = "a save of your own came back with %s coins in slot %s" % [g.coins, settings.slot]
		for p in [slot_path(2), kept_path(3)]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		save_path = own
		night = {}
	settings = keep_s
	# the picture stands still with "Steady camera" on
	if fail == "":
		settings = SETTINGS_DEF.duplicate()
		var moving := sway()
		settings.calm = true
		if moving != 1.0 or sway() != 0.0:
			fail = "Steady camera leaves the sway at %s" % sway()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	# settings: a changed value comes back, the rest stay at 1.0's defaults
	if fail == "":
		settings = SETTINGS_DEF.duplicate()
		settings.fov = 80.0
		save_settings()
		settings = {}
		load_settings()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
		if settings.fov != 80.0 or settings.music != 0.55 or settings.keys() != SETTINGS_DEF.keys():
			fail = "settings came back as %s" % settings
	g = keep_g
	settings = keep_s
	return fail


## Fade out, the loading screen while the scene loads on a thread, fade in: the title into the game (loading_screen.gd).
## Driving never uses it (world.gd streams the road and town).
## Read the inn, its road and its town on worker threads, each on one (world.gd _stream says why), so the loading screen has less to wait for.
## The title starts it, and the loading screen for whatever nobody has asked for yet; load_threaded_get takes them.
func load_ahead() -> void:
	if DisplayServer.get_name() == "headless":   # its renderer crashes when two threads make meshes at once
		load(CHEATS).install(get_tree())
		return
	# F9 first, and alone: its scripts are most of the game's (so not before the title is up, boot.gd). Two threads compiling scripts
	# that name each other wait for one another for good: the loading screen hung there. So it waits for this too.
	if not _compiled:
		load("res://scripts/loading_screen.gd")   # `travel` may want it meanwhile
		if ResourceLoader.load_threaded_get_status(CHEATS) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(CHEATS)
		while not _compiled and ResourceLoader.load_threaded_get_status(CHEATS) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if not _compiled:
			_compiled = true
			(ResourceLoader.load_threaded_get(CHEATS) as GDScript).install(get_tree())
	for p in ["res://scenes/mountain_inn.tscn", "res://scenes/mountain_road.tscn", "res://scenes/town.tscn"]:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(p, "PackedScene")
	_build_ahead()   # not waited for: the loading screen goes on with whatever is ready


## At the menu, until a game starts to load: the road and the town, then the inn itself, on a worker thread. The menu's drone takes the
## first road and town, so then they are built once more, for the game.
func _build_ahead() -> void:
	if _busy_ahead or get_node_or_null("LoadingScreen"):
		return
	_busy_ahead = true
	ahead = false
	var world: GDScript = load("res://scripts/world.gd")
	var ls: GDScript = load("res://scripts/loading_screen.gd")
	while get_node_or_null("LoadingScreen") == null:
		if world.build_ahead():
			ahead = true
			ls.make_ahead()
		await get_tree().process_frame
	_busy_ahead = false


func _exit_tree() -> void:
	Job.finish_all()   # quitting; an autoload leaves after the scene
	if _compiled:
		load("res://scripts/world.gd").stop()   # the zones built ahead for nobody
		load("res://scripts/loading_screen.gd").drop_ahead()
		load("res://scripts/static_collision.gd").unsort()
	if _scratch:
		_sweep(dir)


## Deletes a check's own folder: its files and its photos. Never anything outside user://check: the real saves lie beside it.
static func _sweep(d: String) -> void:
	if not d.begins_with("user://check/") or not DirAccess.dir_exists_absolute(d):
		return
	for sub in DirAccess.get_directories_at(d):
		_sweep(d + sub + "/")
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d + f)
	DirAccess.remove_absolute(d)


func travel(scene: String) -> void:
	var ls = load("res://scripts/loading_screen.gd").new()   # not by its class name: that would load the whole game before the splash (Sfx._late)
	ls.name = "LoadingScreen"
	ls.target = scene
	add_child(ls)
