class_name ChoreIcons
extends HBoxContainer
## The top-right survival warnings (1.0 checklist() and `.hud #chores`): the jobs, guests and wishes live in the notebook now, so
## only what cannot wait stays on screen, each a 20px pixel picture in one row under the clock, no text (the word is a tooltip).
## Pulsing with a red glow when urgent, steady when it can wait a moment. Four at most; none during the tutorial.
## CSS: `.hud #chores` gap 8px; `li.warn` 20x20; `.hot img` drop-shadow 0 0 4px rgba(255,90,60,.95), `pulse` 1.1s to scale 1.25.

const SIZE := 20.0
const GAP := 8
var _key := ""
var _hot: Array = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	position += Vector2(-24, 80)
	add_theme_constant_override("separation", GAP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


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
	var key := str(W)
	if key != _key:
		_key = key
		for c in get_children():
			c.queue_free()
		_hot = []
		for w in W:
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(SIZE, SIZE)
			holder.pivot_offset = Vector2(SIZE, SIZE) / 2.0
			holder.tooltip_text = w[1]
			holder.mouse_filter = Control.MOUSE_FILTER_PASS
			var t := load("res://assets/px/%s.png" % w[0]) as Texture2D
			if w[2]:   # the red glow
				var g := TextureRect.new()
				g.texture = t
				g.modulate = Color(1, 0.35, 0.24, 0.55)
				g.size = Vector2(SIZE, SIZE) * 1.3
				g.position = -Vector2(SIZE, SIZE) * 0.15
				g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				g.mouse_filter = Control.MOUSE_FILTER_IGNORE
				holder.add_child(g)
			var r := TextureRect.new()
			r.texture = t
			r.size = Vector2(SIZE, SIZE)
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(r)
			add_child(holder)
			if w[2]:
				_hot.append(holder)
	var s := 1.0 + 0.25 * absf(sin(Time.get_ticks_msec() / 1000.0 * PI / 1.1))   # pulse: 1 -> 1.25 -> 1 every 1.1 s
	for h in _hot:
		if is_instance_valid(h):
			h.scale = Vector2(s, s)
