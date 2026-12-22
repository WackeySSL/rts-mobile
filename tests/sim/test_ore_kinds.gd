# gdlint: ignore=max-public-methods
extends GdUnitTestSuite
## P811 and P825 (ADR 0061 sections 1, 2 and 10, as amended 2026-12-01): the harvest kind of a unit
## type and of every ore cell, derived at load with no behaviour. A cross match (two kinds among the
## listed factions' harvesters) gives each field (8-connected ore cells) the kind of the anchored
## player nearest it: the least sum of Manhattan distances from the field's cell centres to the
## player's anchor (its first spawned building, else its first spawned row), the lower player on a
## tie. A mirror match gives every cell the shared kind, and a scenario that lists no faction, or
## whose players of a kind have no row, gives every cell FOSSIL, both with `ore_mixed` 0. The kinds
## are in no hash.

const RULES_PATH: String = "res://data/rules.tres"
const FOSSIL_PATH: String = "res://data/factions/fossil.tres"
const RENEW_PATH: String = "res://data/factions/renew.tres"
const MAP_DIR: String = "res://data/maps/"
const SCENARIO_DIR: String = "res://data/scenarios/"
## The two-seat cross scenarios of the maps a player sees, and the symmetry that maps one seat onto
## the other ("half_turn", "transpose", "left_right"; "" for a tutorial, which is not symmetric).
const CROSS: Dictionary[String, String] = {
	"skirmish_kestrel_flats": "half_turn",
	"skirmish_kestrel_flats_mirrored": "half_turn",
	"skirmish_curlew_crags": "half_turn",
	"skirmish_curlew_crags_mirrored": "half_turn",
	"skirmish_heron_fords": "half_turn",
	"skirmish_heron_fords_mirrored": "half_turn",
	"skirmish_highland_showcase": "transpose",
	"skirmish_highland_showcase_mirrored": "transpose",
	"perf_bases": "left_right",
	"perf_ai": "left_right",
	"perf_ai_4b": "left_right",
	"perf_support": "left_right",
	"tutorial_basics": "",
	"tutorial_strikes": "",
	"tutorial_support": "",
	"tutorial_air": "",
	"mission_c1m6": "",  ## The Treadline: Facet's full base harvests salt (P716).
	"mission_c2m6": "",  ## Still Air: Ironward's full base harvests oil (P732).
}
## Own ore cells per seat on each symmetric map (ADR 0061 section 2's table).
const OWN_CELLS: Dictionary[String, int] = {
	"skirmish_kestrel_flats": 40,
	"skirmish_curlew_crags": 44,
	"skirmish_heron_fords": 40,
	"skirmish_highland_showcase": 36,
	"perf_bases": 24,
}
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(-1, -1),
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
	Vector2i(1, 1),
]


func _faction(path: String) -> FactionDef:
	return load(path) as FactionDef


func _load(name: String) -> World:
	return World.from_scenario(load("%s%s.tres" % [SCENARIO_DIR, name]) as ScenarioDef)


## A scenario on `map_name` with `factions` listed by player (entry 0 unused) and no spawns.
func _scenario(map_name: String, factions: Array[FactionDef]) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = load("%s%s.tres" % [MAP_DIR, map_name]) as MapDef
	scenario.rules = load(RULES_PATH) as RulesDef
	scenario.player_count = 2
	scenario.factions = factions
	return scenario


## One row of the unit `unit_id` for `owner` at `tile` in `scenario` (a building is an anchor).
func _anchor(scenario: ScenarioDef, owner: int, unit_id: String, tile: Vector2i) -> void:
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = owner
	spawn.unit = load("res://data/units/%s.tres" % unit_id) as UnitDef
	spawn.count = 1
	spawn.origin_tile = tile
	scenario.spawns.append(spawn)


## A cross match on `map_name` with no spawns: no anchor.
func _cross(map_name: String) -> World:
	var factions: Array[FactionDef] = [null, _faction(FOSSIL_PATH), _faction(RENEW_PATH)]
	return World.from_scenario(_scenario(map_name, factions))


func _stock(world: World) -> Dictionary[int, int]:
	var kinds: Dictionary[int, int] = {}
	for kind: int in world.ore_kind:
		kinds[kind] = kinds.get(kind, 0) + 1
	return kinds


