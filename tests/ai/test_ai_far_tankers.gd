extends GdUnitTestSuite
## Long walks (plan row P697k): a refinery placed with its dock more than `far_walk` from the known
## own-kind ore wants `far_walk_tankers` more tankers, never for more refineries than stand; at
## `far_walk` or under, and with the fields at 0, nothing changes. The rig is P697i's: the fossil
## mirror on Kestrel Flats with the fog opened. Its first refinery's walk is measured, and the
## threshold is set either side of it, so the test does not depend on the map's distances.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")


func test_the_levels_data() -> void:
	var want: Dictionary[String, Array] = {"easy": [0, 0], "normal": [110, 1], "hard": [110, 1]}
	for level: String in want:
		var def: AiDifficultyDef = Rig.level_of(level)
		assert_array([def.far_walk, def.far_walk_tankers]).is_equal(want[level])


func test_a_refinery_over_the_far_walk_wants_one_more_tanker() -> void:
	var walk: int = _measured_walk()
	assert_int(walk).is_greater(0)
	# Just under the walk: far, one more tanker for the one refinery that stands.
	var world: World = _flats()
	var economy: AiEconomy = _economy(walk - 1, 1)
	_place_with(world, economy)
	assert_int(economy._far_placed).is_equal(1)
	_think(world, economy)
	assert_int(economy._far_tankers()).is_equal(1)


func test_a_refinery_at_the_far_walk_or_under_wants_none() -> void:
	var walk: int = _measured_walk()
	var world: World = _flats()
	var economy: AiEconomy = _economy(walk, 1)  # Not more than the walk: not far.
	_place_with(world, economy)
	_think(world, economy)
	assert_array([economy._far_placed, economy._far_tankers()]).is_equal([0, 0])


func test_off_wants_none_and_a_lost_refinery_takes_its_tankers_away() -> void:
	var walk: int = _measured_walk()
	for fields: Vector2i in [Vector2i(0, 1), Vector2i(walk - 1, 0)]:
		var world: World = _flats()
		var economy: AiEconomy = _economy(fields.x, fields.y)
		_place_with(world, economy)
		_think(world, economy)
		assert_int(economy._far_tankers()).override_failure_message(str(fields)).is_equal(0)
	# Far, then the refinery dies: no more extra tankers than refineries stand.
	var world: World = _flats()
	var economy: AiEconomy = _economy(walk - 1, 1)
	var tile: Vector2i = _place_with(world, economy)
	for row: int in world.unit_id.size():
		var at: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row]) / 1000
		if world.owner[row] == 1 and world.type_ids[world.type_index[row]] == &"refinery":
			if at - tile == Vector2i.ONE:
				world.hp[row] = 0
	var before: int = economy._far_placed
	AiRig.step(world, AiRig.loop_of(world))
	_think(world, economy)
	assert_int(economy._far_placed).is_greater_equal(before)
	assert_int(economy._far_tankers()).is_equal(
		economy._far_extra * mini(economy._far_placed, economy._refineries)
	)
	assert_int(economy._far_tankers()).is_less_equal(economy._far_extra * economy._refineries)


## The walk from the known ore to the dock of the first refinery a plain Normal economy places.
func _measured_walk() -> int:
	var world: World = _flats()
	var economy: AiEconomy = _economy(0, 0)
	var tile: Vector2i = _place_with(world, economy)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	economy._dense_for = Vector3i(-1, -1, -1)
	economy._dense_by_walk(view, head)
	return economy._tile_walk(view, head, tile)


func _flats() -> World:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	AiRig.explore_all(world)
	return world


## Normal's fossil economy for player 1 with the long-walk fields `walk` and `extra`.
func _economy(walk: int, extra: int) -> AiEconomy:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate() as AiDifficultyDef
	level.far_walk = walk
	level.far_walk_tankers = extra
	return AiEconomy.create(Rig.def_of("fossil"), level, 1)


## One economy run on a fresh view (the census counts the refineries that stand).
func _think(world: World, economy: AiEconomy) -> void:
	var mind: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	mind.commands_left = 99
	economy.run(
		PlayerView.of(world, 1),
		mind,
		DetRandom.create(1, DetRandom.STREAM_AI_BASE),
		[] as Array[Command]
	)


## The top-left tile `economy` places a ready refinery on (the PLACE is applied as a complete
## building), as P697i's suite does; (-1, -1) when none within 1200 thinks.
@warning_ignore("integer_division")
func _place_with(world: World, economy: AiEconomy) -> Vector2i:
	var type: int = AiRig.type_of(world, "refinery")
	var queue: int = 1 * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var mind: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	for _think: int in 1200:
		mind.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, 1), mind, DetRandom.create(1, DetRandom.STREAM_AI_BASE), out
		)
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				var col: int = command.target_x / 1000
				var line: int = command.target_y / 1000
				world.add_building(1, type, col, line)
				return Vector2i(col, line)
	return Vector2i(-1, -1)
