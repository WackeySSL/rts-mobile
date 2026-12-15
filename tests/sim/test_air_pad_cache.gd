extends GdUnitTestSuite
## The airfield list and the cached pad points of `Buildings.rebuild_lists` (P893f): `field_rows`
## is the ascending building rows with pads, and `pad_xy` holds, for each, exactly the points
## `Air.pad_point` computes, on every scenario's airfields, at all four facings and on a transpose
## map, where the tie on the anti-diagonal turns another way.

const Worlds: GDScript = preload("res://tests/sim/support/air_worlds.gd")
const Carry: GDScript = preload("res://tests/sim/support/carry_rig.gd")
const SCENARIOS: String = "res://data/scenarios/"
## Origins of 3x3 airfields on the 24 x 16 rig: south, north and west of the centre (the rig's own
## airfield at (2, 2) faces east), and (14, 3), whose centre has |dx| == |dy| with dx < 0 < dy:
## WEST on a half turn map, SOUTH on a transpose map.
const ORIGINS: Array[Vector2i] = [Vector2i(10, 0), Vector2i(10, 12), Vector2i(19, 6)]
const TIE: Vector2i = Vector2i(14, 3)


func test_every_scenario_airfield_caches_the_points_of_pad_point() -> void:
	var checked: int = 0
	var names: PackedStringArray = DirAccess.get_files_at(SCENARIOS)
	for file: String in names:
		if not file.ends_with(".tres"):
			continue
		var scenario: ScenarioDef = load(SCENARIOS + file) as ScenarioDef
		var world: World = WorldLoad.from_scenario(scenario)
		Buildings.rebuild_lists(world)
		checked += _assert_cache(world, file)
	assert_int(checked).is_greater(0)  # perf_air, perf_ai_4b and tutorial_air start with airfields.


func test_the_cache_holds_all_four_facings_and_the_transpose_tie() -> void:
	for symmetry: int in [MapRelief.SYM_HALF_TURN, MapRelief.SYM_TRANSPOSE]:
		var world: World = _rig(symmetry)
		var sides: Dictionary = {}
		for row: int in world.field_rows:
			sides[Buildings.facing_of(world, row)] = true
		assert_array(sides.keys()).contains_exactly_in_any_order(
			[
				Buildings.Facing.SOUTH,
				Buildings.Facing.EAST,
				Buildings.Facing.NORTH,
				Buildings.Facing.WEST
			]
		)
		assert_int(_assert_cache(world, "rig %d" % symmetry)).is_equal(5)
	var tie_half: World = _rig(MapRelief.SYM_HALF_TURN)
	var tie_flip: World = _rig(MapRelief.SYM_TRANSPOSE)
	var row: int = tie_half.field_rows[tie_half.field_rows.size() - 1]
	assert_int(Buildings.facing_of(tie_half, row)).is_equal(Buildings.Facing.WEST)
	assert_int(Buildings.facing_of(tie_flip, row)).is_equal(Buildings.Facing.SOUTH)
	assert_array(_cached(tie_half, row)).is_not_equal(_cached(tie_flip, row))


func test_the_field_list_is_the_building_rows_with_pads_and_follows_the_rows() -> void:
	var world: World = _rig(MapRelief.SYM_HALF_TURN)
	var hq: int = world.index_of(Worlds.HQ_2)
	assert_bool(world.field_rows.has(hq)).is_false()
	assert_int(world.pad_at[hq]).is_equal(-1)
	assert_int(world.field_rows.size()).is_equal(5)
	world.hp[world.field_rows[0]] = 0
	world.remove_dead()
	Buildings.rebuild_lists(world)
	assert_int(world.field_rows.size()).is_equal(4)
	assert_int(world.pad_at.size()).is_equal(world.unit_id.size())
	assert_int(_assert_cache(world, "after a removal")).is_equal(4)


## `Air.run` clears the count of each airfield in `field_rows` before it counts: a stale count in
## the scratch column (here 99) must not keep a homeless aircraft from its free pad.
func test_air_run_clears_the_airfield_counts_before_a_re_home() -> void:
	var world: World = Worlds.world()
	var jet: int = Worlds.add(world, 1, "jet", 9000, 9000)
	Worlds.step(world)  # Prepares the scratch columns and the lists.
	var field: int = world.index_of(Worlds.FIELD)
	world.home[jet] = 0
	world.push_x[field] = 99
	world.push_y[field] = 99
	Air.run(world)
	assert_int(world.home[jet]).is_equal(Worlds.FIELD)


## A full aircraft on its pad is not repaired: no REPAIRED record, not even one of 0 hit points,
## over two repair periods.
func test_a_full_aircraft_on_its_pad_writes_no_repair() -> void:
	var world: World = Worlds.world()
	var jet: int = Worlds.add_homed(world, "jet", Worlds.FIELD, 0)
	var id: int = world.unit_id[jet]
	for _tick: int in 31:
		Worlds.step(world)
		for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
			assert_int(world.events[at]).is_not_equal(World.Event.REPAIRED)
	var row: int = world.index_of(id)
	assert_int(world.hp[row]).is_equal(world.type_max_hp[world.type_index[row]])


