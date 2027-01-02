class_name Hands
extends Node
## What the keeper holds, drawn over the world with the mitten arms (1.0 "First-person hands"). Child of the player.
## Own SubViewport and camera so a held axe never pokes into a wall, like 1.0's vmScene. The camera sits at the origin
## looking down -Z, so everything under `_hand` is in view space (1.0's HAND_REST etc. copy over unchanged).
## Hotbar: axe, shovel, rod and lantern, from `g.hasAxe/hasShovel/hasRod` and `n.lantern`; `n.sel` is the held one and
## `n.handsFree` an empty-handed slot (1.0 invItems / syncSel / selectSlot). Wheel or Q cycles, X puts it away, 1-9 pick.

const HAND_REST := Vector3(0.19, -0.21, -0.55)   ## up and in enough that your hands show under what you hold
const AXE_TURN := 0.55   ## rad: carried, the axe is turned so you see its blade, not the back of its head
const HOLDS := {"log": LogToss.CUP, "pinch": MatchStrike.PINCH, "clamp": MatchStrike.CLAMP}   ## what such a hand holds, in the arm's own space (a fist: its `cup`)
const ARM_SCALE := 1.7                           ## held things are drawn a bit larger than life, so the hands are too
const HANDS_APART := 0.18   ## m between the mittens on the axe's handle in a two-handed swing: the left holds its end, the right slides up
const SHOULDER := Vector3(0.24, -0.42, 0.06)      ## your right one, from your eyes (the left is its mirror). Every arm runs dead straight from its hand to it
                                                 ## (Christian, 2026-12-29: "never angled or anything other than straight into where the normal shoulder is"); only the shovel's keep their own
const LEAN := 0.35                               ## how much of the way the hands go in a swing the shoulders go with them
const ARM_SHOULDER := Vector3(0.2, -0.34, 0.08)  ## just below and behind the eye, in view space
const CRANK_AWAY := Vector3(-0.3, -0.38, 0.12)   ## where the left hand comes from to the rod's crank
const ROD_SQUARE := 1.35   ## rad between the rod and the hand on it, where the wrist can give it, ...
const ROD_WRIST := 0.8     ## ... which bends this far at most
const HOLD_LOOK := 0.3   ## rad: looking further down than this, what you hold stays out in front of you (Christian: like real
                         ## life, the arm doesn't follow your eyes down), so it rises up the screen, by at most HOLD_MAX
const HOLD_MAX := 0.4
const CATCH_UP := 0.35     ## rad: how far you can look round with a catch on the line before the rod comes along: up, down and to each side
const CATCH_DOWN := 0.5
const CATCH_TURN := 0.5
const TUCK := Vector2(0.7, 1.1)   ## rad: looking steeply down (from .7 to 1.1) it sinks to the bottom of the view instead,
                                  ## the mittens still in sight: rising further, the mitten arms became long tubes
const TOOLS := ["axe", "shovel", "rod", "lantern"]
const CARRIED := ["bowl", "cup", "log", "veg", "dough", "tray", "cookies", "treat", "blanket"]   ## for the PRs that add them (1.0 CARRIED)
const NAMES := {"wood": "Firewood", "log": "Log to split", "axe": "Axe", "pick": "Pickaxe", "icepick": "Ice pick", "shovel": "Shovel", "rod": "Fishing rod", "lantern": "Lantern"}
## The fists, one for each thickness of handle: mm from its middle to its skin, on the arm's own scale (keeper_arms.py ROUNDS). A hold's `r` is its
## handle's own, in metres as it is drawn; `_make_arm` takes the fist nearest to it and lays the handle where that one closes (`cup`).
const ROUNDS := [3, 6, 9, 11, 13, 17, 22]
## 1.0 SEATS_FP: holds worked out from the model itself, so the mitten closes round the real handle. `part`/`toward` are
## name prefixes, `up` how far up the part's own Y the fist is and `r` how thick the handle is there (both in the model's metres).
const SEATS_FP := {
	"axe": {"part": "Wrap", "up": 0.172, "r": 0.0275},      # the leather-wrapped grip, low on the handle
	"rod": {"part": "RodCork", "up": 0.075, "r": 0.0275},
	"pick": {"part": "PickClay", "up": 0.162, "r": 0.0195},      # the miners' pick (mining.gd)
	"icepick": {"part": "IcePick", "up": 0.118, "r": 0.025},    # Old Halvard's (pond_ice.gd), held the same way
	"lantern": {"part": "LanternBail", "top": true, "r": 0.0095, "shoulder": Vector3(0.58, -0.19, 0.0)},   # the wood on its bail; the arm in from the side, so the sleeve never hides the flame
	"wood": {"part": "SplitPiece", "side": true, "pose": "log"},   # one split piece (LogToss.piece); the hand is turned to it below, the wrist straight (Christian, 2026-12-28)
}

## Kevin's own Tripo models (tripo_items.glb, build_tripo_items.py), used in place of the 1.0 ones of the same name.
const OWN := ["Decor_catbed"]

const LOG_AT := Vector3(-0.12, -0.05, 0.02)   ## a log to split, across you on both palms
const LOG_R := 0.067
const SWUNG := ["axe", "pick", "icepick"]
const BAIL := 0.285        ## m from the lantern's foot to the top of its wire bail
const LANTERN_HELD := Transform3D(Basis(Vector3(0.6556, 0, -0.5411), Vector3(0, 0.85, 0), Vector3(0.5411, 0, 0.6556)), Vector3(-0.02, -0.07, 0.03))   ## a lantern as it hangs in your hand, at rest (`_build`)
const LAMP_THROW := 0.55   ## m its light moves for a lantern swung level
const LAMP_LAYER := 1 << 16   ## the lanterns render here: the light inside one skips it (`lamp_light`), or its own metal burns out white

static var _roots := {}   ## items / extras glTF scenes, instanced once and cloned from
## Carried things other systems add (1.0 CARRIED): key -> {has: Callable() -> bool, build: Callable(hands) -> Node3D,
## name: String}. `build` returns the held model with its mitten arms already placed (use hands._make_arm etc.).
static var carried := {}

const SHOULDER_L := Vector3(-0.55, -0.36, -0.12)
var held_key := ""
var extra := ""      ## a `carried` key held for a moment without being in the hotbar (snowballs.gd)
var job := ""        ## and the prompt for what they do there (car_fix.gd)
var stow := 0.0      ## cooking.gd: 0..1, lowered out of view while your hands are at work over the pot
var _stowed := 0.0             ## and as `_hand` stands now: `stow` may have changed since
var drop := 0.0      ## notebook.gd: what you hold drops out of view while both mittens are on the book (1.0 hand.position.y -= smoother(NB.k) * .5)
var scoop := {}      ## porch_snow.gd sets {t} (already scaled by SCOOP_PACE) while the shovel digs; empty = carried
var axe_pose := {}   ## chopping.gd sets {x, y, z, rx, rz, w} while the axe is raised or swinging; empty = at rest.
                     ## felling.gd's sideways swing adds q (the axe's whole turn) left (0..1, the second hand on the handle) and glint (0..1)
var rod_pose := {}   ## fishing.gd sets what the rod is doing (see rod_anim.gd); empty = carried
var rod: RodAnim = null   ## while the rod is held
var line: LineCatch       ## what hangs on its line
var held: Node3D = null
var _layer: CanvasLayer
var _hand: Node3D
var _cam: Camera3D
var _light: DirectionalLight3D
var _fill: DirectionalLight3D
var _sky: NightSky
var _hearth: OmniLight3D
var _looked: Node = null
var _env: Environment
var _carry_light: OmniLight3D   ## 1.0 carryLight: the held lantern lights the world round the keeper, not the mittens
var _hemi_mat: ShaderMaterial    ## 1.0 vmHemi, as the hands' sky ambient
var brought = null       ## how a HandMove drew the thing it hands over last (Transform3D, hands' view)
var _last_inv: Array = []
var _counted := false    ## what you have was looked through once: nothing of it is new
var _last_keeper := ""
var _swap := 1.0
var _next_swap_sound := 0
var _arms := []          ## every arm made, for `_straighten`
var _grip := {}          ## the axe's arm: {arm, host, at, to_head, arm2}
var _axe_turn := AXE_TURN   ## how far the resting axe is turned in the fist (rad, eased to 0 for a swing)
var _float := 0.0
var _lantern: Swing       ## the held lantern on its bail
var _sway := Vector2.ZERO
var _last_yaw := 0.0
var _t := 0.0
var _hold := 0.0         ## how far what you hold has been left behind as you look down (rad, eased)
var _tuck := 0.0         ## 0..1, how far it is lowered out of view looking steeply down (eased)
var _turn := 0.0         ## and to the side, while a catch hangs on the line (rad)
var _look := Basis()     ## that turn: view space of the body's shoulder (ARM_SHOULDER) for the forearms


