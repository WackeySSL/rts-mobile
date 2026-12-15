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


## A timeout record of `match_seed` with a fossil player 1 and a renew player 2.
func _record(match_seed: int, end: String, _winner: int, options: Dictionary = {}) -> Dictionary:
	return {
		"seed": match_seed,
		"end": end,
		"flow_full_ticks": options.get("flow", 0),
		"players": [{"player": 1, "faction": "fossil"}, {"player": 2, "faction": "renew"}],
	}