## `Air.run` brings the lists up to date itself (as `cap_room` and `free_pad` do): an aircraft and
## an airfield added since the last rebuild are seen by a direct call, with no Power.run before it.
func test_air_run_rebuilds_stale_lists_before_it_reads_them() -> void:
	var world: World = Worlds.world()
	Worlds.step(world)  # Prepared, lists current, no aircraft yet.
	var jet: int = Worlds.add(world, 1, "jet", 9000, 9000)
	var id: int = world.unit_id[jet]
	assert_int(world._lists_version).is_not_equal(world.rows_version)
	Air.run(world)
	assert_int(world._lists_version).is_equal(world.rows_version)
	assert_int(world.home[world.index_of(id)]).is_equal(Worlds.FIELD)


## A hand-built World that rebuilt its lists before it had a grid gets them rebuilt once
## `prepare` derives the grass: the pad points cached on a 0 x 0 map took another facing.
func test_prepare_drops_lists_cached_before_the_grid() -> void:
	var world: World = Worlds.world()
	var field: int = world.index_of(Worlds.FIELD)
	var right: Vector2i = Air.pad_point(world, field, 0)
	world.map_cols = 0
	world.map_rows = 0
	world.prepared = false
	world._lists_version = -1
	Buildings.rebuild_lists(world)
	assert_bool(_cached(world, field)[0] == right).is_false()  # Cached for the 0 x 0 map.
	world.prepare()
	Buildings.rebuild_lists(world)
	assert_int(world.map_cols).is_equal(Worlds.COLS)
	assert_array(_cached(world, field)).is_equal([right, Air.pad_point(world, field, 1)])


## The phase order (P893f): a squad ejected from a dying carrier in REMOVE is inserted below the
## airfields (its old id is lower), so their rows shift by one in the same tick; Power.run rebuilds
## the lists before Air.run reads them, so the aircraft on airfield X is served on X's pad, not on
## the pad of Y, whose row X now holds.
func test_a_row_inserted_below_the_airfields_in_remove_moves_their_pads_the_same_tick() -> void:
	var world: World = Worlds.world()
	var dummy: int = Worlds.type_of(world, "dummy")
	world.type_carry_slots[dummy] = 2
	world.type_carry_classes[dummy] = 1 << world.type_move_class[dummy]
	world.type_carry_eject_percent[dummy] = 50
	world.passenger_cap = 8
	world.unload_reach_tiles = 2
	WorldLoad.size_match_state(world)
	world.had_producer[1] = 1
	var squad: int = world.unit_id[Worlds.add(world, 1, "dummy", 9500, 12500)]
	var kind: int = Worlds.type_of(world, "field")
	var x_id: int = world.unit_id[world.unit_id.size() - 1] + 1
	world.add_building(1, kind, 8, 2)
	world.add_building(1, kind, 14, 2)
	var y_id: int = x_id + 1
	var carrier: int = world.unit_id[Worlds.add(world, 1, "dummy", 12500, 12500)]
	var jet: int = world.unit_id[Worlds.add_homed(world, "jet", x_id, 0)]
	world.ammo[world.index_of(jet)] = 0
	Carry.aboard(world, squad, carrier)
	Worlds.step(world)
	var before_y: int = world.index_of(y_id)
	world.ammo[world.index_of(jet)] = 0
	world.ready_tick[world.index_of(jet)] = 0
	world.hp[world.index_of(carrier)] = 0
	Worlds.step(world)
	assert_int(world.index_of(squad)).is_less(world.index_of(x_id))  # Ejected below X.
	assert_int(world.index_of(x_id)).is_equal(before_y)  # X holds Y's old row.
	var row: int = world.index_of(jet)
	assert_int(world.ammo[row]).is_equal(1)  # Served on X's pad this very tick.
	assert_int(world.order[row]).is_not_equal(World.Order.MOVE)


## The 24 x 16 air rig with airfields at every facing, on a map of `symmetry`, lists rebuilt.
func _rig(symmetry: int) -> World:
	var world: World = Worlds.world()
	world.map_symmetry = symmetry
	var kind: int = Worlds.type_of(world, "field")
	for origin: Vector2i in ORIGINS + [TIE]:
		world.add_building(1, kind, origin.x, origin.y)
	world._lists_version = -1
	Buildings.rebuild_lists(world)
	return world


## Asserts that `field_rows` is the ascending building rows with pads and that each one's cached
## points equal `Air.pad_point`; returns how many airfields it checked.
func _assert_cache(world: World, label: String) -> int:
	var expected: PackedInt32Array = PackedInt32Array()
	for row: int in world.building_rows:
		if world.type_pads[world.type_index[row]] > 0:
			expected.append(row)
	assert_array(world.field_rows).override_failure_message(label).is_equal(expected)
	var held: int = 0
	for row: int in world.field_rows:
		var points: Array[Vector2i] = []
		for pad: int in world.type_pads[world.type_index[row]]:
			points.append(Air.pad_point(world, row, pad))
		assert_array(_cached(world, row)).override_failure_message(label).is_equal(points)
		held += 2 * points.size()
	assert_int(world.pad_xy.size()).override_failure_message(label).is_equal(held)
	return world.field_rows.size()


func _cached(world: World, row: int) -> Array[Vector2i]:
	var points: Array[Vector2i] = []
	var at: int = world.pad_at[row]
	if at < 0:
		return points
	for pad: int in world.type_pads[world.type_index[row]]:
		points.append(Vector2i(world.pad_xy[at + 2 * pad], world.pad_xy[at + 2 * pad + 1]))
	return points