## The mitten arms are drawn in their own layer, so a disabled player (driving) has to hide them explicitly.
## `ease`: they sink out of the picture, or come up into it, instead.
func set_shown(on: bool, ease := false) -> void:
	if _layer == null:
		return
	if _sink:
		_sink.kill()
	var low := Vector2(0.0, get_viewport().get_visible_rect().size.y * 0.6)
	if not ease:
		_layer.visible = on
		_layer.offset = Vector2.ZERO
		return
	if on:
		_layer.offset = low
		_layer.visible = true
	_sink = get_tree().create_tween()   # the keeper's own time stands still in the car
	_sink.tween_property(_layer, "offset", Vector2.ZERO if on else low, 0.3 if on else 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	if not on:
		_sink.tween_callback(func(): set_shown(false))


var _sink: Tween


func _ready() -> void:
	clone_item("", false)   # load both model files now, not on the first pick-up
	clone_item("", true)
	clone_item("Item_axe").free()
	var layer := CanvasLayer.new()
	_layer = layer
	layer.layer = -2   # over the 3D world, under the film pass (-1) so grain and grade lie over the mittens too, and the HUD
	add_child(layer)
	add_child(Last.new())
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cont)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # all in here is posed every frame: smoothed too, a thing changing hands was drawn where it had been
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	cont.add_child(vp)
	_env = Environment.new()
	NightSky.three_look(_env)
	_env.glow_enabled = false   # the world's glow pass already blooms what is behind; the mittens are never that bright
	_hemi_mat = ShaderMaterial.new()
	_hemi_mat.shader = load("res://shaders/sky.gdshader")   # only its radiance pass (uHemiTop / uHemiGround) is used here
	var hs := Sky.new()
	hs.sky_material = _hemi_mat
	hs.radiance_size = Sky.RADIANCE_SIZE_32
	_env.sky = hs
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 1.0
	vp.set_meta("env", _env)
	vp.add_to_group("quality_hands")
	Quality.hands(vp, _env)
	_cam = Camera3D.new()
	_cam.environment = _env
	_cam.near = 0.02
	_cam.far = 6.0
	vp.add_child(_cam)
	_light = DirectionalLight3D.new()   # 1.0 vmKey, from the upper left
	_light.rotation = Vector3(-0.9, -0.5, 0)
	_light.shadow_enabled = true   # the tool shades the mitten holding it
	_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_light.directional_shadow_max_distance = 2.0
	_light.shadow_bias = 0.01
	_light.shadow_normal_bias = 0.6
	_light.shadow_blur = 1.5
	vp.add_child(_light)
	_fill = DirectionalLight3D.new()   # a faint cool (outdoors) or warm (in) bounce from below and the other side
	_fill.rotation = Vector3(0.5, 2.4, 0)
	vp.add_child(_fill)
	_hand = Node3D.new()
	vp.add_child(_hand)
	line = LineCatch.new()
	vp.add_child(line)
	_last_yaw = _player_yaw()
	var args := OS.get_cmdline_user_args()
	if "--check" in args:
		add_child(ArmWatch.new())
	if "--hands-shots" in args:
		_shots(args[args.find("--hands-shots") + 1])


## Dev helper: `godot --path godot -- --inn --hands-shots <dir>` holds each tool in turn, saves a screenshot of each, quits.
func _shots(dir: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var player := get_parent() as Node3D

	GameState.g["hasAxe"] = false
	var inn := get_tree().current_scene.get_node_or_null("Inn") as Node3D
	var views := [   # [file, where in the cabin's coordinates, yaw, hold]
		["spot_axe", Vector3(1.2, 0.1, 4.6), PI, ""], ["spot_shovel", Vector3(2.9, 0.1, 5.0), PI + 0.15, ""],
		["wall_axe", Vector3(0.0, 0.1, 3.9), PI, "axe"], ["hearth_axe", Vector3(0.9, 0.1, -0.4), 0.35, "axe"]]
	for v in views:
		if inn == null:
			break
		player.global_position = inn.to_global(v[1])
		player.rotation.y = v[2]
		GameState.g["hasAxe"] = v[3] == "axe"
		GameState.g["hasShovel"] = false
		GameState.n["handsFree"] = v[3] == ""
		for i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(v[0] + ".png"))
	for where in [["out", Vector3(1.2, 0.1, 5.2), PI], ["in", Vector3(0.6, 0.1, 1.0), 0.0]]:   # in the yard and by the hearth (D8)
		if inn:
			player.global_position = inn.to_global(where[1])
			player.rotation.y = where[2]
		for tool in ["axe", "shovel", "rod", "lantern", "wood", ""]:
			GameState.g["hasAxe"] = tool == "axe"
			GameState.g["hasShovel"] = tool == "shovel"
			GameState.g["hasRod"] = tool == "rod"
			GameState.n["lantern"] = tool == "lantern"
			GameState.n["wood"] = 3 if tool == "wood" else 0
			GameState.n["handsFree"] = tool == ""
			if tool == "wood":
				GameState.n["sel"] = "wood"
			for i in 40:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("hands_%s_%s.png" % [where[0], tool if tool != "" else "free"]))
			print("saved hands_", where[0], tool)
	var menu: Node = get_tree().get_first_node_in_group("hud").pause_menu
	menu.open()
	await get_tree().create_timer(1.2, true).timeout   # runs while paused; the song sign is down by then
	get_viewport().get_texture().get_image().save_png(dir.path_join("pause.png"))
	menu.show_tab("graphics")   # the tallest page
	await get_tree().create_timer(0.4, true).timeout
	get_viewport().get_texture().get_image().save_png(dir.path_join("pause_settings.png"))
	menu.close()
	get_tree().quit()


static func _free_roots() -> void:
	for r in _roots.values():
		if r:
			r.free()
	_roots = {}


const SOUP := ["Item_bowl", "Item_spoon"]   ## in clay (blender/build_clay_soup.py)
## The inn's props in clay (blender/build_clay_props.py), in place of the 1.0 models of the same names: file clay_<set>.glb -> its props.
const CLAY := {
	"plant": ["Item_bigplant"],
	"logholder": ["Item_logholder"],
	"cookies": ["Item_cookie_choc", "Item_cookie_choc_b1", "Item_cookie_choc_b2", "Item_cookie_choc_b3", "Item_cookie_choc_b4", "Item_cookie_sugar", "Item_cookie_sugar_b1", "Item_cookie_sugar_b2", "Item_cookie_sugar_b3", "Item_cookie_sugar_b4", "Item_cookie_snick", "Item_cookie_snick_b1", "Item_cookie_snick_b2", "Item_cookie_snick_b3", "Item_cookie_snick_b4", "Item_cookie_ginger", "Item_cookie_ginger_b1", "Item_cookie_ginger_b2", "Item_cookie_ginger_b3", "Item_cookie_ginger_b4", "Item_crumb_choc", "Item_crumb_sugar", "Item_crumb_snick", "Item_crumb_ginger"],
	"parlour": ["Decor_gramophone", "Item_chest"],
	"chores": ["Item_wipecloth", "Cocoa_spill"],
	"pantry": ["Ing_potato", "Ing_carrot", "Ing_onion", "Ing_turnip", "Ing_mushroom", "Ing_corn", "Ing_oats", "Ing_barley", "Ing_honey", "Ing_milk", "Ing_cream", "Ing_cocoa", "Item_mug"],
	"room": ["Up_quiltstack", "Item_quiltbundle", "Decor_frame", "Decor_frame2", "Prop_painting", "Decor_spices", "Decor_books", "Decor_plantTall", "Decor_plantSmall", "Item_coat"],
	"yard": ["Prop_feeder", "Prop_telescope", "Prop_innsign", "Deco_sign", "Prop_mailbox"],
	"potty": ["Prop_portapotty"],
	"coffee": ["Treat_coffee"],
	"cider": ["Treat_cider"],
	"grass": ["Prop_grassA", "Prop_grassB"],
	"bags": ["Carry_basket", "Carry_bear", "Carry_bucket", "Carry_canvas", "Carry_case", "Carry_doctorbag", "Carry_duffel", "Carry_knit", "Carry_mailbag", "Carry_poles", "Carry_satchel", "Carry_suitcase", "Carry_toolbox", "Carry_tube"],
	"keeps": ["Keep_bird", "Keep_globe", "Keep_mouse", "Find_watch", "Find_boot", "Find_bottle", "Deco_sword"],
	"groceries": ["Grocery_basket", "Grocery_flour", "Grocery_oats", "Grocery_carrots", "Grocery_crate", "Grocery_bag", "Grocery_coins", "Wake_match", "Wake_matchbox", "Wake_leaf"],
	"coin": ["Grocery_coin"],
	"keys": ["Wake_keys", "Wake_keyhook"],
	"gifts": ["Gift_coin", "Gift_button", "Gift_bell", "Gift_marble", "Gift_feather", "Gift_scale", "Gift_flower", "Gift_thyme", "Gift_mitten", "Gift_sock", "Gift_dish"],
	"birds": ["Prop_bird", "Prop_pigeon", "Prop_crow"],
	"wood": ["Item_log", "Item_birchlog", "Item_split", "Item_birchsplit", "Item_firewood", "Item_stump"],
	"lanterns": ["Item_lantern", "Drive_lantern"],
	"tools": ["Item_broom", "Item_fishbucket", "Item_thermos", "Item_thermoscup"],
	"shore": ["Pond_rocks1", "Pond_rocks2", "Pond_reedsC", "Pond_log", "Pond_seat", "Pond_creel"],
	"pond": ["Pond_dock2", "Pond_stone1", "Pond_stone2", "Pond_stone3", "Pond_reedsA", "Pond_reedsB", "Pond_stump", "Pond_rack", "Pond_brazier"],
	"drive": ["Drive_sign", "Drive_marker", "Drive_stone1", "Drive_stone2", "Drive_stone3"],
	"kitchen": ["Kitchen_block", "Kitchen_board", "Kitchen_knife"], "chop": ["Heap_oats", "Heap_barley"], "knifehand": ["Item_arm_f_knife", "Item_arm_m_knife"],
	"stove": ["Kitchen_ladle", "Treat_cookieset", "Treat_breadset", "Treat_doughbowl", "Treat_pieset", "Treat_mill", "Treat_drip", "Treat_skillet", "Treat_fork", "Treat_eatfork"],
	"held": ["Item_axe", "Item_shovel"], "journal": ["Item_journal"],
	"snap": ["Prop_fencesnap"], "rowan": ["Drive_rowan1", "Drive_rowan2"],
	"ice": ["Item_icepick", "Ice_shard1", "Ice_shard2", "Ice_shard3"],
}


