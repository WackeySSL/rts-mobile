extends GdUnitTestSuite
## Roads as decoration (plan row P656f, ADR 0053 section 7 and question 4): a map look's
## `decor.tres` lists road cells and their pieces, a road piece replaces the cell's base piece in
## the same one write, and nothing in the sim or in `data/` knows about roads, so units are no
## faster on them.

const Rig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const LOOKS: String = "res://assets/art/terrain/looks"
const FIXTURE_LOOKS: String = "res://tests/view/fixtures/looks"
const MAPS: Array[String] = [
	"kestrel_flats", "curlew_crags", "heron_fords", "tutorial_basics", "tutorial_drills"
]
## The shipped looks that lay roads, and the map each one belongs to.
const ROAD_LOOKS: Dictionary[StringName, String] = {
	&"heron": "heron_fords", &"crags": "curlew_crags"
}
const ORE: int = 5  ## Its index in the standard terrain set.
const EDGE_STEPS: Dictionary[String, Vector2i] = {
	"ne": Vector2i(0, -1), "se": Vector2i(1, 0), "sw": Vector2i(0, 1), "nw": Vector2i(-1, 0)
}


func after_test() -> void:
	CommandQueue.clear()


func test_every_shipped_decor_list_loads_with_road_masks_the_kit_has() -> void:
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	var masks: PackedStringArray = kit.masks[TerrainKit.ROAD]
	var found: int = 0
	for look: String in DirAccess.get_directories_at(LOOKS):
		var path: String = "%s/%s/decor.tres" % [LOOKS, look]
		if not ResourceLoader.exists(path):
			continue
		var decor: LookDecorDef = load(path) as LookDecorDef
		assert_object(decor).override_failure_message(path).is_not_null()
		assert_bool(decor.roads.is_empty()).override_failure_message(path).is_false()
		for cell: Vector2i in decor.roads:
			assert_bool(masks.has(String(decor.roads[cell]))).is_true()
		found += 1
	assert_int(found).is_equal(ROAD_LOOKS.size())


func test_road_cells_sit_only_on_low_passable_ground_with_a_road_piece_and_join_up() -> void:
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	for look: StringName in ROAD_LOOKS:
		var map: MapDef = load("res://data/maps/%s.tres" % ROAD_LOOKS[look]) as MapDef
		assert_that(map.ground_look).is_equal(look)
		var decor: LookDecorDef = load("%s/%s/decor.tres" % [LOOKS, look]) as LookDecorDef
		var size: Vector2i = map.size_tiles()
		for cell: Vector2i in decor.roads:
			var where: String = "%s %s" % [look, cell]
			assert_bool(Rect2i(Vector2i.ZERO, size).has_point(cell)).is_true()
			var def: TerrainDef = _terrain_at(map, cell)
			for cost: int in def.cost:
				assert_int(cost).override_failure_message(where).is_greater(0)
			var key: StringName = TerrainKit.road_key(kit, def.id, decor.roads[cell])
			assert_that(key).override_failure_message(where).is_not_equal(&"")
			if not map.heights.is_empty():
				assert_str(map.heights[cell.y][cell.x]).override_failure_message(where).is_equal(
					"0"
				)
			# Each edge the piece leaves through meets another road cell or the map's edge.
			for edge: String in String(decor.roads[cell]).split("_"):
				var next: Vector2i = cell + EDGE_STEPS[edge]
				if Rect2i(Vector2i.ZERO, size).has_point(next):
					assert_bool(decor.roads.has(next)).override_failure_message(where).is_true()


func test_a_road_cell_draws_its_terrains_road_piece_and_a_terrain_without_one_its_base() -> void:
	var runner: MatchRunner = auto_free(Rig.runner(_lane_scenario()))
	var ground: GroundLayer = _add_ground(runner)
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	var decor: LookDecorDef = load("%s/lane/decor.tres" % FIXTURE_LOOKS) as LookDecorDef
	for col: int in Rig.COLS:
		assert_that(_base_key(ground, col, 3)).is_equal(&"grass/road/nw_se")
	assert_that(_base_key(ground, 1, 0)).is_equal(&"sand/road/ne_sw")
	# The scrub cell (2, 0) is listed, but the kit has no scrub road: its hashed base.
	assert_that(_base_key(ground, 2, 0)).is_equal(TerrainKit.base_key(kit, &"scrub", 2, 0))
	for row: int in Rig.ROW_COUNT:
		for col: int in Rig.COLS:
			if decor.roads.has(Vector2i(col, row)):
				continue
			var id: StringName = _id(col, row)
			assert_that(_base_key(ground, col, row)).is_equal(
				TerrainKit.base_key(kit, id, col, row)
			)


func test_roads_keep_the_write_bound_every_cell_once_then_one_per_changed_cell() -> void:
	var runner: MatchRunner = auto_free(Rig.runner(_lane_scenario()))
	var ground: GroundLayer = _add_ground(runner)
	assert_int(ground.write_count()).is_equal(Rig.COLS * Rig.ROW_COUNT)
	assert_bool(ground.covers_map()).is_true()
	assert_int(ground.get_used_cells().size()).is_equal(0)  # No SVG diamond under a kit look.
	var edges: int = ground.edge_write_count()
	for _i: int in 3:
		await await_idle_frame()
	assert_int(ground.write_count()).is_equal(Rig.COLS * Rig.ROW_COUNT)
	# The road cell (5, 3) turns to ore: the kit has no ore road, so it takes the ore base.
	runner.world.set_terrain(3 * Rig.COLS + 5, ORE)
	runner.run_ticks(1)
	await await_idle_frame()
	assert_int(ground.write_count()).is_equal(Rig.COLS * Rig.ROW_COUNT + 1)
	assert_int(ground.edge_write_count() - edges).is_between(1, 9)
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	assert_that(_base_key(ground, 5, 3)).is_equal(TerrainKit.base_key(kit, &"ore", 5, 3))
	# Back to grass: the road returns, one more write.
	runner.world.set_terrain(3 * Rig.COLS + 5, Rig.GRASS)
	runner.run_ticks(1)
	await await_idle_frame()
	assert_int(ground.write_count()).is_equal(Rig.COLS * Rig.ROW_COUNT + 2)
	assert_that(_base_key(ground, 5, 3)).is_equal(&"grass/road/nw_se")


