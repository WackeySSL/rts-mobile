extends GdUnitTestSuite
## The HQ vehicle's proof as a scripted match (plan row P868, ADR 0063): Kestrel Flats with the real
## data, seed 42, through MatchLoop, only Commands. Player 1 (Ironward) starts with its
## Headquarters, a vehicle factory, a Signal Mast and a Turbine Hall beside it, and enough credits.
## It queues the Spudder, waits for it to roll out, drives it east, then deploys it on open ground
## far out of the first Headquarters' build reach. A Turbine Hall placed there is refused before the
## deploy (no reach) and starts after it, next to the new Headquarters, and finishes. Both
## Headquarters stand at the end; the vehicle is gone without a loss, and the match goes on.

const Rig: GDScript = preload("res://tests/sim/support/kestrel_rig.gd")
const PLAYER: int = 1
## Player 1's base on Kestrel Flats: its Headquarters stands at (7, 7), 3 x 3.
const OLD_HQ: Vector2i = Vector2i(7, 7)
const FACTORY_TILE: Vector2i = Vector2i(10, 3)
const RADAR_TILE: Vector2i = Vector2i(4, 11)
const POWER_TILE: Vector2i = Vector2i(11, 7)
## Where the Spudder drives first, and the new Headquarters' origin (3 x 3) further east.
const DRIVE_TILE: Vector2i = Vector2i(16, 9)
const NEW_HQ: Vector2i = Vector2i(24, 8)
## The Turbine Hall (2 x 2) at the new Headquarters' south-east corner, on clear ground: 18 tiles
## past the first Headquarters' footprint, far beyond its build reach (`build_reach_tiles` 4).
const NEW_POWER: Vector2i = Vector2i(27, 10)
const CREDITS: int = 20000
## Upper bounds of the waits, in ticks: never reached in a passing run.
const BUILD_WAIT: int = 2000
const DRIVE_WAIT: int = 900
const DEPLOY_WAIT: int = 1200

var _world: World
var _loop: MatchLoop


func before_test() -> void:
	var scenario: ScenarioDef = (load(Rig.SKIRMISH_PATH) as ScenarioDef).duplicate()
	var spawns: Array[SpawnDef] = scenario.spawns.duplicate()
	for entry: Array in [
		["vehicle_factory", FACTORY_TILE], ["fossil_radar", RADAR_TILE], ["power_plant", POWER_TILE]
	]:
		var made: SpawnDef = SpawnDef.new()
		made.owner = PLAYER
		made.unit = load("res://data/units/%s.tres" % entry[0])
		made.count = 1
		made.origin_tile = entry[1]
		spawns.append(made)
	scenario.spawns = spawns
	_world = World.from_scenario(scenario, DetRandom.create(Rig.SEED, DetRandom.STREAM_SIM))
	_world.credits[PLAYER] = CREDITS
	_loop = MatchLoop.create(scenario, Rig.SKIRMISH_PATH, Rig.SEED, _world)


func after_test() -> void:
	_world = null
	_loop = null


