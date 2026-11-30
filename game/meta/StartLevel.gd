class_name StartLevel
extends RefCounted
## The level the map select starts on: `ProgressionDef.first_level` (Easy) for a player with no
## finished skirmish yet (lessons and missions do not count), else the usual one. Meta only.

const DEF_PATH: String = "res://data/meta/progression.tres"


## `progression` is the Progression service (its `career()` section is read, never written).
static func pick(progression: Node, usual: StringName) -> StringName:
	var career: CareerStats = CareerStats.read(
		progression.call(&"career") as Dictionary, 1, _ignore
	)
	if career.finished > 0:
		return usual
	var def: ProgressionDef = load(DEF_PATH) as ProgressionDef
	return def.first_level if def != null else usual


static func _ignore(_text: String) -> void:
	pass
