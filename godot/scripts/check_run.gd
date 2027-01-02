class_name CheckRun
## The parts of `--inn --check` and `--road --check` (world.gd): which ones run (`--only town`, `--only meet,crowd`), how long
## each takes, and every failure, listed together at the end instead of stopping at the first.

const TOWN := ["way", "syrup", "ski", "gas", "roads", "streets", "water", "props", "life", "clerks", "regulars", "react", "idle", "hold", "meet", "busker", "homes", "crowd", "hall", "clothing", "pets", "east", "food", "wake", "hands", "arcade", "batch", "church", "rooms", "air", "traffic", "taxi", "routines", "time", "unstuck", "guitar", "fair", "kennel"]
const PARTS := ["inn", "map", "ambient", "tunnel", "zip", "wood", "solid", "drive", "train", "highway"] + TOWN   ## and "town": all of TOWN

static var failures: Array[String] = []
static var yard_left := 0   ## mountain_inn.gd's own checks still running
static var _times: Array[String] = []


## The names after `--only`; empty without it (everything runs).
static func only() -> PackedStringArray:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--only")
	if i < 0:
		return []
	return args[i + 1].split(",") if i + 1 < args.size() else PackedStringArray([""])


static func wants(part: String) -> bool:
	var o := only()
	return o.is_empty() or part in o or part in TOWN and "town" in o


## The names `--only` takes on this run's route: `village` is the walk at the far village without the drive down to it.
static func names() -> Array:
	var args := OS.get_cmdline_user_args()
	if "--village" in args:
		return ["village"]
	return [] if "--pass" in args else ["town"] + PARTS


## Names in `--only` that are no part here: a typo must not pass by running nothing.
static func unknown() -> Array:
	return Array(only()).filter(func(n): return n not in names())


static func fail(why: String) -> void:
	failures.append(why)
	push_error("CHECK FAILED: " + why)


## Runs one part if it is wanted. `test` returns "" or why it failed; null means it stopped on a script error.
static func part(name: String, test: Callable) -> void:
	if not wants(name):
		return
	if name in TOWN:
		GameState.n["open"] = false   # the night clock stands still: a night that ran out in a long check took over NightClock.hold with its dawn
	var t0 := Time.get_ticks_msec()
	var why = await test.call()
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	_times.append("%s %.0f s" % [name, secs])
	print("check part %s: %s in %.0f s" % [name, "ok" if why is String and why == "" else "FAILED", secs])
	if not why is String:
		fail("%s: the check stopped on a script error" % name)
	elif why != "":
		fail(why)


## The last word: every failure, or `ok`, then quit.
static func finish(tree: SceneTree, ok: String) -> void:
	var until := Time.get_ticks_msec() + 120000
	while yard_left > 0 and Time.get_ticks_msec() < until:
		await tree.process_frame
	if yard_left > 0:
		fail("inn: %d of the yard's checks never finished (a script error?)" % yard_left)
	if not _times.is_empty():
		print("check times: " + ", ".join(_times))
	if failures.is_empty():
		print("CHECK OK%s: %s" % ["" if only().is_empty() else " (only %s)" % ",".join(only()), ok])
	else:
		print("CHECK FAILED, %d in all (later ones may follow from the first):\n  - %s" % [failures.size(), "\n  - ".join(failures)])
	tree.quit(0 if failures.is_empty() else 1)
