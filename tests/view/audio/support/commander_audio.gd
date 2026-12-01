extends Node
## Stands in for AudioService under the commander voice (CV10): `can_play` is true unless
## `muted`, and `commander_lines` is a spy that plays nothing, so no audio driver is needed. Not a
## test suite.

const SpyLines: GDScript = preload("res://tests/support/spy_lines.gd")

## While set, the Commander bus cannot play (a restore, an ad, the background).
var muted: bool = false
var commander_lines: LinePlayer = SpyLines.new()


func _init() -> void:
	add_child(commander_lines)


func can_play(_bus: StringName) -> bool:
	return not muted