## The fields of a World as lists of `ore_cell` indexes: 8-connected components of the ore cells
## (an independent count, not `WorldLoad.ore_fields`).
func _fields(world: World) -> Array[PackedInt32Array]:
	var index_of: Dictionary[int, int] = {}
	for index: int in world.ore_cell.size():
		index_of[world.ore_cell[index]] = index
	var seen: Dictionary[int, bool] = {}
	var fields: Array[PackedInt32Array] = []
	for first: int in world.ore_cell.size():
		if seen.has(first):
			continue
		var field: PackedInt32Array = PackedInt32Array()
		var open: Array[int] = [first]
		seen[first] = true
		while not open.is_empty():
			var index: int = open.pop_back()
			field.append(index)
			var cell: int = world.ore_cell[index]
			var col: int = cell % world.map_cols
			var row: int = cell / world.map_cols
			for step: Vector2i in NEIGHBOURS:
				var x: int = col + step.x
				var y: int = row + step.y
				if x < 0 or y < 0 or x >= world.map_cols or y >= world.map_rows:
					continue
				var next: int = y * world.map_cols + x
				if index_of.has(next) and not seen.has(index_of[next]):
					seen[index_of[next]] = true
					open.append(index_of[next])
		field.sort()
		fields.append(field)
	return fields


## The first spawned building row of `owner` (its footprint centre), in milli-tiles.
func _first_building(world: World, owner: int) -> Vector2i:
	for row: int in world.unit_id.size():
		if world.owner[row] == owner and world.type_foot_w[world.type_index[row]] > 0:
			return Vector2i(world.pos_x[row], world.pos_y[row])
	return Vector2i(-1, -1)


## The sum of the Manhattan distances (milli) from the cell centres of `field` to `at`.
func _sum(world: World, field: PackedInt32Array, at: Vector2i) -> int:
	var sum: int = 0
	for index: int in field:
		var cell: int = world.ore_cell[index]
		var x: int = cell % world.map_cols * 1000 + 500
		var y: int = cell / world.map_cols * 1000 + 500
		sum += absi(x - at.x) + absi(y - at.y)
	return sum


## The partner of cell `cell` under `symmetry`.
func _partner(world: World, cell: int, symmetry: String) -> int:
	var col: int = cell % world.map_cols
	var row: int = cell / world.map_cols
	match symmetry:
		"transpose":
			return col * world.map_cols + row
		"left_right":
			return row * world.map_cols + world.map_cols - 1 - col
	return (world.map_rows - 1 - row) * world.map_cols + world.map_cols - 1 - col


## The partner of the milli-tile point `at` under `symmetry`.
func _partner_point(world: World, at: Vector2i, symmetry: String) -> Vector2i:
	var w: int = world.map_cols * 1000
	var h: int = world.map_rows * 1000
	match symmetry:
		"transpose":
			return Vector2i(at.y, at.x)
		"left_right":
			return Vector2i(w - at.x, at.y)
	return Vector2i(w - at.x, h - at.y)


# --- Data ----------------------------------------------------------------------------------------


func test_only_facets_tanker_takes_lithium_and_every_kind_is_in_range() -> void:
	var lithium: Array[String] = []
	var dir: DirAccess = DirAccess.open("res://data/units")
	for file: String in dir.get_files():
		if file.ends_with(".tres"):
			var unit: UnitDef = load("res://data/units/%s" % file) as UnitDef
			assert_int(unit.harvest_kind).override_failure_message(file).is_between(0, 1)
			if unit.harvest_kind == World.HarvestKind.LITHIUM:
				lithium.append(String(unit.type_id))
	assert_array(lithium).is_equal(["renew_tanker"])
	assert_int((load("res://data/units/harvester.tres") as UnitDef).harvest_kind).is_equal(0)
	for path: String in ["harvester", "renew_tanker"]:
		var arena: UnitDef = load("res://data/dev/arena/units/%s.tres" % path) as UnitDef
		var shipped: UnitDef = load("res://data/units/%s.tres" % path) as UnitDef
		assert_int(arena.harvest_kind).override_failure_message(path).is_equal(shipped.harvest_kind)


func test_type_harvest_kind_follows_the_unit_data_and_pads_to_zero() -> void:
	var world: World = _cross("kestrel_flats")
	assert_int(world.type_harvest_kind.size()).is_equal(world.type_ids.size())
	for type: int in world.type_ids.size():
		var expected: int = 1 if world.type_ids[type] == &"renew_tanker" else 0
		(
			assert_int(world.type_harvest_kind[type])
			. override_failure_message(String(world.type_ids[type]))
			. is_equal(expected)
		)
	var plain: World = World.new()
	plain.type_ids.append(&"lone")
	plain.prepare()
	assert_array(plain.type_harvest_kind).is_equal([0])


