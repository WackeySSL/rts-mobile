extends GdUnitTestSuite
## The HQ rebuild (plan row P867, `AiRebuild`, `AiDifficultyDef.rebuild_hq`): with no Headquarters
## left but a vehicle factory and the radar, Normal and Hard queue one HQ vehicle (the Spudder for
## Ironward) and DEPLOY it at the last Headquarters' origin, or at the first tile of the economy's
## dense set there that the known ground accepts; Easy never does. The rig is the shipped fossil
## mirror on Kestrel Flats with the fog opened: player 1's Headquarters is destroyed after a factory
## and a radar stand beside it.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")

var _world: World = null
var _economy: AiEconomy = null
var _memory: AiMemory = null
var _anchor: Vector2i = Vector2i(-1, -1)


func before_test() -> void:
	_world = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	AiRig.explore_all(_world)
	_world.credits[1] = 5000
	_memory = AiMemory.create(Rig.def_of("fossil"))
	_economy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	var view: PlayerView = PlayerView.of(_world, 1)
	_economy._resolve(view)
	_economy._take_census(view)
	_anchor = _world.footprint_origin(_hq_row())
	_stand("vehicle_factory")
	_stand("fossil_radar")


## While the Headquarters stands nothing is sent; the rebuild keeps its origin as the anchor.
func test_with_a_headquarters_nothing_is_sent_and_its_origin_is_kept() -> void:
	var rebuild: AiRebuild = _rebuild("normal")
	assert_int(_run(rebuild).size()).is_equal(0)
	assert_that(rebuild._anchor).is_equal(_anchor)


## Headquarters gone, factory and radar standing: one QUEUE of the Spudder, and its price is held
## back from production; a second think queues no second one while it waits in the queue.
func test_with_no_headquarters_it_queues_one_vehicle_and_holds_its_price() -> void:
	var rebuild: AiRebuild = _rebuild("normal")
	_run(rebuild)
	_destroy_hq()
	var sent: Array[Command] = _run(rebuild)
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].type).is_equal(Command.Type.QUEUE)
	assert_int(sent[0].payload[0]).is_equal(_type("fossil_hq_vehicle"))
	assert_int(_memory.reserve_credits).is_equal(_world.type_cost[_type("fossil_hq_vehicle")])
	_queue_in_world(_type("fossil_hq_vehicle"))
	assert_int(_run(rebuild).size()).is_equal(0)


## No vehicle factory, or no radar (the Spudder's requirement): nothing is queued.
func test_without_the_factory_or_the_radar_nothing_is_queued() -> void:
	for missing: String in ["vehicle_factory", "fossil_radar"]:
		before_test()
		var rebuild: AiRebuild = _rebuild("normal")
		_run(rebuild)
		_destroy("%s" % missing)
		_destroy_hq()
		assert_int(_run(rebuild).size()).override_failure_message(missing).is_equal(0)


## Too few credits: nothing is queued, but the price is held so production saves it up.
func test_short_of_credits_it_saves_up() -> void:
	var rebuild: AiRebuild = _rebuild("normal")
	_run(rebuild)
	_destroy_hq()
	_world.credits[1] = 10
	assert_int(_run(rebuild).size()).is_equal(0)
	assert_int(_memory.reserve_credits).is_equal(_world.type_cost[_type("fossil_hq_vehicle")])


## The vehicle stands: DEPLOY at the old Headquarters' origin.
func test_a_vehicle_deploys_at_the_old_origin() -> void:
	var rebuild: AiRebuild = _rebuild("hard")
	_run(rebuild)
	_destroy_hq()
	var id: int = _vehicle()
	var sent: Array[Command] = _run(rebuild)
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].type).is_equal(Command.Type.DEPLOY)
	assert_array(Array(sent[0].unit_ids)).is_equal([id])
	assert_that(_tile(sent[0])).is_equal(_anchor)


