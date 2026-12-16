extends GdUnitTestSuite
## `BuildingLayer` walks a cached list of its buildings and skips the ones whose inputs did not
## change (row 211): `_refresh_shown` leaves out a shown, cleared building of the local player, and
## `_note_stages` a building whose hp, build_left and shown are what it read last. The state must be
## what the old code (`tests/support/old_building_stages.gd`, the two methods as they were) leaves:
## two layers over one runner, compared after every step on every building's `shown`, stage and
## queue flag, the order of the stage queue and the ghosts' remembered stages. The steps: the fog
## moving, hp falling and rising, a site completing, the local player changing, and a building
## that goes and one that comes (a merge: the cached list is made again).

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const OldStages: GDScript = preload("res://tests/support/old_building_stages.gd")
## The enemy Headquarters' footprint (cells 4-6 by 12-14) and the Redoubt's (10, 12).
const HQ_CELLS: Array[Vector2i] = [Vector2i(5, 13)]
const REDOUBT_CELLS: Array[Vector2i] = [Vector2i(10, 12)]

var _runner: MatchRunner
var _new: BuildingLayer
var _old: BuildingLayer


func before_test() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "headquarters", 4, 4),
		Rig.spawn(2, "renew_hq", 4, 12),
		Rig.spawn(2, "renew_defence", 10, 12),
		Rig.spawn(2, "renew_defence", 14, 12),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_new = _layer(BuildingLayer.new())
	_old = _layer(OldStages.new())


func after_test() -> void:
	CommandQueue.clear()


func _layer(made: BuildingLayer) -> BuildingLayer:
	made.runner = _runner
	auto_free(made)
	add_child(made)
	made.set_process(false)
	made._process(0.0)
	return made


## A tick for both layers (the handlers), then a frame, then the comparison.
func _step() -> void:
	_runner.ticked.emit(_runner.snapshot.tick)
	for layer: BuildingLayer in [_new, _old]:
		layer._process(0.0)
	_same()


func _same() -> void:
	assert_int(_new._entries.size()).is_equal(_old._entries.size())
	assert_int(_new._entry_list.size()).is_equal(_new._entries.size())  # The cache is current.
	for id: int in _new._entries:
		var a: BuildingLayer.Entry = _new._entries[id]
		var b: BuildingLayer.Entry = _old._entries[id]
		var note: String = "building %d" % id
		assert_bool(a.shown).override_failure_message(note + " shown").is_equal(b.shown)
		assert_bool(a.cleared).override_failure_message(note + " cleared").is_equal(b.cleared)
		assert_bool(a.site).override_failure_message(note + " site").is_equal(b.site)
		assert_int(a.stage_want).override_failure_message(note + " want").is_equal(b.stage_want)
		assert_int(a.stage_shown).override_failure_message(note + " shown stage").is_equal(
			b.stage_shown
		)
		assert_bool(a.queued).override_failure_message(note + " queued").is_equal(b.queued)
	var left: Array[int] = []
	var right: Array[int] = []
	for entry: BuildingLayer.Entry in _new._stages.queue:
		left.append(entry.id)
	for entry: BuildingLayer.Entry in _old._stages.queue:
		right.append(entry.id)
	assert_array(left).override_failure_message("stage queue").is_equal(right)
	assert_dict(_new._stages._last_seen).override_failure_message("last seen").is_equal(
		_old._stages._last_seen
	)


func _row_of_id(id: int) -> int:
	return _runner.snapshot.index_of(id)


func test_fog_hp_sites_and_the_local_player_leave_the_same_state() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	_step()
	Rig.see(snap, 1, HQ_CELLS)  # The enemy Headquarters comes into sight.
	_step()
	Rig.see(snap, 1, HQ_CELLS + REDOUBT_CELLS)
	_step()
	var hq: int = _row_of_id(2)
	var defence: int = _row_of_id(3)
	for fraction: int in [90, 60, 30, 10, 60, 100]:  # Down through the stage lines and back up.
		snap.hp[hq] = snap.type_max_hp[snap.type_index[hq]] * fraction / 100
		snap.hp[defence] = snap.type_max_hp[snap.type_index[defence]] * fraction / 100
		_step()
		_step()  # A second tick with the same inputs: the cached path.
	snap.build_left[defence] = 5  # A site, then complete.
	_step()
	snap.build_left[defence] = 0
	_step()
	Rig.see(snap, 1, [])  # Out of sight: the ghosts stay.
	snap.hp[hq] = snap.type_max_hp[snap.type_index[hq]] / 4
	_step()
	Rig.see(snap, 1, HQ_CELLS)
	_step()
	_runner.scenario.local_player = 2  # The other side: own and enemy swap.
	_step()
	Rig.see(snap, 2, REDOUBT_CELLS)
	_step()
	_runner.scenario.local_player = 1
	_step()


func test_a_building_that_goes_and_one_that_comes_make_the_list_again() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	Rig.see(snap, 1, HQ_CELLS + REDOUBT_CELLS)
	_step()
	assert_int(_new._entry_list.size()).is_equal(4)
	_runner.world.hp[_row_of_id(3)] = 0  # A defence dies in the next tick: the rows merge.
	_runner.run_ticks(1)
	_same()
	assert_int(_new._entry_list.size()).is_equal(3)
	assert_object(_new._entries.get(3)).is_null()
	var type: int = snap.type_ids.find(&"renew_defence")
	assert_int(_runner.world.add_unit(2, type, 16500, 14500)).is_greater(0)
	_runner.run_ticks(1)
	_same()
	assert_int(_new._entry_list.size()).is_equal(4)
	for entry: BuildingLayer.Entry in _new._entry_list:
		assert_object(_new._entries.get(entry.id)).is_same(entry)
