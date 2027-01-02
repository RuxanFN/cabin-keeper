extends Node
## The road's heavy models, on a node of its scene. Preload none of them in a script with a class_name: the curtain's own process
## (curtain_show.gd) reaches most of those through the loading screen's train, and held 2 GB of the card it never drew.

const VISTA := preload("res://assets/models/road_vista.glb")     ## build_road.py: the valley's lake and its shore
const RANGES := preload("res://assets/models/ranges.glb")     ## build_ranges.py: the mountains, and the snowfields they stand in
const VILLAGE := preload("res://assets/models/clay_village.glb")   ## build_falls_village.py
const VILLAGE_CLIFFS := preload("res://assets/models/village_cliffs.glb")   ## build_village_cliffs.py
const VILLAGE_BOWL := preload("res://assets/models/village_bowl.glb")   ## build_village_bowl.py: the same rock round the rest of the bowl
const VILLAGE_STONES := preload("res://assets/models/village_stones.glb")   ## build_village_stones.py: the village's paths
const ROCK_CUTS := preload("res://assets/models/rock_cuts.glb")   ## build_rock_cuts.py: the rock beside the road
const FALLS := preload("res://assets/models/maplewood_falls.glb")   ## build_falls.py
const HARBOUR := {
	"harbour": preload("res://assets/models/village_harbour.glb"), "bait": preload("res://assets/models/village_bait.glb"),
	"boat": preload("res://assets/models/village_boat.glb"), "netloft": preload("res://assets/models/village_netloft.glb"),
	"smoke": preload("res://assets/models/village_smoke.glb"), "sauna": preload("res://assets/models/village_sauna.glb"),
	"cota": preload("res://assets/models/village_cota.glb"), "cotb": preload("res://assets/models/village_cotb.glb"),
	"cotc": preload("res://assets/models/village_cotc.glb"), "cotd": preload("res://assets/models/village_cotd.glb"),
	"fire": preload("res://assets/models/village_fire.glb"), "trawler": preload("res://assets/models/village_trawler.glb"),
	"skiff": preload("res://assets/models/village_skiff.glb"), "launch": preload("res://assets/models/village_launch.glb"),
}
const GEAR := preload("res://assets/models/village_gear.glb")
const WAY := {   ## town_way.gd
	"gate": preload("res://assets/models/way_gate.glb"), "string": preload("res://assets/models/way_string.glb"), "barn": preload("res://assets/models/way_barn.glb"),
	"farm": preload("res://assets/models/way_farm.glb"), "gold": preload("res://assets/models/way_gold.glb"), "teal": preload("res://assets/models/way_teal.glb"),
	"slate": preload("res://assets/models/way_slate.glb"), "rose": preload("res://assets/models/way_rose.glb"), "sage": preload("res://assets/models/way_sage.glb"),
	"fire": preload("res://assets/models/village_fire.glb"),
}
const SKI := {   ## ski_hill.gd
	"lift": preload("res://assets/models/clay_ski.glb"), "lodge": preload("res://assets/models/clay_ski_lodge.glb"),
	"yard": preload("res://assets/models/clay_ski_yard.glb"), "slope": preload("res://assets/models/clay_ski_slope.glb"), "map": preload("res://assets/models/ski_map.png"),
}
const WAY_YARD := preload("res://assets/models/way_yard.glb")
