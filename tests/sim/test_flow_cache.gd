extends GdUnitTestSuite
## FlowCache (ADR 0008 section 3, plan P30b) on an 8 x 8 map (64 cells, a padded field of 100
## entries) with every move class of the World (World.MoveClass.size()). Every other number is a
## literal. The cases that recount or advance run under both implementations (ADR 0013 section 3,
## plan P30n): a FlowRig drives them through FlowCache.run, in GDScript and in C++; the cases of
## the other methods run on a FlowCache.

const FlowRig: GDScript = preload("res://tests/sim/support/flow_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const FOOT: int = World.MoveClass.FOOT
const TRACKED: int = World.MoveClass.TRACKED
const UNREACHED: int = FlowField.UNREACHED
const BIG: int = 100000
const CELLS: int = 64
## The move classes of the World, counted from the enum (not a literal; an enum has no const size).
var classes: int = World.MoveClass.size()
var last_class: int = World.MoveClass.size() - 1


## The World's `move_cost`: 10 for every class, 0 on the `rock` cells.
func _costs(rock: Array[int] = []) -> PackedByteArray:
	var costs: PackedByteArray = PackedByteArray()
	costs.resize(classes * CELLS)
	costs.fill(10)
	for cell: int in rock:
		for move_class: int in classes:
			costs[move_class * CELLS + cell] = 0
	return costs


func _cache(slots: int) -> FlowCache:
	var cache: FlowCache = FlowCache.new()
	cache.configure(8, 8, classes, slots)
	return cache


## Runs `check(impl)` once per implementation: the GDScript phase, then the C++ kernel.
func _under_both(check: Callable) -> void:
	for impl: int in SimImpls.IMPLS:
		check.call(impl)


## A cols x rows cache of `slots` slots in a World that runs `impl`, driven like a FlowCache.
func _rig(impl: int, slots: int, cols: int = 8, rows: int = 8) -> RefCounted:
	var rig: RefCounted = FlowRig.new().setup(impl, cols, rows, slots)
	assert_array(rig.problems).is_empty()
	var native: bool = SimImpls.is_native(rig.world, SimProbe.Phase.FLOW)
	assert_bool(native).is_equal(impl == SimImpls.Impl.NATIVE)
	return rig


## The served cost of a lone FlowField for the key.
func _lone(goal: int, move_class: int, costs: PackedByteArray) -> PackedInt32Array:
	var lone: FlowField = FlowField.new()
	lone.begin(goal, move_class, costs, 8, 8)
	lone.advance(BIG)
	return lone.cost


## Every Packed array of the cache, then of each slot's field.
func _arrays(cache: RefCounted) -> Array:
	var arrays: Array = []
	for array_name: StringName in FlowCache.STATE_ARRAYS:
		arrays.append(cache.get(array_name))
	for slot: int in cache.fields.size():
		for array_name: StringName in FlowField.STATE_ARRAYS:
			arrays.append(cache.field(slot).get(array_name))
	return arrays


func test_the_same_key_shares_a_slot_and_any_other_key_takes_its_own() -> void:
	var cache: FlowCache = _cache(5)
	assert_int(cache.acquire(5, FOOT, 0, 1)).is_equal(0)
	assert_int(cache.acquire(5, FOOT, 0, 2)).is_equal(0)
	# Another class, goal and map version are each another key.
	assert_int(cache.acquire(5, TRACKED, 0, 3)).is_equal(1)
	assert_int(cache.acquire(6, FOOT, 0, 4)).is_equal(2)
	assert_int(cache.acquire(5, FOOT, 1, 5)).is_equal(3)
	assert_int(cache.acquire(5, TRACKED, 0, 6)).is_equal(1)
	assert_int(cache.acquire(5, FOOT, 1, 7)).is_equal(3)
	assert_array(cache.last_used).is_equal([2, 6, 4, 7, 0])
	# A goal off the map and a class past the World's give -1 and take no slot.
	for key: Vector2i in [
		Vector2i(-1, 0), Vector2i(CELLS, 0), Vector2i(5, -1), Vector2i(5, classes)
	]:
		assert_int(cache.acquire(key.x, key.y, 0, 8)).is_equal(-1)
	assert_int(cache.acquire(CELLS - 1, FOOT, 0, 8)).is_equal(4)


func _recount_derives_every_slots_references_from_the_field_column(impl: int) -> void:
	var cache: RefCounted = _rig(impl, 4)
	var column: PackedInt32Array = [0, 2, -1, 2, 4, 2, -5, 0, 3]
	cache.recount(column, 9)
	assert_array(cache.ref_count).is_equal([2, 0, 3, 1])
	assert_int(cache.refs(2) + cache.refs(-1) + cache.refs(4) + cache.refs(99)).is_equal(3)
	# Only the first `count` rows count, and every recount starts from zero.
	cache.recount(column, 2)
	assert_array(cache.ref_count).is_equal([1, 0, 1, 0])
	cache.recount(column, 100)
	assert_array(cache.ref_count).is_equal([2, 0, 3, 1])
	cache.recount(column, 0)
	assert_array(cache.ref_count).is_equal([0, 0, 0, 0])


func test_recount_derives_every_slots_references_from_the_field_column() -> void:
	_under_both(_recount_derives_every_slots_references_from_the_field_column)


## Free slots first, then the oldest unreferenced slot (ties to the lower), never a referenced
## one; a full cache gives -1 but still shares a key, and a share refreshes the tick. An acquire()
## counts as a reference until the next recount(), so each recount below says nobody points at
## the slots handed out so far.
func _eviction_takes_the_oldest_unreferenced_slot_and_a_full_cache_gives_minus_one(
	impl: int
) -> void:
	var cache: RefCounted = _rig(impl, 3)
	assert_int(cache.acquire(1, FOOT, 0, 5)).is_equal(0)
	assert_int(cache.acquire(2, FOOT, 0, 3)).is_equal(1)
	# Slot 2 is free, so it is taken although slot 1 is older.
	assert_int(cache.acquire(3, FOOT, 0, 3)).is_equal(2)
	cache.recount(PackedInt32Array(), 0)
	# Slots 1 and 2 are oldest (tick 3) and tie: the lower goes.
	assert_int(cache.acquire(4, FOOT, 0, 6)).is_equal(1)
	assert_int(cache.acquire(5, FOOT, 0, 6)).is_equal(2)
	# Slot 0 is used again at tick 7, so slots 1 and 2 (tick 6) tie again.
	assert_int(cache.acquire(1, FOOT, 0, 7)).is_equal(0)
	cache.recount(PackedInt32Array(), 0)
	assert_int(cache.acquire(6, FOOT, 0, 8)).is_equal(1)
	# Slot 2 (tick 6) is the oldest but referenced: slot 0 (tick 7) goes.
	cache.recount(PackedInt32Array([2]), 1)
	assert_int(cache.acquire(7, FOOT, 0, 9)).is_equal(0)
	cache.recount(PackedInt32Array([0, 1, 2]), 3)
	assert_int(cache.acquire(8, FOOT, 0, 10)).is_equal(-1)
	assert_int(cache.acquire(7, FOOT, 0, 10)).is_equal(0)
	assert_array(cache.key_goal).is_equal([7, 6, 5])


func test_eviction_takes_the_oldest_unreferenced_slot_and_a_full_cache_gives_minus_one() -> void:
	_under_both(_eviction_takes_the_oldest_unreferenced_slot_and_a_full_cache_gives_minus_one)


## Row 99: every working slot advances by an equal share of the budget each call, whatever its
## request number; the cells that do not divide go to the lowest slots, one each. Three fields of
## 64 cells (slot 2 begins in the same call as the others) and calls of 40, 50 and 100 cells leave
## the slots at 14/13/13, then 31/30/29 cells, so the third call completes slots 0 and 1 (slot 1
## only because it gets the odd cell) and leaves slot 2 at 62 of 64.
func _advance_gives_every_working_field_an_equal_share(impl: int) -> void:
	var costs: PackedByteArray = _costs()
	var cache: RefCounted = _rig(impl, 3)
	for slot: int in 3:
		cache.acquire([0, 63, 7][slot], FOOT, 0, 3 - slot)
	assert_int(cache.advance(costs, 0) + cache.advance(costs, -4)).is_equal(0)
	assert_int(cache.advance(costs, 40)).is_equal(40)
	# All three began in the first call, in the same round, whatever their request numbers.
	for slot: int in 3:
		assert_int(cache.field(slot).cell_count).is_greater(0)
		assert_bool(cache.field(slot).complete).is_false()
	assert_int(cache.advance(costs, 50)).is_equal(50)
	assert_array([cache.field(0).complete, cache.field(1).complete]).is_equal([false, false])
	assert_int(cache.advance(costs, 100)).is_equal(100)
	(
		assert_array([cache.field(0).complete, cache.field(1).complete, cache.field(2).complete])
		. is_equal([true, true, false])
	)
	assert_int(cache.advance(costs, BIG)).is_equal(2)
	for slot: int in 3:
		assert_array(cache.field(slot).cost).is_equal(_lone(cache.key_goal[slot], FOOT, costs))
	assert_int(cache.advance(costs, BIG)).is_equal(0)
	# The request order is still the order of the acquire() calls (the oldest slots, 2 then 1,
	# take the new keys), but it no longer decides who is served: both begin in one call.
	cache.recount(PackedInt32Array(), 0)
	assert_int(cache.acquire(40, FOOT, 0, 10)).is_equal(2)
	assert_int(cache.acquire(50, FOOT, 0, 11)).is_equal(1)
	assert_int(cache.advance(costs, 10)).is_equal(10)
	assert_array([cache.field(2).goal_cell, cache.field(1).goal_cell]).is_equal([40, 50])


func test_advance_gives_every_working_field_an_equal_share() -> void:
	_under_both(_advance_gives_every_working_field_an_equal_share)


## A key the costs cannot integrate (the last class against costs one class short) completes at
## once with everything UNREACHED, and the same call goes on to the next field.
func test_a_key_the_costs_cannot_integrate_completes_at_once_and_does_not_stall_advance() -> void:
	var cache: FlowCache = _cache(2)
	cache.acquire(5, last_class, 0, 1)
	cache.acquire(7, FOOT, 0, 1)
	var short_costs: PackedByteArray = _costs().slice(0, last_class * CELLS)
	assert_int(cache.advance(short_costs, 100)).is_equal(64)
	assert_bool(cache.field(0).complete).is_true()
	assert_int(cache.field(0).cost.count(UNREACHED)).is_equal(100)
	assert_array(cache.field(1).cost).is_equal(_lone(7, FOOT, short_costs))
	assert_int(cache.advance(short_costs, 100)).is_equal(0)


## A field that completes at once and has `again` set is requested again, and the same call goes
## on to begin it a second time: a round that settled nothing but began a field is not the end of
## the call. One request for the key and one repeat make `requests` 2, and the slot ends ACTIVE.
func _a_round_that_only_began_an_instant_field_goes_on_to_its_repeat(impl: int) -> void:
	var rig: RefCounted = _rig(impl, 1)
	rig.acquire(5, FOOT, 0, 1)
	rig.flow.key_goal[0] = CELLS  # Off the map: begin() completes at once with nothing reached.
	rig.flow.again[0] = 1
	assert_int(rig.advance(_costs(), 100)).is_equal(0)
	assert_array([rig.status[0], rig.requests, rig.again[0]]).is_equal(
		[FlowCache.Status.ACTIVE, 2, 0]
	)


func test_a_round_that_only_began_an_instant_field_goes_on_to_its_repeat() -> void:
	_under_both(_a_round_that_only_began_an_instant_field_goes_on_to_its_repeat)


## Slots 0 and 1 are unreferenced, 2 and 3 referenced. A new map version drops the first two (the
## next new key takes slot 0, not the oldest unreferenced slot 1) and re-integrates the others,
## which serve the old costs until the swap and are then shared under the new version. Slot 3 has
## not completed its first integration (10 cells in), so it starts over.
func _invalidate_re_integrates_referenced_slots_and_drops_the_others(impl: int) -> void:
	var cache: RefCounted = _rig(impl, 4)
	for slot: int in 4:
		cache.acquire([0, 63, 7, 56][slot], FOOT, 0, [9, 3, 8, 7][slot])
	cache.advance(_costs(), classes * CELLS + 10)
	cache.recount(PackedInt32Array([2, 3]), 2)
	var old: PackedInt32Array = cache.field(2).cost.duplicate()
	var rock: PackedByteArray = _costs([3, 11, 19, 27, 35, 43, 51])
	cache.invalidate(1)
	assert_array(cache.status).is_equal([0, 0, 1, 1])
	assert_int(cache.acquire(20, FOOT, 1, 20)).is_equal(0)
	assert_int(cache.advance(rock, 5)).is_equal(5)
	assert_array(cache.field(2).cost).is_equal(old)
	cache.advance(rock, BIG)
	assert_array(cache.field(2).cost).is_equal(_lone(7, FOOT, rock))
	assert_array(cache.field(3).cost).is_equal(_lone(56, FOOT, rock))
	assert_array(cache.field(0).cost).is_equal(_lone(20, FOOT, rock))
	assert_bool(cache.field(2).cost == old).is_false()
	assert_int(cache.acquire(7, FOOT, 1, 30)).is_equal(2)
	# The same version again changes nothing.
	cache.invalidate(1)
	assert_int(cache.advance(rock, BIG)).is_equal(0)


func test_invalidate_re_integrates_referenced_slots_and_drops_the_others() -> void:
	_under_both(_invalidate_re_integrates_referenced_slots_and_drops_the_others)


## FlowField cannot see map_version, so a slot recycled for the same key on another version must
## not keep serving its finished costs (rock now closes the goal in).
func _a_slot_recycled_for_the_same_key_on_another_map_version_serves_nothing(impl: int) -> void:
	var cache: RefCounted = _rig(impl, 1)
	cache.acquire(0, FOOT, 0, 1)
	cache.advance(_costs(), BIG)
	cache.recount(PackedInt32Array(), 0)
	assert_int(cache.acquire(0, FOOT, 1, 2)).is_equal(0)
	assert_bool(cache.field(0).complete).is_false()
	assert_int(cache.field(0).cost.count(UNREACHED)).is_equal(100)
	assert_int(cache.field(0).best_neighbour(9)).is_equal(-1)
	var closed: PackedByteArray = _costs([1, 8, 9])
	cache.advance(closed, BIG)
	assert_array(cache.field(0).cost).is_equal(_lone(0, FOOT, closed))


func test_a_slot_recycled_for_the_same_key_on_another_map_version_serves_nothing() -> void:
	_under_both(_a_slot_recycled_for_the_same_key_on_another_map_version_serves_nothing)


## The plan's path: a slot dropped by invalidate (FREE) and re-acquired for its old key on the new
## map version must not serve the old map's finished costs.
func _a_slot_dropped_by_invalidate_and_re_acquired_for_its_old_key_serves_nothing(
	impl: int
) -> void:
	var cache: RefCounted = _rig(impl, 2)
	cache.acquire(0, FOOT, 0, 1)
	cache.advance(_costs(), BIG)
	assert_bool(cache.field(0).complete).is_true()
	cache.recount(PackedInt32Array(), 0)
	cache.invalidate(1)
	assert_int(cache.status[0]).is_equal(FlowCache.Status.FREE)
	assert_int(cache.acquire(0, FOOT, 1, 2)).is_equal(0)
	assert_bool(cache.field(0).complete).is_false()
	assert_int(cache.field(0).cost.count(UNREACHED)).is_equal(100)
	assert_int(cache.field(0).best_neighbour(9)).is_equal(-1)
	var closed: PackedByteArray = _costs([1, 8, 9])
	cache.advance(closed, BIG)
	assert_array(cache.field(0).cost).is_equal(_lone(0, FOOT, closed))


func test_a_slot_dropped_by_invalidate_and_re_acquired_for_its_old_key_serves_nothing() -> void:
	_under_both(_a_slot_dropped_by_invalidate_and_re_acquired_for_its_old_key_serves_nothing)


## A slot acquire() handed out counts as referenced until the next recount() rewrites the counts
## from the `field` column, so a unit that stored it never finds another goal's field there.
func _a_slot_handed_out_since_the_last_recount_is_never_given_to_another_key(impl: int) -> void:
	var cache: RefCounted = _rig(impl, 3)
	var column: PackedInt32Array = [cache.acquire(10, FOOT, 0, 1)]
	cache.recount(column, 1)
	assert_int(cache.refs(0)).is_equal(1)
	# Slots 1 and 2 are free; a new key in the same recount gap finds none to evict.
	assert_int(cache.acquire(20, FOOT, 0, 5)).is_equal(1)
	assert_int(cache.acquire(30, FOOT, 0, 5)).is_equal(2)
	assert_int(cache.acquire(40, FOOT, 0, 5)).is_equal(-1)
	assert_array(cache.key_goal).is_equal([10, 20, 30])
	# A share counts too, and the recount starts from the column again.
	assert_int(cache.acquire(20, FOOT, 0, 6)).is_equal(1)
	assert_array(cache.ref_count).is_equal([1, 2, 1])
	cache.recount(column, 1)
	assert_array(cache.ref_count).is_equal([1, 0, 0])


func test_a_slot_handed_out_since_the_last_recount_is_never_given_to_another_key() -> void:
	_under_both(_a_slot_handed_out_since_the_last_recount_is_never_given_to_another_key)


## Two new keys in one recount gap and one evictable slot: the first takes it, the second gets -1
## and the first unit's slot still holds the first key.
func _two_new_keys_in_one_recount_gap_cannot_share_the_one_evictable_slot(impl: int) -> void:
	var cache: RefCounted = _rig(impl, 2)
	cache.acquire(10, FOOT, 0, 1)
	cache.acquire(20, FOOT, 0, 2)
	cache.recount(PackedInt32Array([1]), 1)
	var first: int = cache.acquire(30, FOOT, 0, 5)
	var second: int = cache.acquire(40, FOOT, 0, 5)
	assert_array([first, second]).is_equal([0, -1])
	assert_array(cache.key_goal).is_equal([30, 20])
	# The next recount sees the unit that stored `first`.
	cache.recount(PackedInt32Array([1, first]), 2)
	assert_int(cache.acquire(40, FOOT, 0, 6)).is_equal(-1)


func test_two_new_keys_in_one_recount_gap_cannot_share_the_one_evictable_slot() -> void:
	_under_both(_two_new_keys_in_one_recount_gap_cannot_share_the_one_evictable_slot)


## invalidate() reads the same counts: a slot handed out since the last recount re-integrates
## instead of being dropped under the unit that stored it.
func _invalidate_keeps_a_slot_handed_out_since_the_last_recount(impl: int) -> void:
	var cache: RefCounted = _rig(impl, 2)
	cache.acquire(10, FOOT, 0, 1)
	cache.advance(_costs(), BIG)
	cache.recount(PackedInt32Array(), 0)
	assert_int(cache.acquire(20, FOOT, 0, 2)).is_equal(1)
	cache.invalidate(1)
	assert_array(cache.status).is_equal([FlowCache.Status.FREE, FlowCache.Status.WAITING])
	assert_array([cache.key_goal[1], cache.key_version[1]]).is_equal([20, 1])


func test_invalidate_keeps_a_slot_handed_out_since_the_last_recount() -> void:
	_under_both(_invalidate_keeps_a_slot_handed_out_since_the_last_recount)


## FlowCache.run never calls invalidate(): World.set_terrain() does, in the same call that bumps
## map_version (plan P26i). A map version that moved on without it leaves both slots as they were,
## their keys, status and requests, and the served field untouched; invalidate() then drops the
## unreferenced slot and re-requests the referenced one under the new version.
func _run_never_invalidates_a_slot_of_an_older_map_version(impl: int) -> void:
	var costs: PackedByteArray = _costs()
	var cache: RefCounted = _rig(impl, 2)
	cache.acquire(5, FOOT, 0, 1)
	cache.acquire(9, FOOT, 0, 1)
	cache.advance(costs, BIG)
	cache.recount(PackedInt32Array([1]), 1)
	var served: PackedInt32Array = cache.field(1).cost.duplicate()
	var requests: int = cache.requests
	cache.world.map_version = 3
	assert_int(cache.advance(costs, BIG)).is_equal(0)
	assert_array(cache.status).is_equal([FlowCache.Status.ACTIVE, FlowCache.Status.ACTIVE])
	assert_array(cache.key_version).is_equal([0, 0])
	assert_array(cache.ref_count).is_equal([0, 1])
	assert_int(cache.requests).is_equal(requests)
	assert_array(cache.field(1).cost).is_equal(served)
	cache.invalidate(3)
	assert_array(cache.status).is_equal([FlowCache.Status.FREE, FlowCache.Status.WAITING])
	assert_int(cache.key_version[1]).is_equal(3)
	assert_int(cache.requests).is_equal(requests + 1)


func test_run_never_invalidates_a_slot_of_an_older_map_version() -> void:
	_under_both(_run_never_invalidates_a_slot_of_an_older_map_version)


## A dropped slot whose integration was under way takes no more of advance()'s budget.
func _a_dropped_slot_that_was_still_integrating_takes_no_more_budget(impl: int) -> void:
	var costs: PackedByteArray = _costs()
	var cache: RefCounted = _rig(impl, 2)
	cache.acquire(5, FOOT, 0, 1)
	cache.acquire(7, FOOT, 0, 1)
	assert_int(cache.advance(costs, 20)).is_equal(20)
	assert_bool(cache.field(0).pending > 0).is_true()
	cache.recount(PackedInt32Array(), 0)
	cache.invalidate(1)
	assert_array(cache.status).is_equal([FlowCache.Status.FREE, FlowCache.Status.FREE])
	assert_int(cache.advance(costs, BIG)).is_equal(0)


func test_a_dropped_slot_that_was_still_integrating_takes_no_more_budget() -> void:
	_under_both(_a_dropped_slot_that_was_still_integrating_takes_no_more_budget)


## A waiting slot keeps its request number and a finished one takes the next, so the queue is not
## reordered: slot 0 was re-keyed after slot 1 and is still waiting, slot 1 had finished.
func _invalidate_numbers_the_requests_and_both_slots_begin_together(impl: int) -> void:
	var costs: PackedByteArray = _costs()
	var cache: RefCounted = _rig(impl, 2)
	cache.acquire(1, FOOT, 0, 1)
	cache.acquire(2, FOOT, 0, 2)
	cache.advance(costs, BIG)
	cache.recount(PackedInt32Array(), 0)
	assert_int(cache.acquire(3, FOOT, 0, 3)).is_equal(0)
	cache.recount(PackedInt32Array([0, 1]), 2)
	assert_array(cache.requested).is_equal([3, 2])
	cache.invalidate(1)
	assert_array(cache.requested).is_equal([3, 4])
	assert_int(cache.requests).is_equal(4)
	cache.advance(costs, 5)
	# Both are served in the same call (an equal share each), not the older request alone.
	assert_array(cache.status).is_equal([FlowCache.Status.ACTIVE, FlowCache.Status.ACTIVE])


func test_invalidate_numbers_the_requests_and_both_slots_begin_together() -> void:
	_under_both(_invalidate_numbers_the_requests_and_both_slots_begin_together)


## A map with more columns than rows (6 x 4, 24 cells): the cache hands its own cols and rows to
## every integration and bounds a goal by cols * rows.
func _a_map_with_more_columns_than_rows_is_bounded_and_integrated_with_both(impl: int) -> void:
	var cache: RefCounted = _rig(impl, 2, 6, 4)
	assert_array([cache.cols, cache.rows]).is_equal([6, 4])
	assert_array([cache.acquire(23, FOOT, 0, 1), cache.acquire(24, FOOT, 0, 1)]).is_equal([0, -1])
	assert_int(cache.acquire(0, TRACKED, 0, 1)).is_equal(1)
	var costs: PackedByteArray = PackedByteArray()
	costs.resize(classes * 24)
	costs.fill(10)
	costs[8] = 0
	costs[9] = 0
	costs[2 * 24 + 14] = 0
	# Rock cells settle nothing: 22 cells for the FOOT field, 23 for the TRACKED one.
	assert_int(cache.advance(costs, BIG)).is_equal(22 + 23)
	for slot: int in 2:
		var lone: FlowField = FlowField.new()
		lone.begin(cache.key_goal[slot], cache.key_class[slot], costs, 6, 4)
		lone.advance(BIG)
		assert_array(cache.field(slot).cost).is_equal(lone.cost)
		assert_int(cache.field(slot).cost.size()).is_equal(48)


func test_a_map_with_more_columns_than_rows_is_bounded_and_integrated_with_both() -> void:
	_under_both(_a_map_with_more_columns_than_rows_is_bounded_and_integrated_with_both)


## A number that is no slot has no field, also on a cache that has slots: GDScript would read
## Array[-1] from the end, and acquire() answers -1 when it finds no slot.
func test_field_of_a_number_that_is_no_slot_is_null() -> void:
	var cache: FlowCache = _cache(2)
	assert_object(cache.field(-1)).is_null()
	assert_object(cache.field(2)).is_null()
	assert_object(cache.field(1)).is_not_null()


func test_configure_sizes_every_slot_and_resets_the_cache() -> void:
	var cache: FlowCache = _cache(2)
	cache.acquire(3, FOOT, 0, 1)
	cache.configure(4, 4, 1, 3)
	assert_array(cache.status).is_equal([0, 0, 0])
	assert_int(cache.requests).is_equal(0)
	assert_array([cache.fields.size(), cache.field(2).cost.size()]).is_equal([3, 36])
	assert_array([cache.acquire(16, 0, 0, 1), cache.acquire(3, TRACKED, 0, 1)]).is_equal([-1, -1])
	for slots: int in [0, -2]:
		cache.configure(8, 8, classes, slots)
		cache.recount(PackedInt32Array([0, 1]), 2)
		assert_array([cache.acquire(0, 0, 0, 1), cache.advance(_costs(), 9)]).is_equal([-1, 0])
		assert_array([cache.refs(0), cache.field(0)]).is_equal([0, null])


## configure() allocates every array of every slot; acquire, advance (slices, swaps, an unusable
## key), recount and invalidate then change no size, and no array is replaced (cost and next may
## trade places).
func _no_array_changes_size_or_identity_after_configure(impl: int) -> void:
	var cache: RefCounted = _rig(impl, 2)
	var before: Array = _arrays(cache)
	var size_of: Callable = func(array: Variant) -> int: return array.size()
	var field_sizes: Array = [100, 100, 100, 512, 100, 100]
	var sizes: Array = [2, 2, 2, 2, 2, 2, 2, 2] + field_sizes + field_sizes
	assert_array(before.map(size_of)).is_equal(sizes)
	# Costs one class short make a key of the last class unusable; a World has every class.
	var short_costs: PackedByteArray = _costs().slice(0, last_class * CELLS)
	if impl == SimImpls.Impl.NATIVE:
		short_costs = _costs()
	for version: int in 3:
		var costs: PackedByteArray = _costs([version + 1, 20])
		for step: int in 6:
			cache.acquire((version * 7 + step * 5) % CELLS, step % classes, version, step)
			cache.recount(PackedInt32Array([0, step % 2]), 2)
			cache.advance(short_costs if step % classes == last_class else costs, 30 * step)
		cache.invalidate(version + 1)
		cache.advance(costs, BIG)
	var after: Array = _arrays(cache)
	assert_array(after.map(size_of)).is_equal(sizes)
	for array: Variant in before:
		var kept: bool = after.any(func(other: Variant) -> bool: return is_same(other, array))
		assert_bool(kept).is_true()


func test_no_array_changes_size_or_identity_after_configure() -> void:
	_under_both(_no_array_changes_size_or_identity_after_configure)
