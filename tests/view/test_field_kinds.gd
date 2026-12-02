extends GdUnitTestSuite
## The fields by kind (P817 and P825, ADR 0061 sections 2, 5 and 7, STYLE.md "Fields"): in a cross
## match each field is one kind, the nearer player's, and each cell is drawn by its `ore_kind`:
## FOSSIL cells in their field's look from the map's `field_kinds` (oil or gas), LITHIUM cells as
## brine. A field stands one prop on the cell nearest its middle: its FOSSIL prop (a pumpjack on
## oil, P830) or a brine intake; a mirror match draws one look and one prop a field; the stages
## count against the snapshot's effective `ore_cell_max`; and a snapshot whose kinds do not cover
## its cells draws today's look. The fixture map is tests/view/support/ground_rig.gd's.

const Rig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const FOSSIL_PATH: String = "res://data/factions/fossil.tres"
const RENEW_PATH: String = "res://data/factions/renew.tres"
const KESTREL: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const KESTREL_MIRRORED: String = "res://data/scenarios/skirmish_kestrel_flats_mirrored.tres"
## The fixture's fields in a cross match with the anchors of `_with_factions` (player 1, Ironward,
## at tile (0, 0); player 2, Facet, at (7, 5)): field 0 (10, 11 | 18, 19) is nearer player 1, so
## oil; the lone cell 15 and the line (33, 34, 35, 44) are nearer player 2, so brine. Each prop
## stands on the field's middle cell (Rig.WELLHEADS: 10, 15, 34).
const CROSS_LITHIUM: Array[int] = [15, 33, 34, 35, 44]
const CROSS_WELLHEADS: Array[int] = [10, FieldLayer.NO_CELL, FieldLayer.NO_CELL]
const CROSS_INTAKES: Array[int] = [FieldLayer.NO_CELL, 15, 34]

var _runner: MatchRunner
var _ground: GroundLayer
var _fields: FieldLayer


func after_test() -> void:
	CommandQueue.clear()


func test_a_cross_match_draws_each_field_whole_in_its_kind() -> void:
	_build(_with_factions(Rig.scenario(), FOSSIL_PATH, RENEW_PATH))
	var snap: MatchSnapshot = _runner.snapshot
	assert_int(snap.ore_mixed).is_equal(1)
	for field: Array in Rig.FIELDS:
		var kinds: Dictionary[int, bool] = {}
		for index: int in field:
			kinds[snap.ore_kind[index]] = true
		assert_int(kinds.size()).override_failure_message(str(field)).is_equal(1)
	for index: int in Rig.ORE_CELLS.size():
		var cell: int = Rig.ORE_CELLS[index]
		var lithium: bool = snap.ore_kind[index] == World.HarvestKind.LITHIUM
		assert_bool(lithium).override_failure_message(str(cell)).is_equal(CROSS_LITHIUM.has(cell))
		var key: StringName = &"brine_full" if lithium else &"oil_full"
		assert_that(_tile_at(index)).override_failure_message(str(cell)).is_equal(
			_ground.atlas().coords(key)
		)
	# A brine cell steps down in brine, an oil cell in oil. The amounts follow the match's effective
	# cap (ADR 0061 section 3: 20 since P825): a quarter is dry, a half is half.
	var cap: int = snap.ore_cell_max
	await _set_ore([cap, cap, cap / 4, cap / 2])  # Cells 15 (brine) and 18 (oil).
	assert_that(_tile_at(2)).is_equal(_ground.atlas().coords(&"brine_dry"))
	assert_that(_tile_at(3)).is_equal(_ground.atlas().coords(&"oil_half"))