## The old origin is taken (a building stands on it): the first accepted tile of the dense set,
## which the known ground accepts; a refusal there makes the next DEPLOY take the next one.
func test_a_taken_origin_sends_it_to_the_first_accepted_tile_and_a_refusal_to_the_next() -> void:
	var rebuild: AiRebuild = _rebuild("normal")
	_run(rebuild)
	_destroy_hq()
	_world.add_building(1, _type("power_plant"), _anchor.x, _anchor.y)
	var id: int = _vehicle()
	var view: PlayerView = PlayerView.of(_world, 1)
	var row: int = view.row_of(id)
	assert_int(view.deploy_placement(row, _anchor.x, _anchor.y)).is_not_equal(Placement.Reason.OK)
	var first: Vector2i = _tile(_run(rebuild)[0])
	assert_bool(first == _anchor).is_false()
	assert_int(view.deploy_placement(row, first.x, first.y)).is_equal(Placement.Reason.OK)
	_world.tick += 10  # The DEPLOY landed and was refused: the vehicle stands on it with no spot.
	_park(id, first)
	var second: Vector2i = _tile(_run(rebuild)[0])
	assert_bool(second == first).is_false()
	assert_int(view.deploy_placement(row, second.x, second.y)).is_equal(Placement.Reason.OK)
	# Refused once, passed over for good: a later refusal of the second leaves the first out too.
	_world.tick += 10
	_park(id, second)
	var third: Vector2i = _tile(_run(rebuild)[0])
	assert_bool(third == first or third == second).is_false()


## A DEPLOY the sim dropped (the vehicle still in the factory's door) or one that stopped short of
## the spot is no refusal: the next DEPLOY goes to the same tile, the old origin.
func test_a_dropped_deploy_is_sent_again_to_the_same_tile() -> void:
	var rebuild: AiRebuild = _rebuild("normal")
	_run(rebuild)
	_destroy_hq()
	_vehicle()
	assert_that(_tile(_run(rebuild)[0])).is_equal(_anchor)
	assert_int(_run(rebuild).size()).is_equal(0)  # Not landed yet.
	for _again: int in 3:
		_world.tick += 10
		assert_that(_tile(_run(rebuild)[0])).is_equal(_anchor)


## A vehicle on its way (a deploy cell set) gets no second DEPLOY.
func test_a_vehicle_on_its_way_gets_no_second_deploy() -> void:
	var rebuild: AiRebuild = _rebuild("normal")
	_run(rebuild)
	_destroy_hq()
	var id: int = _vehicle()
	_world.deploy_cell[_world.index_of(id)] = _anchor.y * _world.map_cols + _anchor.x + 1
	assert_int(_run(rebuild).size()).is_equal(0)


## Easy (and a null level) never rebuilds; a side that never had a Headquarters neither.
func test_easy_never_rebuilds_and_nor_does_a_side_that_never_had_one() -> void:
	assert_int(Rig.level_of("easy").rebuild_hq).is_equal(0)
	assert_int(Rig.level_of("normal").rebuild_hq).is_equal(1)
	assert_int(Rig.level_of("hard").rebuild_hq).is_equal(1)
	var easy: AiRebuild = _rebuild("easy")
	var fresh: AiRebuild = _rebuild("normal")
	_run(easy)
	_destroy_hq()
	assert_int(_run(easy).size()).is_equal(0)
	assert_int(_run(fresh).size()).is_equal(0)
	assert_int(AiRebuild.create(null, 1)._on as int).is_equal(0)


