class_name HowTo
## When a minigame shows its instructions (Christian, 2027-01-01): the first time only, and once more after three goes in a row that went wrong.
## Ask `wanted` as the game opens, and call `played` once as it ends.

const MISSES := 3


static func wanted(game: String) -> bool:
	return not GameState.g.learned.get("how_" + game, false)


static func played(game: String, went_well: bool) -> void:
	var g := GameState.g
	var key := "how_" + game
	var misses: int = 0 if went_well else int(g.learnTries.get(key, 0)) + 1
	g.learned[key] = misses < MISSES
	g.learnTries[key] = misses if misses < MISSES else 0


## --inn --check --only tutorial (check_tutorial.gd).
static func check() -> bool:
	var was := [GameState.g.learned.duplicate(), GameState.g.learnTries.duplicate()]
	GameState.g.learned.erase("how_check")
	GameState.g.learnTries.erase("how_check")
	var seen := []
	for well in [false, false, false, true, false, true, false, false, false]:   # shown: first go, 4th (three misses), and after the last
		seen.append(wanted("check"))
		played("check", well)
	seen.append(wanted("check"))
	GameState.g.learned = was[0]
	GameState.g.learnTries = was[1]
	return seen == [true, false, false, true, false, false, false, false, false, true]