## The clay model file that holds this prop, "" if it has none.
static func clay_file(name: String) -> String:
	for k in CLAY:
		if name in CLAY[k]:
			return "clay_%s.glb" % k
	return ""


## A named node from the 1.0 models, copied with its own position and rotation cleared (1.0 itemClone / extraClone).
static func clone_item(name: String, extras := false) -> Node3D:
	var animal := name.begins_with("Animal_") or name in ["Prop_hare", "Prop_bullfinch"]   # sculpted, one file each (tools/tripo/animals.py)
	var file := "animals/%s.glb" % name.substr(name.find("_") + 1) if animal else "tripo_items.glb" if name in OWN else "clay_rod.glb" if name == "Item_rod" else "cat_arms.glb" if name.get_slice("_", 3) in ["cradle", "pinch", "clamp", "log", "flat", "book"] or name.get_slice("_", 3).begins_with("round") else "clay_soup.glb" if name in SOUP else "soups.glb" if name.begins_with("Soup_") else "clay_fish.glb" if name.begins_with("Fish_") else clay_file(name) if clay_file(name) != "" else "treats.glb" if name.begins_with("Treat_") else "extras.gltf" if extras else "items.gltf"
	if not _roots.has(file):
		var ps := load("res://assets/models/" + file) as PackedScene
		_roots[file] = ps.instantiate() if ps else null
		if file == "treats.glb":
			InnDress.painted(_roots[file])
		if _roots[file] and _roots.size() == 1:   # never in the tree, so free them at quit or each one leaks its render instances
			(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(_free_roots)
	var root: Node = _roots[file]
	var src: Node3D = root.find_child(name, true, false) if root and name != "" else null
	if src == null:
		return null
	# packed once, then instantiated: duplicate() asks the render thread for each mesh's settings and waits a whole frame for them
	if not src.has_meta("pack"):
		for c in src.find_children("*", "", true, false):
			c.owner = src
		var pack := PackedScene.new()
		pack.pack(src)
		src.set_meta("pack", pack)
	var o := (src.get_meta("pack") as PackedScene).instantiate() as Node3D
	o.transform = Transform3D.IDENTITY
	if name == "Item_lantern":
		glow_lantern(o)
	return o


## A mug is carried a little low and tipped toward you, so you see the drink move in it (liquids.gd).
const MUG_LOW := Vector3(0, -0.045, 0)
const MUG_TIP := 0.2


## A bowl gets the dish's own soup and what floats in it (soups.glb), in the place of the model's; a spoonful takes its colour. Returns the soup's
## mesh, or null. In the frame `o` is made: Liquids takes it over at the end of that.
static func fill_soup(o: Node3D, dish) -> MeshInstance3D:
	var top := o.find_child("SoupTop", true, false) as MeshInstance3D
	if top:
		var own := clone_item("Soup_" + (str(dish) if Recipes.RECIPES.has(dish) else "soup")) as MeshInstance3D
		top.mesh = own.mesh
		(top.get_child(0) as MeshInstance3D).mesh = (own.get_child(0) as MeshInstance3D).mesh
		own.free()
		return top
	var col := Recipes.color(dish)
	var soup: MeshInstance3D = null
	for mi: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m and m.resource_name == "Soup":
				m = m.duplicate()
				m.albedo_color = col
				mi.set_surface_override_material(i, m)
				soup = mi
	return soup


# ---------------------------------------------------------------- inventory and selection (1.0 invItems, syncSel, selectSlot)

func inv_items() -> Array:
	var g: Dictionary = GameState.g
	var a := []
	if g.get("hasAxe"):
		a.append("axe")
	if g.get("hasPick"):   # lent at the mine (crystal_mine.gd)
		a.append("pick")
	if g.get("icePick") == "lent":
		a.append("icepick")
	if g.get("hasShovel"):
		a.append("shovel")
	if g.get("hasRod"):
		a.append("rod")
	if int(GameState.n.get("wood", 0)) > 0:
		a.append("wood")   # split firewood you hold (1.0 invItems): the hearth, the brazier and the fire pit take it
	if GameState.n.get("log"):
		a.append("log")   # a log carried from the woodpile (1.0 invItems)
	if GameState.n.get("lantern"):
		a.append("lantern")
	a.append_array(carried.keys().filter(func(k): return carried[k].has.call()))
	return a


## Something new in your hands: hold it. What you held is gone: hold the next carried thing, or nothing.
func _sync_sel() -> void:
	var n: Dictionary = GameState.n
	var a := inv_items()
	if not _counted:   # a loaded game starts with what the save held, not with the last thing it carries
		_counted = true
		_last_inv = a
	var added := a.filter(func(k): return k not in _last_inv)
	if added.size() > 0:
		n["sel"] = added[-1]
		n["handsFree"] = false
	var sel = n.get("sel")
	if sel and sel not in a:
		var next := a.filter(func(k): return k in CARRIED)
		n["sel"] = next[0] if next.size() > 0 else null
		n["handsFree"] = n.sel == null
	if arms_full():   # whatever was just handed over waits until she is down
		n["handsFree"] = true
	_last_inv = a


## Biscuit, while she is in the keeper's arms (null otherwise, also on your shoulder): both hands are full, so nothing else can be held.
static func cat_in_arms() -> Node3D:
	for c in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("cat"):
		if c.carried and not c.perched:
			return c
	return null


## ... or she is in one and a kitten in the other, on the way home on night 7.
static func arms_full() -> bool:
	return cat_in_arms() != null or LostTrail.tucked()


func select_slot(k) -> void:
	if arms_full():
		return
	var n: Dictionary = GameState.n
	if k == n.get("sel") and not n.get("handsFree", false):
		return
	if k != null and k != n.get("sel") and Time.get_ticks_msec() >= _next_swap_sound:
		_next_swap_sound = Time.get_ticks_msec() + 175
		Sfx.play("slot_cloth")
	n["sel"] = k
	n["handsFree"] = k == null


## The hand as it is with nothing lowering it (`stow`): where a thing on its way into it is going.
func hand_at() -> Transform3D:
	return _hand.global_transform.translated(Vector3.UP * _stowed * 0.5)


## Nothing in your hands: you wake up with them empty (Christian, 2027-01-02). What is carried stays yours, on its slot.
func let_rest() -> void:
	GameState.n["sel"] = null
	GameState.n["handsFree"] = true
	_last_inv = inv_items()


## What a HandMove has brought over is held from this very frame on, just where it is: `was` is how that hand was drawn, `brought` the thing in it, and
## both ease into how they are held. A second hand comes up to it.
func hand_over(key: String, was: Transform3D, left := false) -> void:
	select_slot(key)
	held_key = "~"
	_process(0.0)
	_swap = 1.0
	stow = 0.0
	_process(0.0)
	_pose_held()
	for arm in _held_arms():
		HandEase.into(self, arm, was if (arm.name == &"armL") == left else arm.global_transform.translated(HandEase.LOW))
	var thing := held.get_child(0) as Node3D if held else null
	if thing and thing.has_node(^"Swing"):   # the lantern's hook, which its pendulum turns every frame: what was brought hangs on it
		thing = thing.get_child(0)
	if brought != null and thing and not thing.name.begins_with("arm") and not carried.get(key, {}).has("pose"):
		HandEase.into(self, thing, brought)
	brought = null


## What you hold goes on in a HandMove: gives how the arm that takes it was drawn, for that one's `was`, and the other arm sinks away.
## Call it once the thing is no longer yours (inv_items), and what else you carry comes up instead.
func hand_off(left := false) -> Transform3D:
	var was := Transform3D.IDENTITY
	for arm in _held_arms():
		if (arm.name == &"armL") == left:
			was = arm.global_transform
		else:
			HandEase.off(self, arm)
	held_key = "~"
	_process(0.0)
	return was


func _held_arms() -> Array:
	return held.find_children("arm?", "Node3D", true, false).filter(func(a): return a.visible) if held else []


## Things posed every frame by whoever they belong to (the broom): at once, not first at the hands' middle for a frame.
func _pose_held() -> void:
	if carried.has(held_key) and carried[held_key].has("pose"):
		carried[held_key].pose.call()


## An arm just placed, held straight.
func sleeve(arm: Node3D) -> void:
	var j := arm.get_node_or_null(^"Joints") as FpArm
	if j == null:
		j = FpArm.make(arm)
	j.straight()


## X (or the number of what you hold) puts it away; X again takes back what you last held.
func toggle_hands() -> void:
	if arms_full():
		return
	var n: Dictionary = GameState.n
	if not n.get("handsFree", false):
		n["lastSel"] = n.get("sel")
		select_slot(null)
		return
	var a := inv_items()
	select_slot(n.get("lastSel") if n.get("lastSel") in a else (a[0] if a.size() > 0 else null))


## Empty hands are a slot of their own, so scrolling passes through it.
func cycle_item(d: int) -> void:
	var slots := [null] + inv_items()
	if slots.size() < 2:
		return
	var i := maxi(0, slots.find(null if GameState.n.get("handsFree", false) else GameState.n.get("sel")))
	select_slot(slots[(i + d + slots.size()) % slots.size()])


func held_name() -> String:
	return item_name(held_key)


## The hands' own 3D world (notebook.gd puts the book and its mittens straight under it, in view space).
func view_root() -> Node:
	return _cam.get_parent()


func view_camera() -> Camera3D:
	return _cam


## The hotbar name of a slot: a tool's, or a carried thing's (a String, or a Callable when the name changes with the item).
static func item_name(k: String) -> String:
	if NAMES.has(k):
		return NAMES[k]
	var nm = carried.get(k, {}).get("name", k)
	return nm.call() if nm is Callable else nm


func _unhandled_input(e: InputEvent) -> void:
	if GameState.ui_open:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_item(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_item(1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_X:
				toggle_hands()
			KEY_Q:
				cycle_item(1)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				var a := inv_items()
				var i: int = e.physical_keycode - KEY_1
				if i < a.size():
					select_slot(a[i])


## 1.0 heldKey(): what is in the hands right now ("" for nothing).
func held_key_now() -> String:
	if extra != "":
		return extra
	var n: Dictionary = GameState.n
	var sel = n.get("sel")
	if n.get("handsFree", false) or sel == null or sel not in inv_items():
		return ""
	return sel


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	_t += dt
	_sync_sel()
	_cam.fov = float(GameState.settings.get("fov", 68.0))
	var keeper := "m" if GameState.g.get("keeper", "f") == "m" else "f"
	var key := held_key_now()
	if key != held_key or keeper != _last_keeper:
		if held:
			held.queue_free()
			held = null
		_grip = {}
		rod = null
		rod_pose = {}
		held_key = key
		_swap = 0.0 if key != "" else 1.0
		_last_keeper = keeper
		if key != "":
			held = _build(key)
			if held:
				_hand.add_child(held)
				_dress(held, key)
				_pose_held()
	_swap = minf(1.0, _swap + dt * 4.0)
	var ease := 1.0 - pow(1.0 - _swap, 3.0)
	var yaw := _player_yaw()
	var dyaw := wrapf(yaw - _last_yaw, -PI, PI)
	_last_yaw = yaw
	_sway.x = lerpf(_sway.x, clampf(dyaw * 6.0, -0.08, 0.08), 1.0 - pow(0.001, dt))
	var p := get_parent()
	var bob_amt := GameState.sway()
	var bob: float = p.bob if "bob" in p else 0.0
	var crouch: float = p.crouch if "crouch" in p else 0.0
	_hand.position = Vector3(
		HAND_REST.x + _sway.x + sin(bob * 0.5) * 0.012 * bob_amt,
		HAND_REST.y - (1.0 - ease) * 0.35 + absf(cos(bob * 0.5)) * 0.01 * bob_amt - crouch * 0.02,
		HAND_REST.z)
	var vy: float = p.velocity.y if p is CharacterBody3D and not p.is_on_floor() else 0.0
	_float = lerpf(_float, clampf(vy / Gait.JUMP, -1.0, 1.0) * -0.03, 1.0 - exp(-dt * 11.0))   # in a jump they are left behind a little, then carried up
	_hand.position.y += (_float - (float(p.dip) if "dip" in p else 0.0) * 0.4) * bob_amt
	_stowed = stow
	_hand.position.y -= drop + stow * 0.5
	_hand.rotation = Vector3(0, _sway.x * 1.5, _sway.x * -2.0)
	# Looking down, what you hold stays out in front of you; not while it is at work (chopping, digging, the notebook)
	var pitch: float = p.cam.rotation.x if "cam" in p else 0.0
	var at_work: bool = not axe_pose.is_empty() or not scoop.is_empty() or drop > 0.0 or stow > 0.0 or rod_pose.get("low", false)
	if line.visible and rod_pose.is_empty():   # a catch on the line: the rod stays where it is while you look round at it, and comes along past that or as you walk
		_hold = lerpf(_hold, clampf(-pitch, -CATCH_UP, CATCH_DOWN), 1.0 - exp(-dt * 25.0))
		_turn = clampf(_turn - dyaw, -CATCH_TURN, CATCH_TURN)
		if p is CharacterBody3D and Vector2(p.velocity.x, p.velocity.z).length() > 0.5 and not line.looked_at():
			_turn *= exp(-dt * 1.5)
	else:
		_hold = lerpf(_hold, 0.0 if at_work else clampf(-pitch - HOLD_LOOK, 0.0, HOLD_MAX), 1.0 - pow(0.0005, dt))
		_turn *= exp(-dt * 5.0)
	_tuck = lerpf(_tuck, 0.0 if at_work else smoothstep(TUCK.x, TUCK.y, -pitch), 1.0 - pow(0.0005, dt))
	_look = Basis(Vector3.RIGHT, _hold) * Basis(Vector3.UP, _turn)
	_hand.transform = Transform3D(_look, Vector3.ZERO) * _hand.transform
	_hand.position.y -= _tuck * 0.16   # after the turn, straight down the screen: lowered first, the turn pushed it away and it shrank
	_hand.visible = not GameState.ui_open or held != null
	if held:
		_animate(held_key)
	if rod == null and LineCatch.key() != "" and not GameState.g.get("hasRod"):   # the rod went in the trunk, or back to the bait shop
		line.take()
	var eye := get_viewport().get_camera_3d()
	if eye:
		line.step(dt, eye.get_global_transform_interpolated(), rod.tip.global_position if rod else Vector3.ZERO, rod != null and _hand.visible)
	_light_it()


func _player_yaw() -> float:
	var p := get_parent() as Node3D
	return p.rotation.y if p else 0.0


## Light the hands like the room they're in (1.0 vmHemi / vmKey).
func _light_it() -> void:
	var p := get_parent() as Node3D
	var out := true
	if p:
		var q := p.global_position
		out = not (q.x > -4.15 and q.x < 4.15 and q.z > -3.3 and q.z < 3.15)   # the cabin's walls, in 1.0 coordinates
	var fire: float = float(GameState.n.get("fire", 50.0)) / 100.0
	var hemi := (0.9 if out else 0.7 + fire * 0.7) * NightSky.I2E
	var top := (Color("bcd0ff") if out else Color("ffe2c4")).srgb_to_linear() * hemi
	var ground := Color("2a1d16").srgb_to_linear() * hemi
	_hemi_mat.set_shader_parameter("uHemiTop", Vector3(top.r, top.g, top.b))
	_hemi_mat.set_shader_parameter("uHemiGround", Vector3(ground.r, ground.g, ground.b))
	_light.light_color = Color("cfe0ff") if out else Color("ffc890")
	_light.light_energy = 1.5 * NightSky.I2E
	_fill.light_color = Color("8fa6d8") if out else Color("d98a52")
	_fill.light_energy = 0.25 * NightSky.I2E
	if out and p and get_tree().get_nodes_in_group("shop_basket").any(func(c): return c.indoors(p.global_position)):   # the grocery's lamps, not the moon
		var shop_cam := get_viewport().get_camera_3d()
		_light.light_color = Color("ffe0b4")
		_light.basis = Basis.looking_at((shop_cam.global_basis.inverse() * Basis(Vector3.UP, shop_cam.global_rotation.y) * Vector3(0.3, -1.0, -0.9)).normalized())   # from over your shoulder, whichever way you face: a label is never black
		_light.light_energy *= 1.7
		_fill.light_color = Color("d9a672")
		_fill.light_energy *= 3.0
		_hemi_mat.set_shader_parameter("uHemiTop", Vector3(1.0, 0.76, 0.55) * 1.7 * NightSky.I2E)
	else:
		_follow_world(p, out)
	var cam := get_viewport().get_camera_3d()
	if (held_key == "lantern" or LostTrail.tucked() and GameState.n.get("lantern", false)) and cam:   # or on your belt, a cat in each hand
		if _carry_light == null:
			_carry_light = OmniLight3D.new()
			_carry_light.light_color = Color("FFB15A")
			_carry_light.omni_range = 9.0
			_carry_light.omni_attenuation = 1.6
			_carry_light.top_level = true
			_carry_light.shadow_enabled = true   # it swings, and the shadows with it
			_carry_light.shadow_bias = 0.06
			_carry_light.shadow_caster_mask &= ~(KeeperBody.LAYER | Guest.FACE_LAYER)   # it hangs at your chest: your own body would black out all behind it
			_carry_light.light_cull_mask &= ~LAMP_LAYER
			add_child(_carry_light)
		_carry_light.visible = true
		var swung := _lantern.lean * LAMP_THROW if is_instance_valid(_lantern) else Vector3.ZERO
		_carry_light.global_position = cam.global_position - Vector3(0, 0.3, 0) + cam.global_basis.x * 0.22 + swung
		_carry_light.light_energy = (6.0 if out else 2.5) * (0.92 + sin(Time.get_ticks_msec() / 1000.0 * 9.0) * 0.05) * NightSky.I2E
	elif _carry_light:
		_carry_light.visible = false


## 2.0: the key comes from where the light really is: the hearth inside (its flicker and falloff), the moon or sun outside,
## turned into the hands camera's frame, at 1.0's key strength (1.5, times I2E). The hemi ambient above keeps the mittens from going black.
func _follow_world(p: Node3D, out: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or p == null:
		return
	var scene := get_tree().current_scene
	if scene != _looked:   # look once per scene (the road has no hearth)
		_looked = scene
		_sky = null
		for c in scene.get_children() if scene else []:
			if c is NightSky:
				_sky = c
		_hearth = scene.find_child("Hearth", true, false) as OmniLight3D if scene else null
	var to_cam := cam.global_basis.inverse()
	var dir := Vector3.ZERO   # the way the light travels, in world space
	if not out and _hearth:
		var d := cam.global_position - _hearth.global_position
		dir = d.normalized()
		var near := clampf(1.0 - d.length() / 9.0, 0.0, 1.0)
		var blaze := clampf(_hearth.light_energy / 1.9, 0.3, 1.3)   # fire.gd: (2.2 + fire * 7.2) * flicker * I2E, about 1.9 at full
		_light.light_energy = 1.5 * NightSky.I2E * (0.45 + 0.85 * near * near) * blaze
	elif _sky and _sky.sun:
		dir = -_sky.sun.global_basis.z
		_light.light_color = _sky.sun.light_color
	if dir.length() < 0.5:
		return
	var local := (to_cam * dir).normalized()
	var up := Vector3.UP if absf(local.y) < 0.98 else Vector3.RIGHT
	_light.basis = Basis.looking_at(local, up)


func _animate(key: String) -> void:
	if key in SWUNG:   # at rest the axe breathes a little; chopping.gd poses it while raised or swinging
		var pivot := held.get_node("pivot") as Node3D
		if axe_pose.has("left"):   # felling: it comes round with the arms, never on its own
			_axe_turn = AXE_TURN * (1.0 - float(axe_pose.left))
		else:
			_axe_turn = lerpf(_axe_turn, AXE_TURN if axe_pose.is_empty() else 0.0, 1.0 - exp(-14.0 * get_process_delta_time()))
		(pivot.get_child(0) as Node3D).rotation.y = (PI / 2.0 if key == "axe" else PI) + _axe_turn
		if axe_pose.is_empty():
			_pose_axe(pivot, 0.35 + sin(_t * 2.0) * 0.02)
		else:
			_pose_axe(pivot, float(axe_pose.rx), float(axe_pose.rz), axe_pose.get("q"))
			_hand.position += Vector3(axe_pose.x, axe_pose.y, axe_pose.z) + (axe_pose.get("rise", Vector3.ZERO) as Vector3)
			_glint(float(axe_pose.get("glint", 0.0)))
	elif key == "shovel":
		_animate_shovel()
	elif key == "rod":
		rod.step(get_process_delta_time(), _t, line.pose() if rod_pose.is_empty() and line.visible else rod_pose, _sway.x)
		_crank_arm()
		_rod_arm()
		return
	_follow_grip()


## 1.0 updateViewModel's shovel: carried it bobs a little; digging it goes in along the ground, levers up, swings right and
## turns over to tip the snow off, and comes back (`scoop.t`, run at SCOOP_PACE by porch_snow.gd).
func _animate_shovel() -> void:
	var push := 0.0
	var dip := 0.0
	var lift := sin(_t * 2.0) * 0.015
	var sw := 0.0
	var twist := 0.0
	if not scoop.is_empty():
		var s: float = scoop.t
		if s < 0.14:
			var k := 1.0 - pow(1.0 - s / 0.14, 3.0)
			push = 0.15 * k
			dip = 0.07 * k
			lift = -0.1 * k
		elif s < 0.3:
			var k := _eio((s - 0.14) / 0.16)
			push = 0.15 - 0.09 * k
			dip = 0.07 - 0.1 * k
			lift = -0.1 + 0.26 * k
		elif s < 0.46:
			var k := _eio((s - 0.3) / 0.16)
			push = 0.06
			dip = -0.03 - 0.02 * k
			lift = 0.16 + 0.06 * k
			sw = 0.32 * k
			twist = 0.75 * k
		else:
			var k := _eio(minf(1.0, (s - 0.46) / 0.34))
			var j := 1.0 - k
			push = 0.06 * j
			dip = -0.05 * j
			lift = 0.22 * j
			sw = 0.32 * j
			twist = 0.75 * j
	var lump := held.find_child("lump", true, false) as Node3D if held else null
	if lump:   # 1.0: scooped up as the blade bites (.13), carried, flicked off (.43)
		var s2: float = scoop.get("t", 0.0)
		lump.visible = not scoop.is_empty() and s2 > 0.13 and s2 < 0.43
		var f := clampf((s2 - 0.13) / 0.05, 0.0, 1.0) * clampf((0.43 - s2) / 0.04, 0.0, 1.0)
		var full := lerpf(0.5, 1.25, float(scoop.get("load", 0.7)))   # 2.0: a deep bite heaps the blade, a dusting barely covers it
		lump.scale = Vector3.ONE * full * (0.35 + 0.65 * f)
	_shovel_pose(push, dip, lift, sw, twist)


static func _eio(x: float) -> float:
	return 2.0 * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 2.0) / 2.0


## 1.0 shovelPose: push is straight ahead, lift raises the blade end, swing takes it right, twist turns the scoop over.
## Each mitten rides its spot on the shovel, but its forearm still runs back to its own shoulder.
func _shovel_pose(push: float, dip: float, lift: float, sw: float, twist: float) -> void:
	if not held.has_meta("sgrip"):
		return
	var sp := held.get_node("spivot") as Node3D
	var grip: Vector3 = held.get_meta("sgrip")
	var d: Vector3 = held.get_meta("shaft")
	var q := Quaternion(Vector3.UP, -sw) * Quaternion(d.cross(Vector3.UP).normalized(), -lift) * Quaternion(d, -twist)
	sp.quaternion = q
	sp.position = grip - q * grip
	sp.position.z -= push
	sp.position.y -= dip
	var specs: Array = held.get_meta("arms")
	var shoulders: Array = held.get_meta("shoulders")
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var arm := held.get_node_or_null("armL" if spec.left else "armR") as Node3D
		if arm == null:
			continue
		var p: Vector3 = q * (spec.at as Vector3) + sp.position
		_aim_arm(arm, p, (shoulders[i] as Vector3) - p, q * (spec.along as Vector3), false, ARM_SCALE, null)
		if not arm.has_meta("joints"):
			arm.set_meta("joints", FpArm.make(arm))
		var sh := held.global_transform * (shoulders[i] as Vector3)   # the wrist and elbow bend back to it, so no sleeve ends in view
		var pole := held.global_basis * Vector3(-0.7 if spec.left else 0.7, -0.7, 0.0)
		(arm.get_meta("joints") as FpArm).reach(FpArm.elbow_at(arm.global_transform * Vector3(0, 0, FpArm.WRIST), sh, pole, ARM_SCALE), sh)


# ---------------------------------------------------------------- building what you hold (1.0 buildHeld)

func _build(key: String) -> Node3D:
	var g := Node3D.new()
	g.name = "Held_" + key
	match key:
		"axe":
			var pivot := Node3D.new()
			pivot.name = "pivot"
			g.add_child(pivot)
			var a := clone_item("Item_axe")
			if a == null:
				return null
			a.scale = Vector3.ONE * 0.68
			a.rotation.y = PI / 2.0
			a.position = Vector3(0, -0.1, 0)
			pivot.add_child(a)
			g.position = Vector3(0, -0.02, 0.02)
			pivot.rotation.x = 0.35
		"pick":
			var pivot := Node3D.new()
			pivot.name = "pivot"
			g.add_child(pivot)
			var src: Node = load("res://assets/models/mine_gems.glb").instantiate()
			var pk := src.get_node("PickClay")
			src.remove_child(pk)
			src.free()
			pk.scale = Vector3.ONE * 0.74
			pk.position = Vector3(0, -0.12, 0)
			pivot.add_child(pk)
			g.position = Vector3(0, -0.02, 0.02)
			pivot.rotation.x = 0.35
		"icepick":
			var pivot := Node3D.new()
			pivot.name = "pivot"
			g.add_child(pivot)
			var ip := clone_item("Item_icepick")
			if ip == null:
				return null
			ip.scale = Vector3.ONE * 0.76
			ip.position = Vector3(0, -0.09, 0)
			pivot.add_child(ip)
			g.position = Vector3(0, -0.02, 0.02)
			pivot.rotation.x = 0.35
		"shovel":
			if not _build_shovel(g):
				return null
		"rod":
			var pivot := Node3D.new()
			pivot.name = "rpivot"
			g.add_child(pivot)
			g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # posed every frame: smoothed too, the tip trailed the line that starts there
			var r := clone_item("Item_rod", true)
			if r == null:
				return null
			r.name = "heldRod"
			r.basis = Basis.from_euler(Vector3(-0.5, 0.1, 0.12), EULER_ORDER_XYZ) * Basis.from_scale(Vector3.ONE * 0.62)
			r.position = Vector3(0, -0.1, 0.02)
			pivot.add_child(r)
		"log":
			var o := clone_item("Item_log")
			if o == null:
				return null
			o.scale = Vector3.ONE * 0.62
			o.rotation = Vector3(0.0, 0.16, 0.05)
			o.position = LOG_AT
			g.add_child(o)
			var specs := []
			for s: float in [1.0, -1.0]:   # too thick for a fist: it lies on two open palms, the fingers up its far side
				var d := Vector3(0.30 * s, -0.62, 1.0).normalized()
				var n := (Vector3.UP - d * d.y).normalized()   # the way the palm faces
				specs.append({"at": LOG_AT + o.basis.x.normalized() * 0.078 * s - n * (LOG_R + 0.038), "dir": d, "along": o.basis.x.normalized() * s, "palm_up": true, "pose": "cradle", "left": s < 0.0})
			g.set_meta("arms", specs)
		"wood":
			var fw := LogToss.piece()   # one, whatever you carry (Christian, 2026-12-28)
			fw.name = "Piece"
			fw.transform = LogToss.HOLD
			g.add_child(fw)
		"lantern":
			var l := clone_item("Item_lantern")
			if l == null:
				return null
			glow_lantern(l, 1.2)
			l.scale = Vector3.ONE * 0.85
			var ring := Node3D.new()   # where its bail hangs in the fist: the lantern swings from there
			ring.name = "LanternRing"
			ring.position = Vector3(-0.02, -0.07 + BAIL * 0.85, 0.03)   # held up, so its light is in view
			g.add_child(ring)
			l.position.y = -BAIL * 0.85
			l.rotation.y = 0.69   # its bar square to the arm (SEATS_FP shoulder)
			ring.add_child(l)
			_lantern = Swing.hang(ring, {"length": 0.17, "damp": 1.3, "most": 0.5})
		_:
			return carried[key].build.call(self) if carried.has(key) else null
	return g


## The shovel held to dig: blade out in front and low, scoop up, the shaft rising from the bottom of the screen to the
## D-grip. Points come off the model (ferrule, yoke, grip bar) so the mittens land on the wood.
func _build_shovel(g: Node3D) -> bool:
	var pivot := Node3D.new()
	pivot.name = "spivot"
	g.add_child(pivot)
	var sh := clone_item("Item_shovel")
	if sh == null:
		return false
	sh.name = "shovelModel"
	var local := func(n: String, dflt: Vector3) -> Vector3:
		var o := sh.find_child(n, true, false) as Node3D
		return _rel(o, sh).origin if o else dflt
	var A: Vector3 = local.call("ShovelFerrule", Vector3(0, 0.36, -0.05))
	var B: Vector3 = local.call("ShovelYoke", Vector3(0, 1.02, -0.1))
	var bar_c: Vector3 = local.call("ShovelGripBar", Vector3(0, 1.23, -0.1))
	var s := 0.76
	var grip := Vector3(-0.01, -0.11, 0.1)
	var blade_dir := Vector3(-0.54, -0.13, -0.75).normalized()   # which way the shaft runs from the grip
	var ms := (B - A).normalized()
	var d := -blade_dir                                          # where the model's shaft should point (blade to grip)
	var q0 := Quaternion(ms, d)
	var nrm := q0 * Vector3.BACK
	var up_p := (Vector3.UP - d * Vector3.UP.dot(d)).normalized()   # scoop face up
	var q := Quaternion(d, atan2(nrm.cross(up_p).dot(d), nrm.dot(up_p))) * q0
	sh.quaternion = q
	sh.scale = Vector3.ONE * s
	var P := func(v: Vector3) -> Vector3: return q * (v * s)
	sh.position = grip - (P.call(bar_c) as Vector3)
	pivot.add_child(sh)
	var load_ := clone_item("Item_snowload")   # 1.0 makeShovel: a shovelful of snow, built in Blender in the shovel's own frame
	if load_:
		load_.name = "lump"
		load_.visible = false
		var bed := sh.find_child("ShovelLoad", true, false) as Node3D   # where the snow lies on this blade
		if bed:
			load_.transform = _rel(bed, sh)
		sh.add_child(load_)
	var at := func(v: Vector3) -> Vector3: return (P.call(v) as Vector3) + sh.position
	var bar := q * Vector3.RIGHT
	var low: Vector3 = at.call(A.lerp(B, 0.58))
	var grip_at: Vector3 = at.call(bar_c)
	# each forearm runs back toward its own shoulder, just below and behind the eye; the left elbow out to the side
	var sh_r := ARM_SHOULDER - HAND_REST
	var sh_l := SHOULDER_L - HAND_REST
	g.set_meta("sgrip", grip)
	g.set_meta("shaft", d)
	g.set_meta("shoulders", [sh_r, sh_l])
	g.set_meta("arms", [
		{"at": grip_at, "dir": sh_r - grip_at, "along": bar, "pose": "grip", "r": 0.019 * s, "left": false},
		{"at": low, "dir": sh_l - low, "along": d, "pose": "grip", "r": 0.0205 * s, "left": true}])
	return true


## Mittens for what was just built (1.0 addArms).
func _dress(g: Node3D, key: String) -> void:
	if carried.has(key):
		return
	if g.has_meta("arms"):   # on the held group, not the shovel: the forearms keep reaching back to the shoulders (_shovel_pose)
		for spec in g.get_meta("arms"):
			var a := _make_arm(spec, spec.left)
			if a:
				g.add_child(a)
		return
	var host := (g.get_node("pivot") if g.has_node("pivot") else g.get_node("rpivot") if g.has_node("rpivot") else g) as Node3D
	var S: Dictionary = SEATS_FP[key]
	var spec := _seat_spec(g, host, S)
	if spec.is_empty():
		return
	var arm := _make_arm(spec, false)
	if arm == null:
		return
	if S.has("shoulder"):
		arm.set_meta("own_shoulder", S.shoulder)
	host.add_child(arm)
	if g.has_node("Piece"):   # the wood goes where the mitten closes, not the other way round
		(g.get_node("Piece") as Node3D).transform = LogToss.in_hand(arm.transform)
	else:
		_seat_contact(host, arm, S)
	if spec.get("to_head", false):   # a tool that swings keeps its hand on the grip and its forearm toward the shoulder
		var at: Vector3 = spec.at
		_grip = {"arm": arm, "host": host, "at": at, "to_head": spec.along}
		if key in SWUNG:   # the second hand, only on the handle for a felling swing
			var second := _make_arm(spec, true)
			second.visible = false
			host.add_child(second)
			_grip["arm2"] = second
		elif key == "rod":   # and one for the reel's crank, while you wind
			rod = RodAnim.new(host.get_node("heldRod"), host, at)
			rod.hand = _make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": "pinch"}, true)   # the knob between its fingertips
			rod.hand.visible = false
			g.add_child(rod.hand)
			arm.set_meta("joints", FpArm.make(arm))   # its wrist turns with the rod (_rod_arm)


## The light that stands for a lantern's flame: it lights the world round it, not the lantern itself.
static func lamp_light(l: OmniLight3D) -> void:
	l.light_cull_mask &= ~LAMP_LAYER


## Lights a storm lantern or a driveway one `k` bright, or puts it out (0: no flame, its glass dark). `clone_item` gives the storm lantern lit.
static func glow_lantern(o: Node3D, k := 1.0) -> void:
	var post := o.find_child("LampBody", true, false) != null   # Drive_lantern: a candle, half as big again
	var phase := randf() * 50.0
	for mi: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
		if post and not mi.name in ["LampBody", "LampPane", "LampFlame"]:
			continue
		if mi.layers != LAMP_LAYER:
			mi.layers = LAMP_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := ShaderMaterial.new()
		look.set_shader_parameter("phase", phase)
		look.set_shader_parameter("level", k)
		look.set_shader_parameter("foot", Vector3(-0.56, 1.593, 0.0) if post else Vector3(0.0, 0.074, 0.0))
		look.set_shader_parameter("size", 1.5 if post else 1.0)
		match str(mi.name):
			"LanternFlameMesh", "LampFlame":
				look.shader = preload("res://shaders/lantern_flame.gdshader")
				mi.material_override = look
				mi.visible = k > 0.0
			"LanternGlobe", "LampPane":
				look.shader = preload("res://shaders/lantern_glass.gdshader")
				look.set_shader_parameter("shines", 0.0 if post else 1.0)   # flat panes: one would light up whole
				mi.material_override = look
			"LanternBody", "LampBody":
				look.shader = preload("res://shaders/lantern_warm.gdshader")
				look.set_shader_parameter("paint", (mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
				mi.material_overlay = look if k > 0.0 else null


# ---------------------------------------------------------------- the arms (1.0 makeArm, aimArm, gripFrame, seatSpec)

## Transform of `n` in the frame of `top` (null: all the way up). Works before the nodes are in the tree.
static func _rel(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != top:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


## The mittens' and sleeves' cloth (keeper_arms.py's knit textures): a fabric sheen at grazing angles, the knit's
## normal map at full strength so the stitches catch the key light, and anisotropic filtering so the knit stays sharp
## along the forearm. Leather (no texture) gets a soft waxy highlight instead.
const CLOTH := ["MittKnitRed", "SleeveKnitGreen", "MittRibRed", "MittRibDark", "CuffCream", "CuffStripeRed", "CuffDark", "SleeveWoolRed"]


static func cloth(c: BaseMaterial3D) -> void:
	c.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if c.resource_name in CLOTH:
		c.rim_enabled = true
		c.rim = 0.45
		c.rim_tint = 0.65
		if c.normal_enabled:
			c.normal_scale = 1.1
	elif c.resource_name == "MittLeather":
		c.rim_enabled = true
		c.rim = 0.15
		c.rim_tint = 0.3
		c.metallic_specular = 0.6
		c.roughness = 0.45


func _make_arm(spec: Dictionary, left: bool) -> Node3D:
	var keeper := "m" if GameState.g.get("keeper", "f") == "m" else "f"
	var k: float = spec.get("scale", ARM_SCALE) if spec.get("scale") != null else ARM_SCALE
	var pose: String = spec.pose
	var r := 0.0
	if pose == "grip":
		r = round_for(spec.get("r", 0.009 * k), k)
		pose = "round%d" % roundi(r * 1000.0)
	var m := clone_item("Item_arm_%s_%s" % [keeper, pose])
	if m == null:
		return null
	if r > 0.0:
		m.set_meta("cup", Vector3(0, -0.0125 - r, -0.002))   # where its handle runs, along x (keeper_arms.py round_cup)
	for mi in m.find_children("*", "MeshInstance3D", true, false):   # both sides drawn: the left arm is a mirror
		var inst := mi as MeshInstance3D
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in inst.mesh.get_surface_count():
			var mat := inst.get_active_material(i)
			if mat is BaseMaterial3D:
				var c := mat.duplicate() as BaseMaterial3D
				c.cull_mode = BaseMaterial3D.CULL_DISABLED
				Wardrobe.dye_arm(c)   # the sleeves are the keeper's coat, the mittens the body's: as the wardrobe has them
				cloth(c)
				inst.set_surface_override_material(i, c)
	var d := (spec.dir as Vector3).normalized()
	var at: Vector3 = spec.at
	if spec.get("to_head", false):
		var q := Quaternion(_grip_frame(spec.along, d, 0.0))
		m.quaternion = q
		m.position = at - q * ((m.get_meta("cup") as Vector3) * k)
	elif spec.has("along"):
		_aim_arm(m, at, d, spec.along, bool(spec.get("palm_up", false)), k, spec.get("back"))
	else:
		m.quaternion = Quaternion(Vector3.BACK, d) * Quaternion(Vector3.BACK, float(spec.get("roll", 0.0)))
		m.position = at
	m.scale = Vector3(-k if left else k, k, k)
	m.name = "armL" if left else "armR"
	if pose in HOLDS:
		m.set_meta("hold", HOLDS[pose])
	_arms.append(m)
	return m


## The fist nearest to a handle `r` m thick to its middle, on an arm drawn `k` times its size: how thick its own is, unscaled.
static func round_for(r: float, k: float) -> float:
	var best: int = ROUNDS[0]
	for n: int in ROUNDS:
		if absf(n * 0.001 - r / k) < absf(best * 0.001 - r / k):
			best = n
	return best * 0.001


## A hand on a handle: the mitten at `at`, its forearm back along `dir`, the handle (`along`) across the palm. A fist takes its handle square,
## the arm swinging round to it: slanting, it would come out through the back of the mitten.
func _aim_arm(m: Node3D, at: Vector3, dir: Vector3, along: Vector3, palm_up: bool, k: float, back) -> void:
	var d := dir.normalized()
	if m.has_meta("cup"):
		var l := along.normalized()
		d = (d - l * d.dot(l)).normalized()
	var qq := Quaternion(Vector3.BACK, d)
	var a := (along - d * along.dot(d)).normalized()
	var x := qq * Vector3.RIGHT
	var ang := atan2(x.cross(a).dot(d), x.dot(a))
	var r := Quaternion(d, ang)
	var up := r * (qq * Vector3.UP)
	var flip := (up.dot(back) < 0.0) if back != null else ((up.y < 0.0) != palm_up)   # back of the hand up (palm up when carrying from below)
	if flip:
		r = Quaternion(d, ang + PI)
	var rot := r * qq
	# The whole basis, scale included: on the mirrored left arm (scale.x < 0) setting `quaternion` made Godot re-read its
	# scale as (-k, -k, -k), so every frame after the first the left mitten turned upside down off the shovel shaft.
	m.basis = Basis(rot) * Basis.from_scale(Vector3(-k if m.basis.determinant() < 0.0 else k, k, k))
	m.position = at - m.basis * (m.get_meta("cup") as Vector3) if m.has_meta("cup") else at + (rot * Vector3.UP) * (-0.01 if palm_up else 0.015) * k


## A fist on a tool handle, thumb toward the working end, the handle straight through the curl, the forearm running back
## toward the shoulder. `prev` ({z}) keeps the forearm's side through the narrow spot where the handle points at you.
static func _grip_frame(to_head: Vector3, to_shoulder: Vector3, wrist := 0.0, prev = null) -> Basis:
	var A := to_head.normalized()
	var Z := to_shoulder.normalized()
	var hold := 0.0
	if prev != null and prev.has("z"):
		hold = 1.0 - clampf((Z.cross(A).length() - 0.12) / 0.4, 0.0, 1.0)
	Z = (Z - A * ((1.0 - wrist) * Z.dot(A))).normalized()
	if hold > 0.0:
		Z = Z.lerp(prev.z, hold * hold * (3.0 - 2.0 * hold)).normalized()
	if prev != null:
		prev["z"] = Z
	var X := -(A - Z * A.dot(Z)).normalized()   # thumb (-X) toward the head
	return Basis(X, Z.cross(X), Z)


## The meshes of a held model's part: 1.0 matched the mesh's own name as well as its node's (Three names a mesh object
## after its glTF mesh), so the firewood's Split0-2 nodes are found by their mesh, (items_)SplitWood.
static func _parts(host: Node3D, prefix: String) -> Array:
	var out := []
	for m in host.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if String(mi.name).begins_with(prefix) or (mi.mesh and (mi.mesh.resource_name.begins_with(prefix) or mi.mesh.resource_name.contains("_" + prefix))):
			out.append(mi)
	return out


func _box(host: Node3D, prefix: String) -> AABB:
	var box := AABB()
	var first := true
	for m in _parts(host, prefix):
		var mi := m as MeshInstance3D
		var b: AABB = _rel(mi, host) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Where a mitten goes on `host` (the tool's pivot) for hold `S`: the part's centre, which way the handle runs, and the
## forearm toward the right shoulder.
func _seat_spec(g: Node3D, host: Node3D, S: Dictionary) -> Dictionary:
	var B := _box(host, S.part)
	if B.size == Vector3.ZERO:
		return {}
	var c := B.get_center()
	var sz := B.size
	var at: Vector3
	var along: Vector3
	var back = null
	if S.get("upright", false):   # a mug: round the handle's outer bar, its top and bottom showing above and below the fingers
		at = c
		along = Vector3.UP
		if S.has("backDir"):
			back = (S.backDir as Vector3).normalized()
		if S.has("body"):
			var out := c - _box(host, S.body).get_center()
			out.y = 0.0
			at += out.normalized() * sz.x * 0.32
	elif S.has("up"):   # the tool stands along its part's own Y
		var own := _rel(_parts(host, S.part)[0], host)
		at = own * Vector3(0, S.up, 0)
		along = own.basis.y.normalized()
	elif S.has("toward"):
		along = (_box(host, S.toward).get_center() - c).normalized()
		at = c + along * (-(S.at - 0.5) * sz.length() * 0.5)
	elif S.get("top", false) or S.get("side", false):
		# a ray at the part (down onto a handle's top, or in from the right onto a log's side) finds the real surface
		var side: bool = S.get("side", false)
		var from := Vector3(B.end.x + 0.3, c.y - sz.y * 0.1, c.z + sz.z * 0.08) if side else Vector3(c.x, B.end.y + 0.3, c.z)
		var dir_l := Vector3.LEFT if side else Vector3.DOWN
		var hit = _ray_part(host, S.part, from, dir_l)
		at = hit if hit != null else (Vector3(B.end.x, c.y, c.z) if side else Vector3(c.x, B.end.y, c.z))
		if side:
			at.x += 0.018   # the fist's middle just outside the bark, fingers round it
			along = Vector3.UP if sz.y >= sz.z else Vector3.BACK
			if g.has_node("Piece"):   # firewood slants across the hand: turned about the forearm to close round it, thumb up
				var piece := (g.get_node("Piece") as Node3D).transform
				along = piece.basis.x.normalized()
				at = piece * LogToss.GRIP
				back = Vector3.RIGHT
		else:
			along = Vector3.RIGHT if sz.x >= sz.z else Vector3.BACK
			if S.has("r"):   # a bail, across its own X: the hit is on its skin
				var own := _rel(_parts(host, S.part)[0], host)
				at.y -= S.r * own.basis.y.length()
				along = own.basis.x.normalized() if sz.x >= sz.z else own.basis.z.normalized()
	else:
		at = Vector3(c.x, B.position.y - 0.006, c.z)
		along = Vector3.RIGHT if sz.x >= sz.z else Vector3.BACK
	# In the held group's frame, as 1.0 (it dressed the group before parenting it); the group is already under the camera here.
	var sh_pt: Vector3 = _rel(host, g.get_parent() as Node3D).affine_inverse() * (S.get("shoulder", ARM_SHOULDER) - HAND_REST)
	var spec := {"at": at, "dir": S.armDir if S.has("armDir") else sh_pt - at, "along": along, "pose": S.get("pose", "grip"), "palm_up": false}
	if back != null:
		spec["back"] = back
	if S.has("scale"):
		spec["scale"] = S.scale
	if S.has("r"):
		spec["r"] = S.r * _rel(_parts(host, S.part)[0], host).basis.y.length()
	if S.has("toward") or S.has("up"):
		spec["to_head"] = true
	return spec


## The nearest hit of a ray (host frame) on the meshes named `prefix*` under `host`, or null.
func _ray_part(host: Node3D, prefix: String, from: Vector3, dir: Vector3):
	var best = null
	var bd := INF
	for m in _parts(host, prefix):
		var mi := m as MeshInstance3D
		var xf := _rel(mi, host)
		var f := mi.mesh.get_faces()
		for i in range(0, f.size() - 2, 3):
			var h = Geometry3D.ray_intersects_triangle(from, dir, xf * f[i], xf * f[i + 1], xf * f[i + 2])
			if h != null and from.distance_to(h) < bd:
				bd = from.distance_to(h)
				best = h
	return best


## Last step: push the mitten straight at the part until it's touching (no gap, not sunk in). A fist lies right already.
func _seat_contact(host: Node3D, arm: Node3D, S: Dictionary) -> void:
	if arm.has_meta("cup"):
		return
	var mitt: MeshInstance3D = null
	for m in arm.find_children("*Mitt", "MeshInstance3D", true, false):
		mitt = m
	if mitt == null:
		return
	var mb: AABB = _rel(mitt, host) * mitt.get_aabb()
	var mc := mb.get_center()
	var best := Vector3.ZERO
	var bd := INF
	for m in _parts(host, S.part):
		var mi := m as MeshInstance3D
		var xf := _rel(mi, host)
		var f := mi.mesh.get_faces()
		for i in range(0, f.size() - 2, 3):
			var q := _closest_on_tri(mc, xf * f[i], xf * f[i + 1], xf * f[i + 2])
			var dd := q.distance_to(mc)
			if dd < bd:
				bd = dd
				best = q
	if bd == INF:
		return
	var want := minf(mb.size.x, minf(mb.size.y, mb.size.z)) * (0.12 if S.get("side", false) else 0.42)   # a handle meets the mitten's surface; a log sits deep in the fist
	arm.position += (best - mc).normalized() * (bd - want)


static func _closest_on_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)


# ---------------------------------------------------------------- poses (1.0 applyAxePose, turnAboutGrip, followGrip)

## Tip the axe about the hand's grip, so the fist stays put while the tool turns in it.
func _pose_axe(pivot: Node3D, rx: float, rz := 0.0, q = null) -> void:
	pivot.quaternion = q if q != null else Quaternion(Basis.from_euler(Vector3(rx, 0, rz), EULER_ORDER_XYZ))
	if _grip.is_empty():
		return
	if not _grip.has("base"):
		_grip["base"] = Quaternion(Vector3.RIGHT, 0.35) * (_grip.at as Vector3)
	pivot.position = (_grip.base as Vector3) - pivot.quaternion * (_grip.at as Vector3)


## The ground edge of the axe catches the light, 0..1 (a felling swing drawn right back).
func _glint(k: float) -> void:
	if not held.has_meta("edge"):
		var edge: StandardMaterial3D = null
		for mi in held.find_children("AxeHead*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i) as StandardMaterial3D
				if m and m.resource_name.begins_with("Edge"):
					edge = m.duplicate()
					edge.emission_enabled = true
					edge.emission = Color(1.0, 0.86, 0.6)
					mi.set_surface_override_material(i, edge)
		held.set_meta("edge", edge if edge else false)   # a null would not be kept
	var e = held.get_meta("edge")
	if e:
		e.emission_energy_multiplier = k * 3.0


## Same spot on the handle whatever the tool is doing; the forearm runs back to the elbow, the upper arm to its shoulder.
## `axe_pose.turn` (rad) is how far the shoulders have turned to the right with the swing.
func _follow_grip() -> void:
	if _grip.is_empty():
		return
	var turn := Basis(Vector3.UP, -float(axe_pose.get("turn", 0.0)))
	var at: Vector3 = _grip.at
	var k: float = axe_pose.get("left", 0.0)   # the left mitten comes onto the handle and the right one slides up it
	var lean := Vector3(axe_pose.x, axe_pose.y, axe_pose.z) * LEAN * k if k > 0.0 else Vector3.ZERO
	if axe_pose.has("rise"):   # splitting a log (chopping.gd): one hand, and the whole arm goes up with it
		lean += axe_pose.rise
		k = 0.0
	_grip_arm(_grip.arm, at + (_grip.to_head as Vector3).normalized() * HANDS_APART * k, turn, lean, false, 0.0)
	var second: Node3D = _grip.get("arm2")
	if second == null:
		return
	second.visible = k > 0.02
	if second.visible:
		_grip_arm(second, at, turn, lean, true, (1.0 - k) * 0.35)


## The left hand on the reel's crank, going round with its knob; it comes up from below the view and drops back when it lets go.
func _crank_arm() -> void:
	var k := smoothstep(0.0, 1.0, rod.crank)
	rod.hand.visible = k > 0.02
	if not rod.hand.visible:
		return
	var sh := _look * (SHOULDER * Vector3(-1, 1, 1))
	var at := rod.knob.global_position + _look * CRANK_AWAY * (1.0 - k)
	var inv := held.global_transform.affine_inverse()
	var z := (sh - at).normalized()
	var y := _look * Vector3(0, 1, 0.4)   # the back of the hand, up and a little toward you
	y = (y - z * y.dot(z)).normalized()
	rod.hand.basis = inv.basis * Basis(y.cross(z), y, z) * Basis.from_scale(Vector3(-ARM_SCALE, ARM_SCALE, ARM_SCALE))
	rod.hand.position = inv * at - rod.hand.basis * MatchStrike.PINCH


## The right hand on the rod: the sleeve runs straight to the shoulder and the wrist turns the fist with the cork, which else came out
## through the knuckles wherever the rod points along the arm.
func _rod_arm() -> void:
	var arm: Node3D = _grip.arm
	var host: Node3D = _grip.host
	var sh := _look * SHOULDER
	var at := host.global_transform * (_grip.at as Vector3)
	var tip := (host.global_basis * (_grip.to_head as Vector3)).normalized()
	var z := (sh - at).normalized()
	var turn := (-tip).cross(z) - _look.x * 0.1   # rod and arm in one line: the hand still tips down, never sideways
	var b := _grip_frame(tip, z.rotated(turn.normalized(), clampf(ROD_SQUARE - z.angle_to(-tip), 0.0, ROD_WRIST)), 1.0) * Basis.from_scale(Vector3.ONE * ARM_SCALE)
	arm.global_transform = Transform3D(b, at - b * (arm.get_meta("cup") as Vector3))
	(arm.get_meta("joints") as FpArm).reach((arm.global_transform * Vector3(0, 0, FpArm.WRIST) + sh) * 0.5, sh)


## How far the rod leans from the way its fist closes, rad (the checks).
func rod_slant() -> float:
	var x := (_grip.arm as Node3D).global_basis.x.normalized()
	return acos(minf(1.0, absf(x.dot((_grip.host.global_basis * (_grip.to_head as Vector3)).normalized()))))


## One arm on the handle at `at` (`_grip.host`'s space), `away` m short of it toward the shoulder (a hand on its way there).
func _grip_arm(arm: Node3D, at: Vector3, turn: Basis, lean: Vector3, left: bool, away: float) -> void:
	var host: Node3D = _grip.host
	var m := Vector3(-1.0 if left else 1.0, 1, 1)
	var sh := _look * (turn * (SHOULDER * m) + lean)
	var along := (host.global_basis * (_grip.to_head as Vector3)).normalized()   # the handle
	var hand := host.global_transform * at
	hand += (sh - hand).normalized() * away
	var b := _grip_frame(along, sh - hand, 1.0)
	if left:   # a mirrored hand's thumb points the other way: half a turn brings it back toward the head, and the back of the hand up
		b *= Basis(Vector3.BACK, PI)
	b *= Basis.from_scale(m * ARM_SCALE)
	arm.global_transform = Transform3D(b, hand - b * (arm.get_meta("cup") as Vector3))
	arm.set_meta("shoulder", sh)


# ---------------------------------------------------------------- every arm straight from its shoulder

## Turns `arm` about what its hand holds until it points straight at the shoulder `sh` (global), the back of the hand and the handle keeping
## to their side. Placed once or every frame, it starts from where it was put, so it never creeps round.
static func point(arm: Node3D, sh: Vector3) -> void:
	var put: Transform3D = arm.get_meta("put") if arm.has_meta("put") and arm.transform == arm.get_meta("pointed") else arm.transform
	arm.set_meta("put", put)
	arm.transform = put
	var x := arm.global_transform
	var hold: Vector3 = arm.get_meta("cup", arm.get_meta("hold", Vector3.ZERO))
	var at := x * hold
	var z := (sh - at).normalized()
	var b := Basis(Quaternion(x.basis.z.normalized(), z)) * x.basis
	if arm.has_meta("cup"):   # the handle stays across the fist
		var bar := x.basis.x.normalized()
		var flat := bar - z * bar.dot(z)
		if flat.length() > 0.2:
			b = Basis(z, b.x.normalized().signed_angle_to(flat.normalized(), z)) * b
	arm.global_transform = Transform3D(b, at - b * hold)
	arm.set_meta("pointed", arm.transform)


## The left hand on the cutting board's handle at `at`: the thumb on top, the rest of the fingers underneath (Christian, 2026-12-29).
## `out`: the way the handle points, `up`: the board's top.
static func hold_board(arm: Node3D, at: Vector3, out: Vector3, up: Vector3) -> void:
	var z := out.normalized()
	var y := -(up - z * up.dot(z)).normalized()   # the palm up
	var b := Basis(y.cross(z), y, z) * Basis.from_scale(Vector3(-ARM_SCALE, ARM_SCALE, ARM_SCALE))
	arm.transform = Transform3D(b, at - b * (MatchStrike.CLAMP + Vector3(-0.009, 0, -0.012)))


## Last thing every frame, once everything that poses a hand has: all arms in the hands' view. Those with joints of their own see to themselves.
func _straighten() -> void:
	for i in range(_arms.size() - 1, -1, -1):
		if not is_instance_valid(_arms[i]):
			_arms.remove_at(i)
			continue
		var arm := _arms[i] as Node3D
		if not arm.is_visible_in_tree() or arm.has_meta("joints") or arm.get_viewport() != _cam.get_viewport():
			continue
		var sh: Vector3 = arm.get_meta("own_shoulder", SHOULDER) * Vector3(-1.0 if arm.global_basis.determinant() < 0.0 else 1.0, 1, 1)
		if _hand.is_ancestor_of(arm):
			sh = _look * sh
		sh = arm.get_meta("shoulder", sh)
		if arm.has_meta("tilt"):   # only the wrist gives: the cutting board
			var j := arm.get_node_or_null(^"Joints") as FpArm
			if j == null:
				j = FpArm.make(arm)
			j.reach(arm.global_transform * Vector3(0, 0, FpArm.WRIST) * 0.5 + sh * 0.5, sh)
			continue
		point(arm, sh)
		sleeve(arm)


class Last extends Node:
	func _ready() -> void:
		process_priority = 1000

	func _process(_dt: float) -> void:
		(get_parent() as Hands)._straighten()
