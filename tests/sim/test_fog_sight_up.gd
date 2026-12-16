extends GdUnitTestSuite
## The edge sight of the highland landscape (row 241a, ADR 0055 section 4 amendment of 2026-12-16):
## a ground viewer on LOW ground also stamps the HIGH and CLIFF cells of its disc that lie within
## `sight_up_tiles` of it (dx^2 + dy^2 <= tiles^2), so standing at a plateau's edge clears the cliff
## band and the first plateau cells; farther up it sees nothing, as before. RAMP, HIGH, CLIFF and
## air viewers see everything of the disc as before. The number is RulesDef.sight_up_tiles, read
## through World -> FogGrid.configure, never a literal. Every case runs under both implementations
## (ADR 0013 section 3): FogGrid.stamp and the FOG kernel. The expected cells come from a brute
## force over World.height, never from FogGrid.
##
## The map is the 12 x 12 plateau of relief_maps.gd: rows 0 to 7 high (row 7 the cliff band, the
## ramp at columns 5 to 7 of rows 6 and 7), rows 8 to 11 low. Types: 0 rifle squad (sight 6000),
## 1 light tank, 2 drone (flies).

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const FOG: int = SimProbe.Phase.FOG
const COLS: int = 12
const RIFLE: int = 0
const DRONE: int = 2
const SIGHT: int = 6000
const ROSTER: Array[String] = [
	"res://data/units/rifle_squad.tres",
	"res://data/units/light_tank.tres",
	"res://data/units/renew_drone.tres"
]


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## A prepared World on the plateau whose rules carry `up` as `sight_up_tiles` (null rules for -1).
func _world(impl: int, up: int) -> World:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(), Maps.plateau())
	scenario.player_count = 2
	if up >= 0:
		scenario.rules = RulesDef.new()
		scenario.rules.sight_up_tiles = up
	for path: String in ROSTER:
		scenario.roster.append(load(path) as UnitDef)
	var world: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	world.fog_period_ticks = 1
	assert_array(SimImpls.attach(world, impl, FOG)).is_empty()
	return world


func _centre(tile: int) -> int:
	return tile * World.MILLI_PER_TILE + World.TILE_CENTRE


## The cells player 1 sees with one unit of `type` on tile (x, y), after the FOG phase.
func _seen_from(world: World, type: int, x: int, y: int) -> PackedInt32Array:
	world.add_unit(1, type, _centre(x), _centre(y))
	Sim.step(world, [])
	Sim.step(world, [])
	var out: PackedInt32Array = PackedInt32Array()
	for cell: int in world.fog.cells:
		if world.fog.is_visible(1, cell):
			out.append(cell)
	return out


