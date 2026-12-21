class_name ChoreIcons
extends HBoxContainer
## The top-left survival warnings (a row under the coins, laid out by `HudTop`): the jobs, guests and wishes live in the
## notebook, so only what cannot wait stays on screen, each a pixel picture in one row, no text (the word is a tooltip).
## Urgent ones wear a red edge and hop one art pixel; the rest sit still. Four at most; none during the tutorial.

var _key := ""
var _hot: Array = []
static var _red := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## [[sprite, word, hot], ...] from the night's state.
static func warnings() -> Array:
	var n: Dictionary = GameState.n
	var L := []
	if n.is_empty() or GameState.tut_active():
		return L
	var tree := Engine.get_main_loop() as SceneTree
	var nf := tree.get_first_node_in_group("night_flow")
	var gl: Array = nf.guests.guests if nf != null and nf.guests != null else []
	var fire := float(n.get("fire", 70.0))
	if fire < 20.0:
		L.append(["fireout", "Fire out", true])
	elif fire < 40.0:
		L.append(["hz_firelow", "Feed fire", false])
	if float(n.get("drift", 0.0)) > 0.0:
		L.append(["hz_drift", "Dig out door", true])
	if gl.any(func(g): return g.state == "knocking"):
		L.append(["hz_knock", "Knocking", true])
	elif n.get("doorOpen", false) and not gl.any(func(g): return g.state == "arriving"):
		L.append(["hz_door", "Door open", true])
	if n.get("pot") == "cooking" and fire < 25.0:
		L.append(["hz_pot", "Pot cold", true])
	var sv: float = nf.guests.snowed_in() if nf != null and nf.guests != null else 0.0
	if sv > 0.55:
		L.append(["shovel", "Path snowed in", sv > 0.75])
	return L.slice(0, 4)


func _process(_dt: float) -> void:
	var W := warnings()
	var p := PixelUi.px()
	var key := str(W) + str(p)
	if key != _key:
		_key = key
		add_theme_constant_override("separation", 2 * p)
		for c in get_children():
			remove_child(c)
			c.queue_free()
		_hot = []
		for w in W:
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(18, 19) * p
			holder.tooltip_text = w[1]
			holder.mouse_filter = Control.MOUSE_FILTER_PASS
			var art := Control.new()
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(art)
			var t := PixelUi.icon(w[0])
			if w[2]:
				for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
					_put(art, _silhouette(w[0], t), (Vector2(1, 1) + d) * p)
				_hot.append(art)
			_put(art, t, Vector2(1, 1) * p)
			add_child(holder)
	for i in _hot.size():
		_hot[i].position.y = p if fmod(Time.get_ticks_msec() / 1000.0 + i * 0.2, 1.1) < 0.55 else 0


func _put(parent: Control, t: Texture2D, at: Vector2) -> void:
	var r := TextureRect.new()
	r.texture = t
	r.position = at
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)


## The picture filled in red, for the edge round an urgent one.
static func _silhouette(name: String, t: Texture2D) -> Texture2D:
	var id := "%s:%d" % [name, t.get_width()]
	if not _red.has(id):
		var img := t.get_image()
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, Color("#FF5A3C"))
		_red[id] = ImageTexture.create_from_image(img)
	return _red[id]