func test_a_cross_match_field_stands_a_pumpjack_and_a_brine_intake_on_its_own_cells() -> void:
	_build(_with_factions(Rig.scenario(), FOSSIL_PATH, RENEW_PATH))
	assert_array(_fields.wellhead_cells()).contains_exactly(CROSS_WELLHEADS)
	assert_array(_fields.intake_cells()).contains_exactly(CROSS_INTAKES)
	# Every fixture field is oil, so its FOSSIL prop is a pumpjack (P830) at its cell's phase. The
	# shadows first (the pumpjacks', then the intakes'), then the bodies in the same order.
	var want: Array[Array] = []
	for cell: int in CROSS_WELLHEADS:
		if cell != FieldLayer.NO_CELL:
			want.append([GroundAtlas.PUMPJACK_SHADOW, cell])
	for cell: int in CROSS_INTAKES:
		if cell != FieldLayer.NO_CELL:
			want.append([GroundAtlas.INTAKE_SHADOW, cell])
	for cell: int in CROSS_WELLHEADS:
		if cell != FieldLayer.NO_CELL:
			var phase: int = LifeClock.pick(
				cell, FieldLayer.PHASE_SALT, GroundAtlas.PUMPJACK_FRAMES
			)
			want.append([GroundAtlas.pumpjack_frame(phase), cell])
	for cell: int in CROSS_INTAKES:
		if cell != FieldLayer.NO_CELL:
			want.append([GroundAtlas.INTAKE, cell])
	var props: Array[Node] = _props()
	assert_int(props.size()).is_equal(want.size())
	assert_int(props.size()).is_equal(6)  # One prop a field, each with its shadow.
	for at: int in want.size():
		var sprite: Sprite2D = props[at] as Sprite2D
		var key: StringName = want[at][0]
		var cell: int = want[at][1]
		var centre: Vector2 = IsoProjection.cell_centre_px(cell % Rig.COLS, cell / Rig.COLS)
		assert_object(sprite.texture).is_same(_ground.atlas().texture())
		assert_that(sprite.region_rect).is_equal(Rect2(_ground.atlas().region(key)))
		assert_that(sprite.offset).is_equal(-GroundAtlas.ANCHORS[key])
		assert_that(sprite.global_position).is_equal_approx(centre, Vector2(0.001, 0.001))
	assert_int(_fields.jack_frames().size()).is_equal(1)
	# Each prop stands on its own kind's cell, and no field stands both.
	for field: int in Rig.FIELDS.size():
		var intake: int = CROSS_INTAKES[field]
		var wellhead: int = CROSS_WELLHEADS[field]
		assert_bool(intake == FieldLayer.NO_CELL or CROSS_LITHIUM.has(intake)).is_true()
		assert_bool(wellhead == FieldLayer.NO_CELL or not CROSS_LITHIUM.has(wellhead)).is_true()
		assert_bool((intake == FieldLayer.NO_CELL) != (wellhead == FieldLayer.NO_CELL)).is_true()


func test_a_pumpjack_stands_still_when_its_fields_fossil_cells_are_dry_whatever_the_brine_holds(
) -> void:
	_build(_with_factions(Rig.scenario(), FOSSIL_PATH, RENEW_PATH))
	var life: LifeSettings = (load("res://data/life_settings.tres") as LifeSettings).duplicate()
	life.reduced = false
	_fields.life = life
	var most: int = _runner.world.ore_cell_max
	var amounts: Array[int] = []
	for cell: int in Rig.ORE_CELLS:  # FOSSIL cells empty, LITHIUM cells full.
		amounts.append(most if CROSS_LITHIUM.has(cell) else 0)
	await _set_ore(amounts)
	var shown: PackedInt32Array = _fields.jack_frames().duplicate()
	for step: int in 4:
		_fields.animate(float((step + 1) * life.pumpjack_frame_ms))
	assert_int(_fields.jack_write_count()).is_equal(0)
	assert_array(Array(_fields.jack_frames())).is_equal(Array(shown))
	amounts[Rig.ORE_CELLS.find(18)] = most  # A cell of field 0 (oil) holds oil again.
	await _set_ore(amounts)
	_fields.animate(float(5 * life.pumpjack_frame_ms))
	assert_int(_fields.jack_write_count()).is_equal(1)  # Only field 0's pumpjack nods.


func test_a_facet_mirror_match_is_all_brine_with_one_intake_a_field_and_no_wellhead() -> void:
	_build(_with_factions(Rig.scenario(), RENEW_PATH, RENEW_PATH))
	assert_int(_runner.snapshot.ore_mixed).is_equal(0)
	for index: int in Rig.ORE_CELLS.size():
		assert_that(_tile_at(index)).is_equal(_ground.atlas().coords(&"brine_full"))
	assert_array(_fields.intake_cells()).contains_exactly(Rig.WELLHEADS)  # The middle cells.
	for cell: int in _fields.wellhead_cells():
		assert_int(cell).is_equal(FieldLayer.NO_CELL)
	assert_int(_props().size()).is_equal(6)  # Three intake shadows, then three intakes.
	for at: int in 6:
		var key: StringName = GroundAtlas.INTAKE_SHADOW if at < 3 else GroundAtlas.INTAKE
		var region: Rect2 = Rect2(_ground.atlas().region(key))
		assert_that((_props()[at] as Sprite2D).region_rect).is_equal(region)


