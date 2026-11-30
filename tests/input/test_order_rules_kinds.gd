extends GdUnitTestSuite
## P813 (ADR 0061 section 5): the input asks by the selected tankers' harvest kinds. In a mixed
## match (`ore_mixed` 1) `OrderRules.near_field` and `ore_within` count only ore cells of those
## kinds, which is the sim's own pick (`Harvest._scan` with each tanker taking its kind, ADR 0061
## section 4); in a match of one kind, and on a snapshot built by hand without `ore_kind`, every
## cell counts as before. The hand-built cases use a 2 x 2 chequer at tiles (2, 1) to (3, 2) of a
## map 8 wide: cells 10 and 19 LITHIUM, 11 and 18 FOSSIL. The cross-match cases ask the sim.

const RULES_PATH: String = "res://data/rules.tres"
const MAP_PATH: String = "res://data/maps/kestrel_flats.tres"
const FOSSIL_PATH: String = "res://data/factions/fossil.tres"
const RENEW_PATH: String = "res://data/factions/renew.tres"
const FOSSIL: int = 1 << World.HarvestKind.FOSSIL
const LITHIUM: int = 1 << World.HarvestKind.LITHIUM
## Types 0 tank, 1 a FOSSIL tanker, 2 a LITHIUM tanker; ids 1 tank, 2 and 3 FOSSIL tankers, 4 a
## LITHIUM tanker.
const TANK: int = 1
const OIL_TANKER: int = 2
const OIL_TANKER_2: int = 3
const BRINE_TANKER: int = 4
## Points the sim is asked at round each ore cell's centre, in milli-tiles.
const OFFSETS: Array[int] = [-1600, -1000, -400, 0, 400, 1000, 1600]

var _snap: MatchSnapshot


func before_test() -> void:
	_snap = MatchSnapshot.new()
	_snap.type_harvest = PackedInt32Array([0, 500, 500])
	_snap.type_harvest_kind = PackedInt32Array(
		[0, World.HarvestKind.FOSSIL, World.HarvestKind.LITHIUM]
	)
	_snap.unit_id = PackedInt32Array([TANK, OIL_TANKER, OIL_TANKER_2, BRINE_TANKER])
	_snap.owner = PackedInt32Array([1, 1, 1, 1])
	_snap.type_index = PackedInt32Array([0, 1, 1, 2])
	_snap.map_cols = 8
	_snap.ore_cell = PackedInt32Array([10, 11, 18, 19])
	_snap.ore_amount = PackedInt32Array([5, 5, 5, 5])
	_snap.ore_kind = PackedByteArray([1, 0, 0, 1])  # Set by hand: kinds side by side.
	_snap.ore_mixed = 1


func test_the_kinds_of_a_selection_are_its_tankers_kinds_as_bits() -> void:
	assert_int(OrderRules.tanker_kinds(_snap, _ids([OIL_TANKER, OIL_TANKER_2]))).is_equal(FOSSIL)
	assert_int(OrderRules.tanker_kinds(_snap, _ids([BRINE_TANKER]))).is_equal(LITHIUM)
	assert_int(OrderRules.tanker_kinds(_snap, _ids([OIL_TANKER, BRINE_TANKER]))).is_equal(
		FOSSIL | LITHIUM
	)
	assert_int(OrderRules.tanker_kinds(_snap, _ids([TANK, 99]))).is_equal(0)  # No tanker.
	_snap.type_harvest_kind = PackedInt32Array()  # Built by hand without kinds: FOSSIL.
	assert_int(OrderRules.tanker_kinds(_snap, _ids([BRINE_TANKER]))).is_equal(FOSSIL)


func test_ore_within_counts_only_cells_of_the_tankers_kinds_in_a_mixed_match() -> void:
	var on_10: Vector2i = Vector2i(2500, 1500)  # The centre of cell 10, LITHIUM.
	assert_bool(OrderRules.ore_within(_snap, on_10, 0, LITHIUM)).is_true()
	assert_bool(OrderRules.ore_within(_snap, on_10, 0, FOSSIL)).is_false()
	assert_bool(OrderRules.ore_within(_snap, on_10, 999, FOSSIL)).is_false()
	assert_bool(OrderRules.ore_within(_snap, on_10, 1000, FOSSIL)).is_true()  # Cell 11 or 18.
	assert_bool(OrderRules.ore_within(_snap, on_10, 0, FOSSIL | LITHIUM)).is_true()
	assert_bool(OrderRules.ore_within(_snap, on_10, 0)).is_true()  # ANY_KIND, the default.
	assert_bool(OrderRules.ore_within(_snap, on_10, 5000, 0)).is_false()  # No kind: no cell.
	_snap.ore_amount = PackedInt32Array([5, 0, 0, 5])  # The FOSSIL cells are dry.
	assert_bool(OrderRules.ore_within(_snap, on_10, 5000, FOSSIL)).is_false()
	assert_bool(OrderRules.ore_within(_snap, on_10, 0, LITHIUM)).is_true()