# --- Whole fields --------------------------------------------------------------------------------


func test_every_field_of_every_cross_scenario_is_one_kind_and_the_nearer_seats() -> void:
	for name: String in CROSS:
		var world: World = _load(name)
		assert_int(world.ore_mixed).override_failure_message(name).is_equal(1)
		var kind_1: int = world.type_harvest_kind[world.type_ids.find(&"harvester")]
		var kind_2: int = world.type_harvest_kind[world.type_ids.find(&"renew_tanker")]
		var factions: Array[FactionDef] = (
			(load("%s%s.tres" % [SCENARIO_DIR, name]) as ScenarioDef).factions
		)
		if factions[1].id == &"renew":
			var swap: int = kind_1
			kind_1 = kind_2
			kind_2 = swap
		var one: Vector2i = _first_building(world, 1)
		var two: Vector2i = _first_building(world, 2)
		for field: PackedInt32Array in _fields(world):
			var sum_1: int = _sum(world, field, one)
			var sum_2: int = _sum(world, field, two)
			assert_int(sum_1).override_failure_message(name + ": a tie").is_not_equal(sum_2)
			var expected: int = kind_1 if sum_1 < sum_2 else kind_2
			for index: int in field:
				assert_int(world.ore_kind[index]).override_failure_message(name).is_equal(expected)


## Literal pins, read off the real map data (ADR 0061 section 2's table): on Kestrel Flats with
## Ironward at seat 1, the three fields of the top-left half are oil and the three of the
## bottom-right half salt; the seat swap turns every one.
func test_the_literal_kinds_of_kestrel_flats_and_its_seat_swap() -> void:
	var cells: Array[int] = [
		4 * 64 + 16, 16 * 64 + 4, 40 * 64 + 18, 20 * 64 + 42, 44 * 64 + 57, 57 * 64 + 44
	]
	var straight: Array[int] = [0, 0, 0, 1, 1, 1]
	for pair: Array in [
		["skirmish_kestrel_flats", straight], ["skirmish_kestrel_flats_mirrored", null]
	]:
		var world: World = _load(pair[0])
		for at: int in cells.size():
			var index: int = world.ore_cell.bsearch(cells[at])
			assert_int(world.ore_cell[index]).is_equal(cells[at])
			var want: int = straight[at] if pair[1] != null else 1 - straight[at]
			assert_int(world.ore_kind[index]).override_failure_message(str(cells[at])).is_equal(
				want
			)


func test_a_seat_swap_gives_the_mirror_image_of_the_kinds() -> void:
	for map_name: String in ["kestrel_flats", "curlew_crags", "heron_fords", "highland_showcase"]:
		var straight: World = _load("skirmish_" + map_name)
		var swapped: World = _load("skirmish_%s_mirrored" % map_name)
		assert_array(swapped.ore_cell).is_equal(straight.ore_cell)
		for index: int in straight.ore_kind.size():
			assert_int(swapped.ore_kind[index]).override_failure_message(map_name).is_equal(
				1 - straight.ore_kind[index]
			)


func test_no_field_maps_onto_itself_and_mirror_fields_go_to_opposite_seats() -> void:
	for name: String in CROSS:
		var symmetry: String = CROSS[name]
		if symmetry.is_empty():
			continue
		var world: World = _load(name)
		var kind_at: Dictionary[int, int] = {}
		for index: int in world.ore_cell.size():
			kind_at[world.ore_cell[index]] = world.ore_kind[index]
		for field: PackedInt32Array in _fields(world):
			var cells: Array[int] = []
			for index: int in field:
				cells.append(world.ore_cell[index])
			for cell: int in cells:
				var other: int = _partner(world, cell, symmetry)
				assert_bool(kind_at.has(other)).override_failure_message(name).is_true()
				assert_bool(cells.has(other)).override_failure_message(name + ": self").is_false()
				assert_int(kind_at[other]).override_failure_message(name).is_not_equal(
					kind_at[cell]
				)