## The disc of a viewer on tile (x, y) by the rule: HIGH and CLIFF cells only when `up_all`, or
## within `tiles` tiles (squared distance at most tiles^2). Ascending.
func _expect(levels: PackedByteArray, x: int, y: int, up_all: bool, tiles: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for ty: int in COLS:
		for tx: int in COLS:
			var dx: int = tx - x
			var dy: int = ty - y
			if (dx * dx + dy * dy) * 1000000 > SIGHT * SIGHT:
				continue
			if levels[ty * COLS + tx] >= MapRelief.HIGH and not up_all:
				if dx * dx + dy * dy > tiles * tiles:
					continue
			out.append(ty * COLS + tx)
	return out


func _cell(x: int, y: int) -> int:
	return y * COLS + x


func test_a_walker_at_the_edge_clears_the_cliff_band_and_the_first_plateau_cells(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world(impl, 3)
	assert_int(world.fog.sight_up_tiles).is_equal(3)
	var seen: PackedInt32Array = _seen_from(world, RIFLE, 2, 8)
	assert_array(seen).is_equal(_expect(world.height, 2, 8, false, 3))
	# The cliff band (row 7) and the plateau cells 2 and 3 tiles away are in sight, 4 away is not.
	assert_bool(world.fog.is_visible(1, _cell(2, 7))).is_true()
	assert_bool(world.fog.is_visible(1, _cell(2, 6))).is_true()
	assert_bool(world.fog.is_visible(1, _cell(2, 5))).is_true()
	assert_bool(world.fog.is_visible(1, _cell(2, 4))).is_false()
	# The metric is the disc's own: (1, 5) is at 1 + 9 = 10 > 9, (1, 6) at 1 + 4 = 5.
	assert_bool(world.fog.is_visible(1, _cell(1, 5))).is_false()
	assert_bool(world.fog.is_visible(1, _cell(1, 6))).is_true()
	assert_bool(world.fog.is_explored(1, _cell(2, 5))).is_true()
	assert_bool(world.fog.is_explored(1, _cell(2, 4))).is_false()


func test_a_walker_farther_from_the_edge_than_the_number_sees_nothing_up(
	impl: int, _test_parameters := _both()
) -> void:
	# Tile (2, 11) is 4 tiles from the cliff band at (2, 7): K + 1.
	var world: World = _world(impl, 3)
	var seen: PackedInt32Array = _seen_from(world, RIFLE, 2, 11)
	assert_array(seen).is_equal(_expect(world.height, 2, 11, false, 3))
	for cell: int in seen:
		assert_int(world.height[cell]).is_less(MapRelief.HIGH)
	# One tile nearer, 3 tiles from the band, the band itself is in sight.
	var near: World = _world(impl, 3)
	_seen_from(near, RIFLE, 2, 10)
	assert_bool(near.fog.is_visible(1, _cell(2, 7))).is_true()
	assert_bool(near.fog.is_visible(1, _cell(2, 6))).is_false()


func test_the_number_comes_from_the_rules_and_changes_the_result(
	impl: int, _test_parameters := _both()
) -> void:
	var sizes: Array[int] = []
	for tiles: int in [0, 1, 2, 3, 5, 20]:
		var world: World = _world(impl, tiles)
		var seen: PackedInt32Array = _seen_from(world, RIFLE, 2, 8)
		assert_array(seen).override_failure_message("sight_up_tiles %d" % tiles).is_equal(
			_expect(world.height, 2, 8, false, tiles)
		)
		sizes.append(seen.size())
	# 0 is the original rule; each larger number up to the sight radius shows more.
	assert_bool(sizes[0] < sizes[1] and sizes[1] < sizes[2] and sizes[2] < sizes[3]).is_true()
	assert_bool(sizes[3] < sizes[4]).is_true()
	# Past the sight radius (6 tiles) the disc caps it: 20 shows what a flier would see.
	var full: World = _world(impl, 20)
	_seen_from(full, RIFLE, 2, 8)
	assert_array(_seen_from(_world(impl, 20), DRONE, 2, 8)).is_equal(
		_expect(full.height, 2, 8, true, 0)
	)
	# No rules (a hand-built World) and a negative number keep the original rule.
	var none: World = _world(impl, -1)
	assert_array(_seen_from(none, RIFLE, 2, 8)).is_equal(_expect(none.height, 2, 8, false, 0))


func test_ramp_high_cliff_and_air_viewers_are_unchanged_by_the_number(
	impl: int, _test_parameters := _both()
) -> void:
	# [type, x, y]: on a ramp cell, on the plateau, on a cliff cell, a drone over low ground.
	var cases: Array[Array] = [[RIFLE, 6, 6], [RIFLE, 3, 3], [RIFLE, 0, 7], [DRONE, 3, 10]]
	for tiles: int in [0, 3]:
		for entry: Array in cases:
			var world: World = _world(impl, tiles)
			var seen: PackedInt32Array = _seen_from(world, entry[0], entry[1], entry[2])
			(
				assert_array(seen)
				. override_failure_message("viewer %s, number %d" % [entry, tiles])
				. is_equal(_expect(world.height, entry[1], entry[2], true, 0))
			)


func test_stamp_and_unstamp_stay_symmetric_with_the_number(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world(impl, 3)
	var id: int = world.add_unit(1, RIFLE, _centre(2), _centre(11))
	Sim.step(world, [])
	for y: int in [10, 9, 8, 7, 8, 9, 11]:
		var row: int = world.index_of(id)
		world.pos_y[row] = _centre(y)
		Sim.step(world, [])
		var want: PackedInt32Array = _expect(
			world.height, 2, y, world.height[_cell(2, y)] != MapRelief.LOW, 3
		)
		var seen: PackedInt32Array = PackedInt32Array()
		for cell: int in world.fog.cells:
			if world.fog.is_visible(1, cell):
				seen.append(cell)
		assert_array(seen).override_failure_message("row %d" % y).is_equal(want)
	world.hp[world.index_of(id)] = 0
	Sim.step(world, [])
	assert_int(world.fog.visible.count(-1)).is_equal(0)
	var left: int = 0
	for count: int in world.fog.visible:
		left += absi(count)
	assert_int(left).is_equal(0)


## Out of `configure`'s contract the stamp still holds the reach in [0, UP_TILES_MAX] (no overflow
## of its square, the same answer on both paths): any reach past the sight sees the whole disc up
## there, and a negative one sees nothing up there, as 0 does.
func test_a_reach_out_of_range_is_held_in_bounds(impl: int, _test_parameters := _both()) -> void:
	for up: int in [FogGrid.UP_TILES_MAX, FogGrid.UP_TILES_MAX + 1, 9223372036854775807]:
		var far: World = _world(impl, 0)
		far.fog.sight_up_tiles = up
		var seen: PackedInt32Array = _seen_from(far, RIFLE, 2, 8)
		assert_array(seen).override_failure_message("up %d" % up).is_equal(
			_expect(far.height, 2, 8, true, 0)
		)
	for up: int in [-1, -9223372036854775807 - 1]:
		var none: World = _world(impl, 0)
		none.fog.sight_up_tiles = up
		assert_array(_seen_from(none, RIFLE, 2, 8)).is_equal(_expect(none.height, 2, 8, false, 0))
