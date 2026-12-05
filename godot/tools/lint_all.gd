extends SceneTree
## `godot_console --headless --path godot --script res://tools/lint_all.gd`: loads every script and scene under res:// so parse
## errors (like "Expected indented block") and missing resources show up without playing. Exits 1 if any failed to load.

func _init() -> void:
	var bad := 0
	var n := 0
	for path in _files("res://"):
		n += 1
		var r = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if r == null:
			print("LINT FAIL ", path)
			bad += 1
		elif r is GDScript and not (r as GDScript).can_instantiate() and not (r as GDScript).is_abstract():
			print("LINT FAIL (cannot instantiate) ", path)
			bad += 1
	print("lint: %d files, %d failed" % [n, bad])
	quit(1 if bad else 0)


func _files(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if d.begins_with(".") or d == "screenshots":
			continue
		out.append_array(_files(dir.path_join(d)))
	return out
