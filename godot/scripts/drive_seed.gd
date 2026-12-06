class_name DriveSeed
## One seed per in-game day for the drive (inn to town): which animals cross where, where the clutter and the trees go, and the day's
## weather (snow depth, falling snow, how fresh the tyre tracks are, how thick the drifts). Same day, same road; the next day differs.
## `-- --seed N` pins it for shots and checks.

static var _override := -2   ## -2: not read yet, -1: none, else the seed from the command line
static var last_kind := ""   ## the animal that crossed last, so a drive never starts with the same one twice


static func day() -> int:
	if _override == -2:
		var a := OS.get_cmdline_user_args()
		_override = int(a[a.find("--seed") + 1]) if "--seed" in a and a.find("--seed") + 1 < a.size() else -1
	if _override >= 0:
		return _override
	return int(GameState.g.get("night", 1))


## A stream of random numbers for one purpose ("trees", "clutter", "wildlife"...) on this day.
static func rng(salt: String, day_ := -1) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d/%s" % [day() if day_ < 0 else day_, salt])
	return r


## The day's weather, all 0..1: depth (snow on the ground), fall (flakes in the air), fresh (new tyre tracks in the road), drift
## (how thick the drifts bank up).
static func weather(day_ := -1) -> Dictionary:
	var r := rng("weather", day_)
	var d := float(day() if day_ < 0 else day_)
	# a little noise on a golden-ratio walk: consecutive days differ clearly, and no run of days looks alike
	return {"depth": fposmod(d * 0.618034 + r.randf() * 0.2, 1.0), "fall": fposmod(d * 0.754878 + r.randf() * 0.2, 1.0),
			"fresh": fposmod(d * 0.569840 + r.randf() * 0.2, 1.0), "drift": fposmod(d * 0.414214 + r.randf() * 0.2, 1.0)}


## Falling snow's multiplier for the day (snowfall.gd): a quiet day to a heavy one.
static func snow_mult() -> float:
	return 0.35 + weather().fall * 1.0