func test_an_ironward_mirror_match_is_todays_look_with_the_maps_field_kinds() -> void:
	var scenario: ScenarioDef = _with_factions(Rig.scenario(), FOSSIL_PATH, FOSSIL_PATH)
	scenario.map.field_kinds = PackedStringArray(["oil", "gas"])  # The line is past the end: oil.
	_build(scenario)
	assert_int(_runner.snapshot.ore_mixed).is_equal(0)
	for index: int in Rig.ORE_CELLS.size():
		var key: StringName = &"gas_full" if index == 2 else &"oil_full"  # Cell 15 is field 1.
		assert_that(_tile_at(index)).override_failure_message(str(index)).is_equal(
			_ground.atlas().coords(key)
		)
	assert_array(_fields.wellhead_cells()).contains_exactly(Rig.WELLHEADS)
	for cell: int in _fields.intake_cells():
		assert_int(cell).is_equal(FieldLayer.NO_CELL)
	assert_int(_props().size()).is_equal(6)


func test_a_cross_match_draws_a_gas_field_as_gas_and_the_others_fields_as_brine() -> void:
	var scenario: ScenarioDef = _with_factions(Rig.scenario(), FOSSIL_PATH, RENEW_PATH)
	scenario.map.field_kinds = PackedStringArray(["gas", "gas", "gas"])
	_build(scenario)
	for index: int in Rig.ORE_CELLS.size():
		var lithium: bool = CROSS_LITHIUM.has(Rig.ORE_CELLS[index])
		var key: StringName = &"brine_full" if lithium else &"gas_full"
		assert_that(_tile_at(index)).is_equal(_ground.atlas().coords(key))
	# A lookup that names brine for a field draws its FOSSIL cells as oil: brine is LITHIUM's.
	_build(scenario, func(_field: int) -> StringName: return GroundAtlas.BRINE)
	assert_that(_tile_at(3)).is_equal(_ground.atlas().coords(&"oil_full"))  # Cell 18, FOSSIL.


## P828 (ADR 0061 section 2 as amended 2026-12-01): Kestrel Flats as a cross match in both seat
## orders, loaded the real way. Every field draws one look (every cell in one kind's stage tiles,
## brine for a LITHIUM field) and stands exactly one prop: a pumpjack or a wellhead on an oil or gas
## field, an intake on a brine field. The seats split the fields evenly, and swapping the seats
## swaps the kind of every field.
@warning_ignore("integer_division")
func test_kestrel_flats_cross_in_both_seat_orders_draws_one_look_and_one_prop_a_field() -> void:
	var kind_at: Dictionary[Vector2i, StringName] = {}
	var brine_by_seat: Array[PackedByteArray] = []
	for path: String in [KESTREL, KESTREL_MIRRORED]:
		_build(load(path) as ScenarioDef)
		var snap: MatchSnapshot = _runner.snapshot
		assert_int(snap.ore_mixed).override_failure_message(path).is_equal(1)
		if kind_at.is_empty():
			for kind: StringName in GroundAtlas.KINDS:
				for stage: StringName in GroundAtlas.STAGES:
					kind_at[_ground.atlas().coords(StringName("%s_%s" % [kind, stage]))] = kind
		var fields: Array[PackedInt32Array] = _fields.fields()
		assert_int(fields.size()).override_failure_message(path).is_greater(0)
		var brine: PackedByteArray = PackedByteArray()
		var props: int = 0
		for field: int in fields.size():
			var note: String = "%s field %d" % [path, field]
			var looks: Dictionary[StringName, bool] = {}
			for index: int in fields[field]:
				var cell: int = snap.ore_cell[index]
				var at: Vector2i = Vector2i(cell % snap.map_cols, cell / snap.map_cols)
				looks[kind_at.get(_fields.get_cell_atlas_coords(at), &"none")] = true
			assert_int(looks.size()).override_failure_message(note).is_equal(1)
			var look: StringName = looks.keys()[0]
			var lithium: bool = look == GroundAtlas.BRINE
			assert_bool(look == &"none").override_failure_message(note).is_false()
			var wellhead: int = _fields.wellhead_cells()[field]
			var intake: int = _fields.intake_cells()[field]
			assert_bool(intake != FieldLayer.NO_CELL).override_failure_message(note).is_equal(
				lithium
			)
			assert_bool(wellhead != FieldLayer.NO_CELL).override_failure_message(note).is_equal(
				not lithium
			)
			props += 1
			brine.append(1 if lithium else 0)
		assert_int(_props().size()).override_failure_message(path).is_equal(props * 2)
		assert_int(brine.count(1)).override_failure_message(path).is_equal(fields.size() / 2)
		brine_by_seat.append(brine)
	# The mirrored scenario is the same map with the seats swapped: each field's kind flips.
	assert_int(brine_by_seat[0].size()).is_equal(brine_by_seat[1].size())
	for field: int in brine_by_seat[0].size():
		assert_int(brine_by_seat[1][field]).is_equal(1 - brine_by_seat[0][field])