func test_the_anchors_of_every_two_seat_scenario_are_partners() -> void:
	for name: String in CROSS:
		var symmetry: String = CROSS[name]
		if symmetry.is_empty():
			continue
		var world: World = _load(name)
		var one: Vector2i = _first_building(world, 1)
		assert_bool(one.x >= 0).override_failure_message(name).is_true()
		(
			assert_array([_partner_point(world, one, symmetry)])
			. override_failure_message(name)
			. is_equal([_first_building(world, 2)])
		)


func test_own_cells_per_seat_are_equal_on_every_symmetric_map() -> void:
	for name: String in OWN_CELLS:
		var world: World = _load(name)
		assert_dict(_stock(world)).override_failure_message(name).is_equal(
			{0: OWN_CELLS[name], 1: OWN_CELLS[name]}
		)


## The least gap, in empty tiles, between two cells of different kinds (Chebyshev distance less 1)
## is at least `ore_kind_gap_tiles` on every map a player sees.
func test_fields_of_different_kinds_keep_the_gap() -> void:
	var gap: int = (load(RULES_PATH) as RulesDef).ore_kind_gap_tiles
	assert_int(gap).is_equal(6)
	for name: String in CROSS:
		var world: World = _load(name)
		var least: int = 1 << 30
		for i: int in world.ore_cell.size():
			for j: int in range(i + 1, world.ore_cell.size()):
				if world.ore_kind[i] == world.ore_kind[j]:
					continue
				var a: int = world.ore_cell[i]
				var b: int = world.ore_cell[j]
				var dx: int = absi(a % world.map_cols - b % world.map_cols)
				var dy: int = absi(a / world.map_cols - b / world.map_cols)
				least = mini(least, maxi(dx, dy) - 1)
		assert_int(least).override_failure_message(name).is_greater_equal(gap)


func test_the_tutorials_lesson_field_is_oil_and_the_enemys_brine() -> void:
	for name: String in ["tutorial_basics", "tutorial_strikes", "tutorial_support", "tutorial_air"]:
		var world: World = _load(name)
		var player: Vector2i = _first_building(world, 1)
		var fields: Array[PackedInt32Array] = _fields(world)
		assert_int(fields.size()).override_failure_message(name).is_equal(2)
		var near: int = 0 if _sum(world, fields[0], player) < _sum(world, fields[1], player) else 1
		assert_int(world.ore_kind[fields[near][0]]).override_failure_message(name).is_equal(
			World.HarvestKind.FOSSIL
		)
		assert_int(world.ore_kind[fields[1 - near][0]]).override_failure_message(name).is_equal(
			World.HarvestKind.LITHIUM
		)


## The anchor is the FIRST BUILDING row: a unit spawned before it and a building spawned after it
## do not move it. Player 1 (Facet) spawns a tanker at the bottom right, then a barracks at the top
## left and another at the bottom right; player 2 (Ironward) a barracks in the middle. The top-left
## field is player 1's (LITHIUM); an anchor on the first row or on the last building would give it
## to player 2. Both anchors on one spot: every field ties and goes to the lower player.
func test_the_anchor_is_the_first_building_and_a_tie_goes_to_the_lower_player() -> void:
	var factions: Array[FactionDef] = [null, _faction(RENEW_PATH), _faction(FOSSIL_PATH)]
	var scenario: ScenarioDef = _scenario("kestrel_flats", factions)
	_anchor(scenario, 1, "renew_tanker", Vector2i(60, 60))
	_anchor(scenario, 1, "barracks", Vector2i(2, 2))
	_anchor(scenario, 1, "barracks", Vector2i(56, 60))
	_anchor(scenario, 2, "barracks", Vector2i(40, 40))
	var world: World = World.from_scenario(scenario)
	assert_int(world.ore_mixed).is_equal(1)
	var top_left: int = world.ore_cell.bsearch(4 * 64 + 16)
	assert_int(world.ore_kind[top_left]).is_equal(World.HarvestKind.LITHIUM)
	var tied: ScenarioDef = _scenario("kestrel_flats", factions)
	_anchor(tied, 1, "barracks", Vector2i(30, 30))
	_anchor(tied, 2, "barracks", Vector2i(30, 30))
	var both: World = World.from_scenario(tied)
	assert_dict(_stock(both)).is_equal({World.HarvestKind.LITHIUM: both.ore_cell.size()})


