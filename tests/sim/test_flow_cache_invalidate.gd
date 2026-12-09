extends GdUnitTestSuite
## FlowCache.invalidate under a stream of map changes (row AI1): a referenced slot keeps its place
## in the queue and an integration in progress is not restarted, so every slot still finishes fields
## while buildings die every few ticks. The cases run under both implementations (a FlowRig drives
## them through FlowCache.run). The map is 8 x 8 (64 cells) and a tick settles 8 cells, so one field
## takes FIELD_TICKS ticks. Every cell of version v costs STAMP_BASE + v, so the served cost next to
## a slot's goal says which version the served field was integrated under.

const FlowRig: GDScript = preload("res://tests/sim/support/flow_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const FOOT: int = World.MoveClass.FOOT
const CELLS: int = 64
const COLS: int = 8
const BUDGET: int = 8
const FIELD_TICKS: int = 8
const STAMP_BASE: int = 10
## Goals away from the east edge, so the cell east of each is a map cell.
const GOALS: Array[int] = [9, 18, 27, 36]
## The ticks between two map changes: shorter than one field.
const PERIOD: int = 6
var classes: int = World.MoveClass.size()


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## The World's `move_cost` at `version`: every cell of every class costs STAMP_BASE + version.
func _costs(version: int) -> PackedByteArray:
	var costs: PackedByteArray = PackedByteArray()
	costs.resize(classes * CELLS)
	costs.fill(STAMP_BASE + version)
	return costs


## Four referenced slots, one per goal, integrated under version 0.
func _settled_rig(impl: int) -> RefCounted:
	var rig: RefCounted = FlowRig.new().setup(impl, COLS, COLS, GOALS.size())
	assert_array(rig.problems).is_empty()
	for goal: int in GOALS:
		rig.acquire(goal, FOOT, 0, 1)
	var column: PackedInt32Array = PackedInt32Array([0, 1, 2, 3])
	rig.recount(column, column.size())
	for _tick: int in GOALS.size() * FIELD_TICKS:
		rig.advance(_costs(0), BUDGET)
	assert_array([_stamp(rig, 0), _stamp(rig, 3)]).is_equal([0, 0])
	return rig


## The version the served field of the slot was integrated under.
func _stamp(rig: RefCounted, slot: int) -> int:
	var cell: int = GOALS[slot] + 1
	var padded: int = (cell / COLS + 1) * (COLS + FlowField.PAD) + cell % COLS + 1
	return rig.field(slot).cost[padded] - STAMP_BASE


## Liveness: the map changes every PERIOD ticks for good, and no slot goes more than a bounded
## window without finishing a field (on main the queue restarted at every change and slot 0 never
## got past 6 of its 8 ticks, the others never began).
func test_every_slot_finishes_fields_while_the_map_keeps_changing(
	impl: int, _test_parameters := _both()
) -> void:
	var rig: RefCounted = _settled_rig(impl)
	var version: int = 0
	var last: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	var since: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	var worst: int = 0
	for tick: int in 300:
		if tick % PERIOD == 0:
			version += 1
			rig.invalidate(version)
		rig.advance(_costs(version), BUDGET)
		for slot: int in GOALS.size():
			var stamp: int = _stamp(rig, slot)
			if stamp != last[slot]:
				last[slot] = stamp
				since[slot] = 0
			else:
				since[slot] += 1
			worst = maxi(worst, since[slot])
	# A full round of the queue is 4 fields of FIELD_TICKS ticks; allow two.
	assert_int(worst).is_less_equal(2 * GOALS.size() * FIELD_TICKS)
	for slot: int in GOALS.size():
		assert_int(last[slot]).is_greater(0)


## Once the changes stop, every slot serves the newest version within one round of the queue
## and one more field (the integration that was in progress).
func test_the_fields_catch_up_when_the_changes_stop(impl: int, _test_parameters := _both()) -> void:
	var rig: RefCounted = _settled_rig(impl)
	var version: int = 0
	for tick: int in 100:
		if tick % PERIOD == 0:
			version += 1
			rig.invalidate(version)
		rig.advance(_costs(version), BUDGET)
	for _tick: int in (GOALS.size() + 1) * FIELD_TICKS:
		rig.advance(_costs(version), BUDGET)
	for slot: int in GOALS.size():
		assert_int(_stamp(rig, slot)).is_equal(version)


## An integration in progress is not restarted by a change: it finishes under the costs it began
## with, then is requested again and integrates again under the new ones. The two slots share the
## budget (4 cells each), so they finish together, 2 * FIELD_TICKS ticks in, and repeat together.
func test_integrations_in_progress_finish_together_and_then_repeat_together(
	impl: int, _test_parameters := _both()
) -> void:
	var rig: RefCounted = FlowRig.new().setup(impl, COLS, COLS, 2)
	rig.acquire(GOALS[0], FOOT, 0, 1)
	rig.acquire(GOALS[1], FOOT, 0, 1)
	rig.recount(PackedInt32Array([0, 1]), 2)
	rig.advance(_costs(0), BUDGET)
	assert_int(rig.field(0).pending).is_greater(0)
	assert_int(rig.field(1).pending).is_greater(0)
	rig.invalidate(1)
	assert_array([rig.status[0], rig.status[1]]).is_equal(
		[FlowCache.Status.ACTIVE, FlowCache.Status.ACTIVE]
	)
	assert_array(rig.requested).is_equal([1, 2])
	for _tick: int in 2 * FIELD_TICKS - 1:
		rig.advance(_costs(1), BUDGET)
	# Both finished with the version-0 costs they began with, in the same call, and wait for their
	# repeat; the request numbers follow the slot order of that call.
	assert_array([_stamp(rig, 0), _stamp(rig, 1)]).is_equal([0, 0])
	assert_array([rig.status[0], rig.status[1]]).is_equal(
		[FlowCache.Status.WAITING, FlowCache.Status.WAITING]
	)
	assert_array(rig.requested).is_equal([3, 4])
	for _tick: int in 2 * FIELD_TICKS:
		rig.advance(_costs(1), BUDGET)
	assert_array([_stamp(rig, 0), _stamp(rig, 1)]).is_equal([1, 1])


## A waiting slot keeps its request number when the map changes (no reorder) and integrates the
## newest costs when its turn comes.
func test_a_waiting_slot_keeps_its_place(impl: int, _test_parameters := _both()) -> void:
	var rig: RefCounted = FlowRig.new().setup(impl, COLS, COLS, 2)
	rig.acquire(GOALS[0], FOOT, 0, 1)
	rig.acquire(GOALS[1], FOOT, 0, 1)
	rig.recount(PackedInt32Array([0, 1]), 2)
	rig.invalidate(1)
	rig.invalidate(2)
	assert_array(rig.requested).is_equal([1, 2])
	assert_array(rig.key_version).is_equal([2, 2])
	for _tick: int in 2 * FIELD_TICKS:
		rig.advance(_costs(2), BUDGET)
	assert_array([_stamp(rig, 0), _stamp(rig, 1)]).is_equal([2, 2])


## Twin parity: the repeated-invalidation scenario of the liveness case, from the same start under
## GDScript and under C++, has identical `again`, `requested`, `status`, `key_version` and
## `requests` after every tick, and the same served field of every slot.
func test_both_implementations_keep_the_same_queue_tick_by_tick() -> void:
	var twin: RefCounted = _settled_rig(SimImpls.Impl.GDSCRIPT)
	var kernel: RefCounted = _settled_rig(SimImpls.Impl.NATIVE)
	var version: int = 0
	for tick: int in 120:
		if tick % PERIOD == 0:
			version += 1
			twin.invalidate(version)
			kernel.invalidate(version)
		twin.advance(_costs(version), BUDGET)
		kernel.advance(_costs(version), BUDGET)
		for column: StringName in [&"again", &"requested", &"status", &"key_version", &"requests"]:
			(
				assert_that(kernel.flow.get(column))
				. override_failure_message("%s at tick %d" % [column, tick])
				. is_equal(twin.flow.get(column))
			)
		for slot: int in GOALS.size():
			assert_array(kernel.field(slot).cost).is_equal(twin.field(slot).cost)


## A slot whose integration is in progress when it loses its references and is recycled by
## acquire() starts the new key clean: the flag set for the old key does not re-request it.
func test_a_recycled_slot_does_not_repeat(impl: int, _test_parameters := _both()) -> void:
	var rig: RefCounted = FlowRig.new().setup(impl, COLS, COLS, 1)
	rig.acquire(GOALS[0], FOOT, 0, 1)
	rig.recount(PackedInt32Array([0]), 1)
	rig.advance(_costs(0), BUDGET)
	rig.invalidate(1)
	assert_int(rig.again[0]).is_equal(1)
	rig.recount(PackedInt32Array(), 0)
	assert_int(rig.acquire(GOALS[1], FOOT, 1, 2)).is_equal(0)
	assert_int(rig.again[0]).is_equal(0)
	rig.recount(PackedInt32Array([0]), 1)
	for _tick: int in 3 * FIELD_TICKS:
		rig.advance(_costs(1), BUDGET)
	# One request for the old key, one for the new; a stale flag would add a third.
	assert_int(rig.requests).is_equal(2)
	assert_int(rig.status[0]).is_equal(FlowCache.Status.ACTIVE)


## A slot freed by invalidate() (nobody references it) leaves no `again` flag behind.
func test_a_dropped_slot_clears_its_again_flag(impl: int, _test_parameters := _both()) -> void:
	var rig: RefCounted = FlowRig.new().setup(impl, COLS, COLS, 1)
	rig.acquire(GOALS[0], FOOT, 0, 1)
	rig.recount(PackedInt32Array([0]), 1)
	rig.advance(_costs(0), BUDGET)
	rig.invalidate(1)
	assert_int(rig.again[0]).is_equal(1)
	rig.recount(PackedInt32Array(), 0)
	rig.invalidate(2)
	assert_array([rig.status[0], rig.again[0]]).is_equal([FlowCache.Status.FREE, 0])
