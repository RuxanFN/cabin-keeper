class_name IceHut
extends Node3D
## The ice hut (port PR 17; upgrade `icehut`, Prop_icehut by inn_dress.gd on the pond's far shore, HUT_AT = (-1.5, -12.35)):
## it only needs its stovepipe smoke (1.0 `updateSmoke`: `U('icehut')` puffs from the HutSmoke empty). The fishing shelter itself
## and its place on the shore are the pond PR's. shortcut: puffs from Puffs (puffs.gd), not the 1.0 smoke sheet.

var _smoke: GPUParticles3D


func _ready() -> void:
	name = "IceHut"
	var hut := get_parent().get_node("Model").get_node_or_null("Prop_icehut")
	var vent := hut.find_child("HutSmoke", true, false) as Node3D if hut else null
	if vent:
		_smoke = Puffs.make(vent, Color("D8D4D0"), 0.5, 0.45, 3.2, 12)


func _process(_dt: float) -> void:
	if _smoke:
		_smoke.emitting = GameState.has_up("icehut")