func test_every_shipped_map_writes_each_cell_once_with_its_looks_roads() -> void:
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	for map_name: String in MAPS:
		var scenario: ScenarioDef = ScenarioDef.new()
		scenario.map = load("res://data/maps/%s.tres" % map_name)
		scenario.rules = load(Rig.RULES)
		var runner: MatchRunner = auto_free(Rig.runner(scenario))
		var ground: GroundLayer = auto_free(GroundLayer.new())
		ground.runner = runner
		ground.kit = kit
		add_child(ground)
		await await_idle_frame()
		var cells: int = runner.snapshot.map_cols * runner.snapshot.map_rows
		assert_int(ground.write_count()).override_failure_message(map_name).is_equal(cells)
		assert_bool(ground.covers_map()).override_failure_message(map_name).is_true()


func test_roads_set_from_code_draw_on_a_map_with_no_look() -> void:
	var runner: MatchRunner = auto_free(Rig.runner(Rig.scenario()))
	var ground: GroundLayer = auto_free(GroundLayer.new())
	ground.runner = runner
	ground.kit = load(KIT) as TerrainKitDef
	var roads: LookDecorDef = LookDecorDef.new()
	roads.roads = {Vector2i(0, 3): &"nw_se", Vector2i(1, 3): &"nw_se"}
	ground.decor = roads
	add_child(ground)
	assert_that(_base_key(ground, 0, 3)).is_equal(&"grass/road/nw_se")
	assert_that(_base_key(ground, 1, 3)).is_equal(&"grass/road/nw_se")
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	assert_that(_base_key(ground, 2, 3)).is_equal(TerrainKit.base_key(kit, &"grass", 2, 3))
	assert_int(ground.write_count()).is_equal(Rig.COLS * Rig.ROW_COUNT)


func test_no_sim_ai_or_data_file_knows_the_decor_and_no_terrain_is_a_road() -> void:
	for root: String in ["res://game/sim", "res://game/ai", "res://game/core", "res://data"]:
		for path: String in _files(root):
			var text: String = FileAccess.get_file_as_string(path)
			for word: String in ["LookDecorDef", "decor.tres", "road_key"]:
				assert_bool(text.contains(word)).override_failure_message(path).is_false()
	var terrain: TerrainSetDef = load(Rig.TERRAIN) as TerrainSetDef
	for def: TerrainDef in terrain.terrains:
		assert_bool(String(def.id).contains("road")).is_false()


## The rig's scenario on the fixture look `lane`, whose kit is the standard one.
func _lane_scenario() -> ScenarioDef:
	var scenario: ScenarioDef = Rig.scenario()
	scenario.map.ground_look = &"lane"
	return scenario


func _add_ground(runner: MatchRunner) -> GroundLayer:
	var ground: GroundLayer = auto_free(GroundLayer.new())
	ground.runner = runner
	ground.kit = load(KIT) as TerrainKitDef
	ground.kit_look_root = FIXTURE_LOOKS
	add_child(ground)
	return ground


## The kit key of the base layer's tile on (`col`, `row`), "" for none.
func _base_key(ground: GroundLayer, col: int, row: int) -> StringName:
	var coords: Vector2i = ground.base_layer().get_cell_atlas_coords(Vector2i(col, row))
	if coords == Vector2i(-1, -1):
		return &""
	for key: StringName in (load(KIT) as TerrainKitDef).pieces:
		if ground.atlas().kit_coords(key) == coords:
			return key
	return &""


func _id(col: int, row: int) -> StringName:
	var ids: Array[StringName] = [&"grass", &"sand", &"scrub", &"rock", &"water", &"ore"]
	return ids[".:^#~o".find(Rig.ROWS[row][col])]


func _terrain_at(map: MapDef, cell: Vector2i) -> TerrainDef:
	var symbol: String = map.rows[cell.y][cell.x]
	for def: TerrainDef in map.terrain.terrains:
		if def.symbol == symbol:
			return def
	return null


func _files(root: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(root):
		if file.ends_with(".gd") or file.ends_with(".tres"):
			found.append(root.path_join(file))
	for sub: String in DirAccess.get_directories_at(root):
		found.append_array(_files(root.path_join(sub)))
	return found


func test_no_blend_or_shore_covers_a_drawn_road_piece() -> void:
	var runner: MatchRunner = auto_free(Rig.runner(_lane_scenario()))
	var ground: GroundLayer = _add_ground(runner)
	# Row 3 is the road; row 4 holds ore (1, 4) to (3, 4), which blends onto lower grass beside it.
	for col: int in [1, 2, 3]:
		var road: Vector2i = Vector2i(col, 3)
		assert_that(_base_key(ground, road.x, road.y)).is_equal(&"grass/road/nw_se")
		assert_that(ground.edge_layer().get_cell_atlas_coords(road)).is_equal(Vector2i(-1, -1))
	# A grass cell off the road keeps its blend: (0, 4) beside the ore at (1, 4).
	assert_that(ground.edge_layer().get_cell_atlas_coords(Vector2i(0, 4))).is_not_equal(
		Vector2i(-1, -1)
	)