## The distance is Manhattan (the sum of the two axes), not the larger axis: a one-cell field 4
## tiles across and 4 down from player 1's tank (8) and 6 across from player 2's (6) is player 2's,
## though the larger axis would give it to player 1 (4 against 6).
func test_the_distance_is_manhattan() -> void:
	var map: MapDef = MapDef.new()
	var rows: Array[String] = []
	for line: int in 20:
		rows.append(".......o............" if line == 10 else ".".repeat(20))
	map.rows = PackedStringArray(rows)
	map.terrain = load("res://data/terrain/standard.tres") as TerrainSetDef
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = map
	scenario.rules = load(RULES_PATH) as RulesDef
	scenario.player_count = 2
	scenario.factions = [null, _faction(FOSSIL_PATH), _faction(RENEW_PATH)] as Array[FactionDef]
	_anchor(scenario, 1, "light_tank", Vector2i(11, 14))
	_anchor(scenario, 2, "light_tank", Vector2i(1, 10))
	var world: World = World.from_scenario(scenario)
	var tank: int = world.type_ids.find(&"light_tank")
	for row: int in world.unit_id.size():
		if world.type_index[row] == tank:
			var at: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row])
			assert_array([at]).is_equal(
				[Vector2i(11500, 14500) if world.owner[row] == 1 else Vector2i(1500, 10500)]
			)
	assert_int(world.ore_mixed).is_equal(1)
	assert_array(world.ore_kind).is_equal(PackedByteArray([World.HarvestKind.LITHIUM]))


## A player of a kind with no row anchors nothing and owns no field: with no anchor at all, or with
## only one side anchored though the other kind is listed (a side a mission spawns later), the match
## is not mixed, and every cell holds the anchored side's kind (FOSSIL with none).
func test_no_anchor_or_one_anchored_side_gives_ore_mixed_zero() -> void:
	var world: World = _cross("kestrel_flats")
	assert_int(world.ore_mixed).is_equal(0)
	assert_dict(_stock(world)).is_equal({World.HarvestKind.FOSSIL: world.ore_cell.size()})
	var factions: Array[FactionDef] = [null, _faction(FOSSIL_PATH), _faction(RENEW_PATH)]
	for case: Array in [[2, World.HarvestKind.LITHIUM], [1, World.HarvestKind.FOSSIL]]:
		var scenario: ScenarioDef = _scenario("kestrel_flats", factions)
		_anchor(scenario, case[0], "barracks", Vector2i(2, 2))
		var one: World = World.from_scenario(scenario)
		assert_int(one.ore_mixed).override_failure_message(str(case)).is_equal(0)
		assert_dict(_stock(one)).override_failure_message(str(case)).is_equal(
			{case[1]: one.ore_cell.size()}
		)


## The fields `WorldLoad.ore_fields` labels are the 8-connected components, numbered in the order of
## their lowest cell.
func test_ore_fields_labels_the_8_connected_fields_in_order() -> void:
	for name: String in ["skirmish_kestrel_flats", "skirmish_curlew_crags", "perf_bases"]:
		var world: World = _load(name)
		var labels: PackedInt32Array = WorldLoad.ore_fields(world)
		var fields: Array[PackedInt32Array] = _fields(world)
		var firsts: Array[int] = []
		for field: PackedInt32Array in fields:
			firsts.append(field[0])
		firsts.sort()
		for field: PackedInt32Array in fields:
			for index: int in field:
				assert_int(labels[index]).override_failure_message(name).is_equal(
					firsts.find(field[0])
				)
	# Two cells that touch only at a corner are one field.
	var world: World = World.new()
	world.map_cols = 4
	world.map_rows = 4
	world.ore_cell = PackedInt32Array([0, 5, 15])
	assert_array(WorldLoad.ore_fields(world)).is_equal([0, 0, 1])


## The gap is read from the rules data and is in `defs_hash`; the shipped and both dev-arena rules
## files say 6. `ore_square_cells` is gone.
func test_the_gap_is_a_rule_in_defs_hash() -> void:
	assert_bool(World.RULE_SCALARS.has(&"ore_kind_gap_tiles")).is_true()
	assert_bool(World.RULE_SCALARS.has(&"ore_square_cells")).is_false()
	for path: String in [
		RULES_PATH, "res://data/dev/arena/rules.tres", "res://data/dev/arena/arena_4b/rules.tres"
	]:
		(
			assert_int((load(path) as RulesDef).ore_kind_gap_tiles)
			. override_failure_message(path)
			. is_equal(6)
		)
	var base: World = _load("skirmish_kestrel_flats")
	var scenario: ScenarioDef = (
		(load("%sskirmish_kestrel_flats.tres" % SCENARIO_DIR) as ScenarioDef).duplicate()
		as ScenarioDef
	)
	scenario.rules = (scenario.rules.duplicate() as RulesDef)
	scenario.rules.ore_kind_gap_tiles = 7
	var other: World = World.from_scenario(scenario)
	assert_int(other.ore_kind_gap_tiles).is_equal(7)
	assert_int(other.defs_hash()).is_not_equal(base.defs_hash())
	assert_array(other.ore_kind).is_equal(base.ore_kind)