func test_the_stages_count_against_the_snapshots_effective_cap_not_the_rules() -> void:
	# A mixed match's cells hold more than the rules' ore_cell_max (ADR 0061 section 5, P812): the
	# World's effective value reaches the layer through the snapshot.
	_build(Rig.scenario(), Callable(), 40)
	assert_int(_runner.snapshot.ore_cell_max).is_equal(40)
	await _set_ore([20, 27, 26, 13])  # Of 40: half, full, half, dry.
	assert_int(_stage(0)).is_equal(1)
	assert_int(_stage(1)).is_equal(0)
	assert_int(_stage(2)).is_equal(1)
	assert_int(_stage(3)).is_equal(2)


func test_a_snapshot_whose_kinds_do_not_cover_its_cells_draws_every_cell_fossil() -> void:
	_build(_with_factions(Rig.scenario(), FOSSIL_PATH, RENEW_PATH))
	var snap: MatchSnapshot = _runner.snapshot
	snap.ore_kind = PackedByteArray([World.HarvestKind.LITHIUM])  # One entry for nine cells.
	var layer: FieldLayer = auto_free(FieldLayer.new())
	layer.begin(snap, _ground.atlas(), snap.ore_cell_max)
	for cell: int in Rig.ORE_CELLS:
		var at: Vector2i = Vector2i(cell % Rig.COLS, cell / Rig.COLS)
		assert_that(layer.get_cell_atlas_coords(at)).is_equal(_ground.atlas().coords(&"oil_full"))
	assert_array(layer.wellhead_cells()).contains_exactly(Rig.WELLHEADS)


func _build(scenario: ScenarioDef, kind_of: Callable = Callable(), cap: int = 0) -> void:
	if is_instance_valid(_ground):
		_ground.free()
	if is_instance_valid(_runner):
		_runner.free()
	_runner = auto_free(Rig.runner(scenario))
	if cap > 0:  # As P812's effective value would set it.
		_runner.world.ore_cell_max = cap
	_runner.run_ticks(1)  # Past tick 0, whose regrowth would add 1 to every cell below the most.
	_ground = auto_free(GroundLayer.new())
	_ground.runner = _runner
	_fields = _ground.get_node("Fields")
	if kind_of.is_valid():
		_fields.kind_of = kind_of
	add_child(_ground)


## `scenario` with `first` and `second` listed as the factions of players 1 and 2, and a light tank
## of each as its anchor (P825): player 1's at tile (0, 0), player 2's at (7, 5).
func _with_factions(scenario: ScenarioDef, first: String, second: String) -> ScenarioDef:
	var factions: Array[FactionDef] = [null, load(first) as FactionDef, load(second) as FactionDef]
	scenario.factions = factions
	for player: int in [1, 2]:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = player
		spawn.unit = load("res://data/units/light_tank.tres") as UnitDef
		spawn.count = 1
		spawn.origin_tile = Vector2i(0, 0) if player == 1 else Vector2i(7, 5)
		scenario.spawns.append(spawn)
	return scenario


## Puts `amounts` into the first ore cells of the World, plays a tick and lets the layer look.
func _set_ore(amounts: Array[int]) -> void:
	for index: int in amounts.size():
		_runner.world.ore_amount[index] = amounts[index]
	_runner.run_ticks(1)
	await await_idle_frame()


## The atlas coordinates of the stage tile on ore cell `index`.
func _tile_at(index: int) -> Vector2i:
	var cell: int = Rig.ORE_CELLS[index]
	return _fields.get_cell_atlas_coords(Vector2i(cell % Rig.COLS, cell / Rig.COLS))


## The prop sprites: the shadows first, then the bodies.
func _props() -> Array[Node]:
	return _fields.get_node("Props").get_children()


## The stage (0 full, 1 half, 2 dry) of the tile on ore cell `index` in any kind, -1 for none.
func _stage(index: int) -> int:
	for kind: StringName in GroundAtlas.KINDS:
		for stage: int in GroundAtlas.STAGES.size():
			var key: StringName = StringName("%s_%s" % [kind, GroundAtlas.STAGES[stage]])
			if _tile_at(index) == _ground.atlas().coords(key):
				return stage
	return -1
