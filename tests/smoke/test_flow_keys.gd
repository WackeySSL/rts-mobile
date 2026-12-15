extends GdUnitTestSuite
## The flow-cache diagnostic (P1215-1b): what fills the flow cache when every slot is referenced.
## `SmokeCount` counts each slot of a full tick once, by the most common kind and owner of its rows,
## the match record carries it as `flow_full_keys` and the balance summary sums it into one table
## (`FlowKeysSummary`). Report only: it reads the World and changes nothing.

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const SmokeCount: GDScript = preload("res://tests/smoke/smoke_count.gd")
const FlowKeysSummary: GDScript = preload("res://tests/smoke/flow_keys_summary.gd")


func test_a_full_tick_counts_each_slot_by_its_rows_kind_and_owner() -> void:
	# The flow-cache diagnostic (P1215-1b): a full tick gives one slot-tick per slot with rows, to
	# the most common kind (a working harvester is `harvest`, else the order) and owner.
	var world: World = Smoke.world_of(1, Smoke.FLATS)
	var counter: SmokeCount = SmokeCount.new(2)
	world.events = PackedInt32Array()
	var slots: int = world.flow.ref_count.size()
	world.flow.ref_count.fill(1)
	world.field.fill(-1)
	world.harvest_mode.fill(World.HarvestMode.IDLE)
	world.order.fill(World.Order.IDLE)
	var rows: Array[int] = []
	for player: int in [1, 2]:
		for row: int in world.unit_count():
			if world.owner[row] == player and rows.size() < (3 if player == 1 else 5):
				rows.append(row)
	assert_int(rows.size()).is_equal(5)
	# Slot 0: two of player 1 on ATTACK_MOVE and one harvesting; slot 1: player 2 alone on MOVE;
	# slot 2: player 2 harvesting alone. The other slots hold no row and count nothing.
	world.field[rows[0]] = 0
	world.order[rows[0]] = World.Order.ATTACK_MOVE
	world.field[rows[1]] = 0
	world.order[rows[1]] = World.Order.ATTACK_MOVE
	world.field[rows[2]] = 0
	world.harvest_mode[rows[2]] = World.HarvestMode.RETURN
	world.field[rows[3]] = 1
	world.order[rows[3]] = World.Order.MOVE
	world.field[rows[4]] = 2
	world.harvest_mode[rows[4]] = World.HarvestMode.SEEK
	counter.after_step(world)
	counter.after_step(world)
	assert_int(counter.flow_full_ticks).is_equal(2)
	var keys: Dictionary = counter.flow_full_keys()
	assert_dict(keys["kinds"]).is_equal({"attack_move": 2, "move": 2, "harvest": 2})
	assert_dict(keys["players"]).is_equal({"1": 2, "2": 4})
	assert_int(keys["lone"]).is_equal(4)
	assert_int(keys["rows"]).is_equal(10)
	assert_int(slots).is_greater(2)
	# Near: slots 0 and 1 one tile apart (same class), slot 2 far off: 2 of 3 slot-ticks a tick.
	var cols: int = world.flow.cols
	world.flow.key_class.fill(0)
	world.flow.key_goal[0] = 10 * cols + 10
	world.flow.key_goal[1] = 11 * cols + 11
	world.flow.key_goal[2] = 30 * cols + 30
	var near: int = counter.flow_full_near
	counter.after_step(world)
	assert_int(counter.flow_full_near - near).is_equal(2)
	world.flow.ref_count[3] = 0  # Not full: nothing more is counted.
	counter.after_step(world)
	assert_int(counter.flow_full_keys()["rows"]).is_equal(15)