func test_build_drive_deploy_and_place_a_turbine_hall_out_of_the_old_reach() -> void:
	for type: String in ["headquarters", "vehicle_factory", "fossil_radar", "power_plant"]:
		assert_int(_rows_of(type).size()).override_failure_message(type).is_equal(1)
	var power: int = _type("power_plant")
	# Out of the first Headquarters' reach the Turbine Hall is refused: no site, no price paid.
	assert_int(_reason(power, NEW_POWER)).is_equal(Placement.Reason.TOO_FAR)
	var credits: int = _world.credits[PLAYER]
	_step([_place(NEW_POWER, power)])
	_step([])
	assert_int(_rows_of("power_plant").size()).is_equal(1)
	assert_int(_world.credits[PLAYER]).is_equal(credits)
	# Build the Spudder.
	var queued_at: int = _world.tick
	_step([Command.queue(PLAYER, _type("fossil_hq_vehicle"))])
	(
		assert_bool(
			_wait(func() -> bool: return _rows_of("fossil_hq_vehicle").size() == 1, BUILD_WAIT)
		)
		. is_true()
	)
	assert_int(_world.credits[PLAYER]).is_less(credits)
	var built: int = _world.type_build_ticks[_type("fossil_hq_vehicle")]
	assert_int(_world.tick - queued_at).is_greater_equal(built)  # Built in its time, not handed.
	var vehicle_id: int = _world.unit_id[_rows_of("fossil_hq_vehicle")[0]]
	var ids: PackedInt32Array = PackedInt32Array([vehicle_id])
	var rolled_out: Vector2i = _pos(vehicle_id)
	# Drive it.
	_step([Command.move(PLAYER, ids, _centre(DRIVE_TILE).x, _centre(DRIVE_TILE).y)])
	assert_bool(_wait(func() -> bool: return _near(vehicle_id, DRIVE_TILE), DRIVE_WAIT)).is_true()
	assert_int(_pos(vehicle_id).x - rolled_out.x).is_greater(3 * World.MILLI_PER_TILE)
	var ordered_at: int = _world.tick
	# Deploy it on open ground far east.
	_step([Command.deploy(PLAYER, ids, _centre(NEW_HQ).x, _centre(NEW_HQ).y)])
	(
		assert_bool(_wait(func() -> bool: return _world.index_of(vehicle_id) < 0, DEPLOY_WAIT))
		. is_true()
	)
	var set_up: int = _world.type_deploy_ticks[_type("fossil_hq_vehicle")]
	assert_int(_world.tick - ordered_at).is_greater_equal(set_up)  # Drove there, then set up.
	var hqs: Array[int] = _rows_of("headquarters")
	assert_int(hqs.size()).is_equal(2)
	assert_bool(_hq_at(NEW_HQ)).override_failure_message("no HQ at %s" % NEW_HQ).is_true()
	assert_bool(_hq_at(OLD_HQ)).is_true()
	assert_int(_world.stat_lost_units[PLAYER]).is_equal(0)
	# Next to the new Headquarters the Turbine Hall starts now, and finishes.
	assert_int(_reason(power, NEW_POWER)).is_equal(Placement.Reason.OK)
	credits = _world.credits[PLAYER]
	_step([_place(NEW_POWER, power)])
	_step([])
	var halls: Array[int] = _rows_of("power_plant")
	assert_int(halls.size()).is_equal(2)
	assert_int(_world.credits[PLAYER]).is_less(credits)
	var hall_id: int = _world.unit_id[_newest(halls)]
	assert_bool(_origin_is(_world.index_of(hall_id), NEW_POWER)).is_true()
	(
		assert_bool(
			_wait(
				func() -> bool: return _world.build_left[_world.index_of(hall_id)] == 0, BUILD_WAIT
			)
		)
		. is_true()
	)
	assert_int(_world.match_end_tick).is_equal(0)  # The match goes on.


func _step(commands: Array[Command]) -> void:
	_loop.step(_world, commands)


## Steps with no command until `done` holds, at most `limit` ticks; true if it held.
func _wait(done: Callable, limit: int) -> bool:
	for _tick: int in limit:
		if done.call():
			return true
		_step([])
	return done.call()


## The sim's Reason for a building of `type` with its origin at `tile`.
func _reason(type: int, tile: Vector2i) -> int:
	return Placement.reason(PlacementInput.of_world(_world), PLAYER, type, tile.x, tile.y)


func _type(type_id: String) -> int:
	return _world.type_ids.find(StringName(type_id))


## Player 1's rows of `type_id`, ascending.
func _rows_of(type_id: String) -> Array[int]:
	var type: int = _type(type_id)
	var out: Array[int] = []
	for row: int in _world.unit_id.size():
		if _world.owner[row] == PLAYER and _world.type_index[row] == type and _world.hp[row] > 0:
			out.append(row)
	return out


func _newest(rows: Array[int]) -> int:
	var best: int = rows[0]
	for row: int in rows:
		if _world.unit_id[row] > _world.unit_id[best]:
			best = row
	return best


func _pos(id: int) -> Vector2i:
	var row: int = _world.index_of(id)
	return Vector2i(_world.pos_x[row], _world.pos_y[row])


func _centre(tile: Vector2i) -> Vector2i:
	return tile * World.MILLI_PER_TILE + Vector2i.ONE * World.TILE_CENTRE


func _place(tile: Vector2i, type: int) -> Command:
	return Command.place(PLAYER, _centre(tile).x, _centre(tile).y, type)


## Within two tiles of `tile`'s centre.
func _near(id: int, tile: Vector2i) -> bool:
	var row: int = _world.index_of(id)
	if row < 0:
		return false
	var dx: int = _world.pos_x[row] - _centre(tile).x
	var dy: int = _world.pos_y[row] - _centre(tile).y
	return dx * dx + dy * dy <= 4 * World.MILLI_PER_TILE * World.MILLI_PER_TILE


## Whether the footprint of `row` has its origin at `tile` (its centre is the footprint's centre).
func _origin_is(row: int, tile: Vector2i) -> bool:
	var type: int = _world.type_index[row]
	var w: int = _world.type_foot_w[type]
	var h: int = _world.type_foot_h[type]
	var x: int = tile.x * World.MILLI_PER_TILE + w * World.MILLI_PER_TILE / 2
	var y: int = tile.y * World.MILLI_PER_TILE + h * World.MILLI_PER_TILE / 2
	return _world.pos_x[row] == x and _world.pos_y[row] == y


func _hq_at(tile: Vector2i) -> bool:
	for row: int in _rows_of("headquarters"):
		if _origin_is(row, tile):
			return true
	return false