# --- Mirror and factionless ----------------------------------------------------------------------


func test_a_fossil_mirror_gives_every_cell_fossil_and_ore_mixed_zero() -> void:
	var factions: Array[FactionDef] = [null, _faction(FOSSIL_PATH), _faction(FOSSIL_PATH)]
	var world: World = World.from_scenario(_scenario("kestrel_flats", factions))
	assert_int(world.ore_mixed).is_equal(0)
	assert_int(world.ore_kind.size()).is_equal(world.ore_cell.size())
	assert_int(world.ore_cell.size()).is_greater(0)
	assert_dict(_stock(world)).is_equal({World.HarvestKind.FOSSIL: world.ore_cell.size()})


func test_a_renew_mirror_gives_every_cell_lithium_and_ore_mixed_zero() -> void:
	var factions: Array[FactionDef] = [null, _faction(RENEW_PATH), _faction(RENEW_PATH)]
	var world: World = World.from_scenario(_scenario("curlew_crags", factions))
	assert_int(world.ore_mixed).is_equal(0)
	assert_dict(_stock(world)).is_equal({World.HarvestKind.LITHIUM: world.ore_cell.size()})


func test_the_shipped_mirror_scenarios_are_not_mixed() -> void:
	for name: String in [
		"skirmish_heron_fords_fossil_mirror",
		"skirmish_heron_fords_renew_mirror",
		"skirmish_kestrel_flats_fossil_mirror",
		"skirmish_kestrel_flats_renew_mirror",
	]:
		var world: World = World.from_scenario(load("%s%s.tres" % [SCENARIO_DIR, name]))
		var kind: int = World.HarvestKind.LITHIUM if name.contains("renew") else 0
		assert_int(world.ore_mixed).override_failure_message(name).is_equal(0)
		assert_dict(_stock(world)).override_failure_message(name).is_equal(
			{kind: world.ore_cell.size()}
		)


## No faction listed (most unit-test Worlds): every cell FOSSIL and ore_mixed 0, whatever harvester
## a spawn brings, so the sim behaves exactly as before.
func test_a_scenario_with_no_faction_is_fossil_and_unmixed_whatever_it_spawns() -> void:
	var scenario: ScenarioDef = _scenario("kestrel_flats", [] as Array[FactionDef])
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = 1
	spawn.unit = load("res://data/units/renew_tanker.tres") as UnitDef
	spawn.count = 1
	spawn.origin_tile = Vector2i(10, 10)
	scenario.spawns.append(spawn)
	var world: World = World.from_scenario(scenario)
	assert_int(world.ore_mixed).is_equal(0)
	assert_dict(_stock(world)).is_equal({World.HarvestKind.FOSSIL: world.ore_cell.size()})
	assert_array(world.type_harvest_kind).is_equal([1])


func test_listed_factions_without_a_harvester_or_with_a_null_entry_stay_fossil() -> void:
	var bare: FactionDef = FactionDef.new()
	bare.id = &"bare"
	bare.roster = [load("res://data/units/light_tank.tres") as UnitDef]
	var lists: Array[Array] = [
		[null, bare, bare], [null, null, null], [null, null, _faction(FOSSIL_PATH)]
	]
	for list: Array in lists:
		var factions: Array[FactionDef] = []
		factions.assign(list)
		var world: World = World.from_scenario(_scenario("kestrel_flats", factions))
		assert_int(world.ore_mixed).is_equal(0)
		assert_dict(_stock(world)).is_equal({0: world.ore_cell.size()})
	# One side with a Facet harvester beside a side without any harvester is one kind, not two.
	var one: Array[FactionDef] = [null, bare, _faction(RENEW_PATH)]
	var world: World = World.from_scenario(_scenario("kestrel_flats", one))
	assert_int(world.ore_mixed).is_equal(0)
	assert_dict(_stock(world)).is_equal({1: world.ore_cell.size()})