func test_the_flow_cache_diagnostic_sums_slot_ticks_by_kind_and_faction() -> void:
	var matches: Array = []
	for index: int in 2:
		var record: Dictionary = _record(1001 + index, "timeout", 0, {"flow": 3})
		record["flow_full_keys"] = {
			"kinds": {"move": 4, "harvest": 2},
			"players": {"1": 5, "2": 1},
			"lone": 3,
			"rows": 12,
			"near": 2,
		}
		matches.append(record)
	matches.append(_record(1003, "timeout", 0))  # An older record: no keys, nothing counted.
	var keys: Dictionary = FlowKeysSummary.build(matches)
	assert_dict(keys["kinds"]).is_equal({"move": 8, "harvest": 4})
	var first: Dictionary = matches[0]
	var factions: Dictionary = {}
	for player: Dictionary in first["players"]:
		factions[str(int(player["player"]))] = String(player["faction"])
	assert_int(keys["factions"][factions["1"]]).is_equal(10)
	assert_int(keys["slots"]).is_equal(12)
	assert_int(keys["lone"]).is_equal(6)
	assert_int(keys["rows"]).is_equal(24)
	assert_int(keys["near"]).is_equal(4)
	var lines: PackedStringArray = PackedStringArray()
	FlowKeysSummary.append_lines(keys, lines)
	var text: String = "\n".join(lines)
	assert_str(text).contains("### Flow cache when full (diagnostic, P1215-1b)")
	assert_str(text).contains("| kind | move | 8 | 667 |")
	assert_str(text).contains("one row only: 500 per-mille")
	assert_str(text).contains("within 2 tiles: 333 per-mille; rows per slot: 2.0")
	assert_dict(FlowKeysSummary.build([_record(1004, "timeout", 0)])).is_empty()


func test_a_field_build_counts_the_ticks_from_its_request_to_its_complete_field() -> void:
	var world: World = Smoke.world_of(1, Smoke.FLATS)
	var counter: SmokeCount = SmokeCount.new(2)
	world.events = PackedInt32Array()
	var flow: FlowCache = world.flow
	flow.status.fill(FlowCache.Status.FREE)
	counter.after_step(world)
	# Slot 0 is requested (number 7) and completes three ticks later; slot 1 completes at once.
	flow.status[0] = FlowCache.Status.WAITING
	flow.requested[0] = 7
	flow.fields[0].complete = false
	flow.status[1] = FlowCache.Status.ACTIVE
	flow.requested[1] = 8
	flow.fields[1].complete = true
	world.tick = 100
	counter.after_step(world)
	assert_dict(counter.flow_build).is_equal({"0": 1})
	world.tick = 102
	counter.after_step(world)
	world.tick = 103
	flow.fields[0].complete = true
	counter.after_step(world)
	counter.after_step(world)  # Done: counted once.
	assert_dict(counter.flow_build).is_equal({"0": 1, "3": 1})
	flow.requested[0] = 9  # A new request in the same slot starts again.
	flow.fields[0].complete = false
	world.tick = 110
	counter.after_step(world)
	world.tick = 125
	flow.fields[0].complete = true
	counter.after_step(world)
	assert_dict(counter.flow_build).is_equal({"0": 1, "3": 1, "15": 1})


func test_the_summary_merges_the_build_times_into_a_median_and_a_p95() -> void:
	var one: Dictionary = _record(1, "timeout", 0)
	one["flow_build"] = {"0": 10, "4": 5}
	var two: Dictionary = _record(2, "timeout", 0)
	two["flow_build"] = {"4": 3, "40": 2}
	var times: Dictionary = FlowKeysSummary.build_times([one, two, _record(3, "timeout", 0)])
	# 20 fields: 10 at 0, 8 at 4, 2 at 40; the 10th is 0, the 19th is 40.
	assert_dict(times).is_equal({"median": 0, "p95": 40, "max": 40, "fields": 20})
	var summary: Dictionary = {}
	FlowKeysSummary.add_to(summary, [one, two])
	assert_bool(summary.has("flow_build")).is_true()
	assert_bool(summary.has("flow_keys")).is_false()  # No full tick in either record.
	var lines: PackedStringArray = PackedStringArray()
	FlowKeysSummary.append_all(summary, lines)
	assert_str("\n".join(lines)).contains(
		"median 0, 95th percentile 40, longest 40, over 20 fields."
	)
	var empty: Dictionary = {}
	FlowKeysSummary.add_to(empty, [_record(4, "timeout", 0)])
	assert_dict(empty).is_empty()


## A timeout record of `match_seed` with a fossil player 1 and a renew player 2.
func _record(match_seed: int, end: String, _winner: int, options: Dictionary = {}) -> Dictionary:
	return {
		"seed": match_seed,
		"end": end,
		"flow_full_ticks": options.get("flow", 0),
		"players": [{"player": 1, "faction": "fossil"}, {"player": 2, "faction": "renew"}],
	}
