extends GdUnitTestSuite
## The close-out facts of `smoke_closeout.gd` (report only): their keys, and the reach and ghost
## rules on a hand-made World.

const Closeout: GDScript = preload("res://tests/smoke/smoke_closeout.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")

const FACT_KEYS: Array[String] = [
	"army",
	"base",
	"base_kind",
	"enemy_buildings",
	"enemy_seen_ago",
	"flow_slots",
	"flow_slots_used",
	"hold",
	"moves",
	"search",
	"standoff",
	"wave",
]


func test_a_short_match_reports_every_fact_for_each_ai() -> void:
	var levels: Array[String] = ["normal", "normal"]
	var record: Dictionary = Smoke.play(1, 60, "cross", levels)
	for player: Dictionary in record["players"]:
		var facts: Dictionary = player["closeout"]
		var keys: Array = facts.keys()
		keys.sort()
		assert_array(keys).is_equal(FACT_KEYS)
		(
			assert_bool(facts["base_kind"] in ["none", "search", "sweep", "producer", "estimate"])
			. is_true()
		)
		assert_int(facts["flow_slots_used"]).is_less_equal(facts["flow_slots"])
		assert_int(facts["enemy_buildings"].size()).is_less_equal(Closeout.BUILDINGS_MAX)
		for building: Dictionary in facts["enemy_buildings"]:
			assert_bool(building["visible"] and not building["explored"]).is_false()
			assert_int(building["hp"]).is_less_equal(building["hp_max"])
		if not facts["wave"].is_empty():
			assert_int(facts["wave"]["list"].size()).is_less_equal(Closeout.MEMBERS_MAX)
		assert_int(facts["hold"]["idle_free"]).is_less_equal(facts["hold"]["idle"])
		# The base estimate is set at the first think, so it has moved at least once.
		assert_int(facts["moves"]["base_moves"]).is_greater_equal(1)
		assert_int(facts["moves"]["base_moved_tick"]).is_between(0, record["ticks"])


## The watch counts a change of the base estimate or the wave's goal once, at its tick.
func test_the_watch_notes_each_move_once() -> void:
	var levels: Array[String] = ["normal", "normal"]
	var setup: Dictionary = Smoke.start(1, "cross", levels)
	var controllers: Array[AiController] = setup["controllers"]
	var watch: RefCounted = Closeout.Watch.new(controllers)
	var memory: AiMemory = (controllers[0] as OpponentAi).memory
	var world: World = setup["world"]
	memory.squad_goal_x.resize(AiArmy.WAVE + 1)
	memory.squad_goal_y.resize(AiArmy.WAVE + 1)
	memory.squad_goal_x[AiArmy.WAVE] = AiMemory.NONE  # No goal yet: not a move.
	memory.squad_goal_y[AiArmy.WAVE] = AiMemory.NONE
	memory.base_x = 5
	memory.base_y = 6
	world.tick = 40
	watch.each_tick(world)
	world.tick = 41
	watch.each_tick(world)
	assert_dict(watch.moves(0)).contains_key_value("base_moved_tick", 40)
	assert_dict(watch.moves(0)).contains_key_value("base_moves", 1)
	memory.base_x = 9
	memory.squad_goal_x[AiArmy.WAVE] = 3
	world.tick = 55
	watch.each_tick(world)
	assert_dict(watch.moves(0)).is_equal(
		{"base_moved_tick": 55, "base_moves": 2, "goal_moved_tick": 55, "goal_moves": 1}
	)
	assert_dict(watch.moves(5)).is_empty()


func test_a_controller_that_is_not_the_opponent_reports_nothing() -> void:
	var world: World = Rig.world_of([], 8, 8)
	assert_dict(Closeout.facts(world, AiController.new(), 1)).is_empty()


## The reach walk: 8-connected over passable cells, a diagonal only past two open sides, nothing
## through rock; an off-map start reaches nothing.
func test_the_reach_walk_goes_round_rock_and_never_cuts_a_corner() -> void:
	var world: World = Rig.world_of([], 6, 3)
	# Rock at (2, 0) and (2, 1): the only way past is (2, 2).
	for tile: Vector2i in [Vector2i(2, 0), Vector2i(2, 1)]:
		_block(world, tile)
	var grid: PackedByteArray = Closeout._reach(world, Vector2i(0, 0), World.MoveClass.TRACKED)
	assert_int(grid[0 * 6 + 5]).is_equal(1)  # Round through (2, 2).
	assert_int(grid[0 * 6 + 2]).is_equal(0)
	_block(world, Vector2i(2, 2))
	grid = Closeout._reach(world, Vector2i(0, 0), World.MoveClass.TRACKED)
	assert_int(grid[0 * 6 + 5]).is_equal(0)  # Walled off.
	(
		assert_bool(Closeout._reach(world, Vector2i(-1, 0), World.MoveClass.TRACKED).is_empty())
		. is_true()
	)


## Closes `tile` to TRACKED (its cell in the class's plane of `move_cost`).
func _block(world: World, tile: Vector2i) -> void:
	var cells: int = world.map_cols * world.map_rows
	world.move_cost[World.MoveClass.TRACKED * cells + tile.y * world.map_cols + tile.x] = 0