func test_a_world_with_no_map_has_no_ore_kinds() -> void:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.factions = [null, _faction(FOSSIL_PATH), _faction(RENEW_PATH)] as Array[FactionDef]
	var world: World = World.from_scenario(scenario)
	assert_int(world.ore_cell.size()).is_equal(0)
	assert_int(world.ore_kind.size()).is_equal(0)
	# No row: no anchor, so not mixed.
	assert_int(world.ore_mixed).is_equal(0)


# --- Not in the hash -----------------------------------------------------------------------------


func _run(scenario_path: String, ticks: int) -> World:
	var world: World = World.from_scenario(load(scenario_path))
	var none: Array[Command] = []
	for _tick: int in ticks:
		Sim.step(world, none)
	return world


func test_two_runs_give_the_same_hash_and_the_same_kinds() -> void:
	var path: String = "%sskirmish_kestrel_flats.tres" % SCENARIO_DIR
	var first: World = _run(path, 150)
	var second: World = _run(path, 150)
	assert_int(first.state_hash()).is_equal(second.state_hash())
	assert_int(first.defs_hash()).is_equal(second.defs_hash())
	assert_array(first.ore_kind).is_equal(second.ore_kind)
	assert_int(first.ore_mixed).is_equal(second.ore_mixed)


func test_scrambling_the_kinds_leaves_both_hashes_equal() -> void:
	var world: World = _run("%sskirmish_kestrel_flats.tres" % SCENARIO_DIR, 20)
	var state: int = world.state_hash()
	var defs: int = world.defs_hash()
	var parts: PackedInt64Array = world.hash_parts()
	for index: int in world.ore_kind.size():
		world.ore_kind[index] = 1 - world.ore_kind[index]
	world.ore_mixed = 1 - world.ore_mixed
	assert_int(world.state_hash()).is_equal(state)
	assert_int(world.defs_hash()).is_equal(defs)
	assert_array(world.hash_parts()).is_equal(parts)
	assert_bool(World.DERIVED_ARRAYS.has(&"ore_kind")).is_true()
	assert_bool(World.UNHASHED_SCALARS.has(&"ore_mixed")).is_true()
	for list: Array in [World.HASHED_SCALARS, World.ROW_ARRAYS, World.MAP_ARRAYS, World.ORE_ARRAYS]:
		assert_bool(list.has(&"ore_kind") or list.has(&"ore_mixed")).is_false()


## The type tables are in `defs_hash`, so a changed `harvest_kind` is the one thing that moves it;
## the state hash does not read the table.
func test_defs_hash_moves_through_the_type_kind_alone() -> void:
	var world: World = _load("skirmish_kestrel_flats")
	var state: int = world.state_hash()
	var defs: int = world.defs_hash()
	assert_bool(World.TYPE_ARRAYS.has(&"type_harvest_kind")).is_true()
	var tanker: int = world.type_ids.find(&"renew_tanker")
	world.type_harvest_kind[tanker] = World.HarvestKind.FOSSIL
	assert_int(world.defs_hash()).is_not_equal(defs)
	assert_int(world.state_hash()).is_equal(state)


# --- The copies ----------------------------------------------------------------------------------


func test_the_snapshot_and_the_player_view_carry_the_kinds() -> void:
	var world: World = _load("skirmish_kestrel_flats")
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.capture(world, null)
	assert_array(snapshot.ore_kind).is_equal(world.ore_kind)
	assert_int(snapshot.ore_mixed).is_equal(1)
	assert_int(snapshot.ore_cell_max).is_equal(world.ore_cell_max)
	# The effective cap of a mixed match (ADR 0061 section 3): the rule's 20 at 100 percent (P825).
	assert_int(snapshot.ore_cell_max).is_equal(20)
	assert_array(snapshot.type_harvest_kind).is_equal(world.type_harvest_kind)
	var view: PlayerView = PlayerView.of(world, 1)
	assert_array(view.ore_kind).is_equal(world.ore_kind)
	assert_int(view.ore_mixed).is_equal(1)
	assert_array(view.type_harvest_kind).is_equal(world.type_harvest_kind)
	# Copies: a later change of the World does not reach either.
	world.ore_kind[0] = 1 - world.ore_kind[0]
	assert_int(snapshot.ore_kind[0]).is_not_equal(world.ore_kind[0])
	assert_int(view.ore_kind[0]).is_not_equal(world.ore_kind[0])
