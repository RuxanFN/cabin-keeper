class_name LostTrail
extends Node3D
## Where night 7 goes and how far it is: the plain facts of lost_cat.gd (LostCat), for the forest, the fence, the keeper and the night's events. It names no other class, for the
## guests' cars are loaded with those scripts and a way back to the road from here is a cycle that stops the game from starting.

enum Lost { NO, OUT, HOME, DONE }

const NIGHT := 7
const CASE_NIGHT := 10   ## the secret bookcase stays shut till then (cellar.gd), and Biscuit finds it that evening (CatCase)
const SHED := Vector3(2.7, 0.57, -24.0)     ## on the flat behind the pond: the snow there lies at .43 to .63 (StoryNights._ground), the floor just over it
const FENCE_GAP := Vector2(4.1, -13.0)      ## the stretch of the back fence they go through: fence()
const TRAIL := [Vector3(2.1, 0, 5.9), Vector3(4.6, 0, 6.1), Vector3(5.5, 0, 3.0), Vector3(5.2, 0, -1.5), Vector3(4.5, 0, -4.4), Vector3(4.7, 0, -8.0), Vector3(4.9, 0, -10.6),
	Vector3(4.1, 0, -13.0), Vector3(3.5, 0, -16.0), Vector3(2.7, 0, -18.8), Vector3(2.7, 0, -22.2)]


static func stage() -> int:
	return int(GameState.n.get("lost", Lost.NO))


static func out() -> bool:
	return stage() in [Lost.OUT, Lost.HOME]


## One of them in each hand: no running, and nothing else to hold.
static func tucked() -> bool:
	return stage() == Lost.HOME


static func is_lost_night() -> bool:
	return int(GameState.g.get("night", 1)) == NIGHT and (stage() == Lost.DONE or not GameState.g.learned.get("kitten", false)) and GameState.n.get("event", "") != "outage"


## She has not shown you the bookcase yet. Whoever found the cellar some other way has no need of it.
static func case_due() -> bool:
	return int(GameState.g.get("night", 1)) >= CASE_NIGHT and not GameState.g.get("caseShown", false) and not GameState.g.get("cellarFound", false)


static func case_shut() -> bool:
	return int(GameState.g.get("night", 1)) < CASE_NIGHT or case_due()


## How that stretch stands now (yard_fence.gd): whole, "snap" on night 7 (it broke that evening) and until you mend it the next day (FenceMend), or "down", its rails let
## down while you look for a traveler lost behind the cabin (StormLost), for they walk home that way.
static func fence() -> String:
	if GameState.n.get("stormBack", false) and int(GameState.n.get("stormLost", 0)) in [2, 3]:   # StormLost.Lost.OUT, HOME
		return "down"
	var night := int(GameState.g.get("night", 1))
	return "snap" if night == NIGHT or night == NIGHT + 1 and not GameState.g.get("fenceMended", false) and not (FenceMend.inst and FenceMend.inst.rails) else "whole"   # you mend it the morning after


## Nothing grows on the way there, nor round the shed (forest.gd).
static func clear(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	if p.distance_to(Vector2(SHED.x, SHED.z)) < 3.4:
		return false
	for i in range(5, TRAIL.size() - 1):
		if Geometry2D.get_closest_point_to_segment(p, Vector2(TRAIL[i].x, TRAIL[i].z), Vector2(TRAIL[i + 1].x, TRAIL[i + 1].z)).distance_to(p) < 1.3:
			return false
	return true
