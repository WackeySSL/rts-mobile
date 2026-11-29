extends "res://tests/ai/support/wave_suite.gd"
## The base of the relief suites (plan row P683, ADR 0055 section 11): the wave suite's World and
## managers on the crafted relief of `tests/sim/support/relief_rig.gd`, with the memory holding the
## facts from player 1's Headquarters. The enemy base stands on the plateau. Not a test suite.

const ReliefRig: GDScript = preload("res://tests/sim/support/relief_rig.gd")

## A tile on the plateau, where the enemy Headquarters stands.
const PLATEAU_TARGET: Vector2i = Vector2i(27, 27)


func before_test() -> void:
	super()
	_relieve()


## The crafted relief in the World and the facts in the memory (a fresh memory makes none).
func _relieve() -> void:
	ReliefRig.apply(_world, ReliefRig.crafted())
	_world.fog.visible.fill(1)
	_memory.relief = _view().relief_facts(ReliefRig.HQ_CELL)


## The ids of every own unit that fights, the tank and the squads, ascending.
func _army_ids() -> PackedInt32Array:
	var ids: PackedInt32Array = _memory.unit_id.duplicate()
	ids.sort()
	return ids