func test_near_field_counts_only_the_diamonds_of_the_tankers_kinds_in_a_mixed_match() -> void:
	var on_10: Vector2 = IsoProjection.cell_centre_px(2, 1)
	var on_11: Vector2 = IsoProjection.cell_centre_px(3, 1)
	assert_bool(OrderRules.near_field(_snap, on_10, 0.0, LITHIUM)).is_true()
	assert_bool(OrderRules.near_field(_snap, on_10, 0.0, FOSSIL)).is_false()
	assert_bool(OrderRules.near_field(_snap, on_11, 0.0, FOSSIL)).is_true()
	assert_bool(OrderRules.near_field(_snap, on_10, 0.0)).is_true()
	# Grown by a fingertip, a FOSSIL diamond reaches the middle of cell 10.
	assert_bool(OrderRules.near_field(_snap, on_10, IsoProjection.HALF_W, FOSSIL)).is_true()


func test_a_match_of_one_kind_or_a_snapshot_without_kinds_counts_every_cell() -> void:
	var on_10: Vector2i = Vector2i(2500, 1500)
	var px_10: Vector2 = IsoProjection.cell_centre_px(2, 1)
	_snap.ore_mixed = 0  # A mirror match: the sim ignores `ore_kind`, and so does the input.
	assert_bool(OrderRules.ore_within(_snap, on_10, 0, FOSSIL)).is_true()
	assert_bool(OrderRules.near_field(_snap, px_10, 0.0, FOSSIL)).is_true()
	_snap.ore_mixed = 1
	_snap.ore_kind = PackedByteArray()  # Mixed but built by hand without kinds: not indexed.
	assert_bool(OrderRules.ore_within(_snap, on_10, 0, FOSSIL)).is_true()
	assert_bool(OrderRules.near_field(_snap, px_10, 0.0, FOSSIL)).is_true()
	_snap.ore_kind = PackedByteArray([1, 0])  # Shorter than the cells: the rest are not indexed.
	# Cell 19 is LITHIUM in the chequer, but unindexed it is of every kind, so FOSSIL finds it.
	assert_bool(OrderRules.ore_within(_snap, Vector2i(3500, 2500), 0, FOSSIL)).is_true()


## In a cross match on Kestrel Flats the input says HARVEST at exactly the points where the sim
## finds a cell of the kind within `harvest_pick_milli`: `Harvest._scan` on a World in which the
## other kind's cells are dry, which is the cell a tanker of that kind takes (ADR 0061 section 4).
@warning_ignore("integer_division")
func test_in_a_cross_match_ore_within_agrees_with_the_sims_scan_for_each_kind() -> void:
	var world: World = _cross()
	assert_int(world.ore_mixed).is_equal(1)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	var pick: int = (load(RULES_PATH) as RulesDef).harvest_pick_milli
	var cols: int = world.map_cols
	var checked: int = 0
	var refused: int = 0
	for kind: int in [World.HarvestKind.FOSSIL, World.HarvestKind.LITHIUM]:
		var only: World = _cross()
		for index: int in only.ore_cell.size():
			if only.ore_kind[index] != kind:
				only.ore_amount[index] = 0
		only.ore_amount[_first_of(only, kind)] = 0  # One dry cell of the kind too.
		snap.ore_amount = only.ore_amount.duplicate()
		for index: int in world.ore_cell.size():
			var cell: int = world.ore_cell[index]
			var centre: Vector2i = Vector2i(
				cell % cols * World.MILLI_PER_TILE + World.TILE_CENTRE,
				cell / cols * World.MILLI_PER_TILE + World.TILE_CENTRE
			)
			for dx: int in OFFSETS:
				for dy: int in OFFSETS:
					var at: Vector2i = centre + Vector2i(dx, dy)
					var sim: bool = Harvest._scan(only, at.x, at.y, -1, pick) >= 0
					var input: bool = OrderRules.ore_within(snap, at, pick, 1 << kind)
					assert_bool(input).override_failure_message(str(kind, " ", at)).is_equal(sim)
					checked += 1
					refused += int(not sim)
	assert_int(checked).is_greater(1000)
	assert_int(refused).is_greater(0)  # The dry cells and the far corners: both answers occur.


func _ids(ids: Array[int]) -> PackedInt32Array:
	return PackedInt32Array(ids)


func _cross() -> World:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = load(MAP_PATH) as MapDef
	scenario.rules = load(RULES_PATH) as RulesDef
	scenario.player_count = 2
	var factions: Array[FactionDef] = [null, load(FOSSIL_PATH), load(RENEW_PATH)]
	scenario.factions = factions
	return World.from_scenario(scenario)


func _first_of(world: World, kind: int) -> int:
	for index: int in world.ore_kind.size():
		if world.ore_kind[index] == kind:
			return index
	return -1