## Mirrored seats: both players lose their Headquarters with its origin taken, and their vehicles
## go to tiles that are each other's mirror image (the economy's frame turns the dense set).
func test_mirrored_seats_choose_mirrored_tiles() -> void:
	var tiles: Array[Vector2i] = []
	var anchors: Array[Vector2i] = []
	_destroy("vehicle_factory")  # The rig's factory and radar stand by player 1 only.
	_destroy("fossil_radar")
	var plant: int = _type("power_plant")
	var plant_far: Vector2i = (
		Vector2i(_world.map_cols, _world.map_rows)
		- Vector2i(_world.type_foot_w[plant], _world.type_foot_h[plant])
	)
	for player: int in [1, 2]:
		var economy: AiEconomy = AiEconomy.create(
			Rig.def_of("fossil"), Rig.level_of("normal"), player
		)
		var memory: AiMemory = AiMemory.create(Rig.def_of("fossil"))
		var view: PlayerView = PlayerView.of(_world, player)
		economy._resolve(view)
		economy._take_census(view)
		economy._orient(view, memory, false)
		var rebuild: AiRebuild = AiRebuild.create(Rig.level_of("normal"), player)
		var out: Array[Command] = []
		memory.commands_left = 99
		rebuild.run(view, memory, economy, out)
		anchors.append(rebuild._anchor)
		tiles.append(Vector2i(-1, -1))
		var hq: int = _type("headquarters")
		for row: int in _world.unit_count():
			if _world.owner[row] == player and _world.type_index[row] == hq:
				_world.hp[row] = 0
		_world.remove_dead()
		# The blocker on the origin, mirrored for player 2 (a 2 x 2 on a 3 x 3 origin).
		var block: Vector2i = _anchor if player == 1 else plant_far - _anchor
		_world.add_building(player, plant, block.x, block.y)
		var at: Vector2i = rebuild._anchor + Vector2i(-2, 1)
		AiRig.add_unit_of(_world, player, "fossil_hq_vehicle", at.x * 1000 + 500, at.y * 1000 + 500)
		out.clear()
		memory.commands_left = 99
		rebuild.run(PlayerView.of(_world, player), memory, economy, out)
		assert_int(out.size()).is_equal(1)
		tiles[player - 1] = _tile(out[0])
	var size: Vector2i = Vector2i(
		_world.type_foot_w[_type("headquarters")], _world.type_foot_h[_type("headquarters")]
	)
	var far: Vector2i = Vector2i(_world.map_cols, _world.map_rows) - size
	assert_that(anchors[1]).is_equal(far - anchors[0])  # The rig is a half turn.
	assert_that(tiles[1]).is_equal(far - tiles[0])


func _rebuild(level: String) -> AiRebuild:
	return AiRebuild.create(Rig.level_of(level), 1)


## One run of `rebuild` on player 1's view with every Command allowed; the Commands sent.
func _run(rebuild: AiRebuild) -> Array[Command]:
	_memory.commands_left = 99
	_memory.reserve_credits = 0
	var out: Array[Command] = []
	rebuild.run(PlayerView.of(_world, 1), _memory, _economy, out)
	return out


func _type(id: String) -> int:
	return AiRig.type_of(_world, id)


func _hq_row() -> int:
	for row: int in _world.unit_count():
		if _world.owner[row] == 1 and _world.type_index[row] == _type("headquarters"):
			return row
	return -1


func _destroy_hq() -> void:
	_destroy("headquarters")


func _destroy(id: String) -> void:
	for row: int in _world.unit_count():
		if _world.owner[row] == 1 and _world.type_index[row] == _type(id):
			_world.hp[row] = 0
	_world.remove_dead()


## A complete own `id` building on the first tile near the Headquarters where it may stand.
func _stand(id: String) -> void:
	var type: int = _type(id)
	var view: PlayerView = PlayerView.of(_world, 1)
	for reach: int in range(4, 14):
		for dy: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				var at: Vector2i = _anchor + Vector2i(dx, dy)
				if view.placement(type, at.x, at.y) == Placement.Reason.OK:
					_world.add_building(1, type, at.x, at.y)
					return
	fail("no tile for %s" % id)


## A complete own Spudder beside the old Headquarters; its id.
func _vehicle() -> int:
	var at: Vector2i = _anchor + Vector2i(-2, 1)
	return AiRig.add_unit_of(_world, 1, "fossil_hq_vehicle", at.x * 1000 + 500, at.y * 1000 + 500)


func _queue_in_world(type: int) -> void:
	var queue: int = World.TABS + World.Tab.VEHICLES
	_world.queue_type[queue * _world.queue_slots] = type
	_world.queue_count[queue] = 1


@warning_ignore("integer_division")
func _tile(command: Command) -> Vector2i:
	return Vector2i(command.target_x / 1000, command.target_y / 1000)


## Puts the unit `id` on the centre of `tile`, as if it had driven there and stopped.
func _park(id: int, tile: Vector2i) -> void:
	var row: int = _world.index_of(id)
	_world.pos_x[row] = tile.x * World.MILLI_PER_TILE + World.TILE_CENTRE
	_world.pos_y[row] = tile.y * World.MILLI_PER_TILE + World.TILE_CENTRE
