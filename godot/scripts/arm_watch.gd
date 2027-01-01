class_name ArmWatch
extends Node
## `--check`: for as long as it runs, every one of the keeper's jointed arms that is seen is no longer than a real one, and its sleeve never ends in the
## picture (FpArm.wrong). Each hold that gets it wrong is said once. A child of Hands.

var _said := {}


func _ready() -> void:
	process_priority = 2000   # after everything that poses a hand (Hands.Last)


func _process(_dt: float) -> void:
	for a in (get_parent() as Hands)._arms:
		if not is_instance_valid(a) or a.is_queued_for_deletion():
			continue
		var why := FpArm.wrong(a)
		var at: String = String(a.get_parent().name) + "/" + a.name
		if why != "" and not _said.has(at):
			_said[at] = true
			CheckRun.fail("%s (%s, held: '%s')" % [why, a.get_path(), (get_parent() as Hands).held_key])
