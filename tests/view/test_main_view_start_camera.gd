extends GdUnitTestSuite
## The match opens on the local player's start (main_view.gd). A generated Skirmish plays a copy of
## its template with the start of the generated map: the camera must use that copy's tile, not the
## template's, which is a corner of another map (Michael's report of 2026-12-16: a Skirmish opened
## on the dark unexplored top corner).

const CATALOG_PATH: String = "res://data/maps/catalog.tres"
const SEEDS: Array[int] = [12345, 7, 90210]
## Michael's Pixel 9a, upright and sideways (the report came from the upright one).
const PHONE_SIZES: Array[Vector2i] = [Vector2i(1080, 2424), Vector2i(2424, 1080)]
## How far the view's centre may be from the HQ's: a quarter of a tile's width.
const HQ_TOLERANCE_PX: float = 16.0

var _made: Array[Node] = []
var _window_size_before: Vector2i


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func after_test() -> void:
	for node: Node in _made:
		if is_instance_valid(node):
			remove_child(node)
			node.free()
	_made.clear()
	CommandQueue.clear()


func test_a_generated_skirmish_opens_on_the_local_start() -> void:
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	var checked: int = 0
	for map: StringName in maps.map_ids():
		for map_seed: int in SEEDS:
			var spec: MapSpec = MapSelect.spec_for(map, map_seed)
			if spec == null:
				continue
			var setup: MatchSetup = MapSelect.make_setup(
				maps, map, MapSelect.FOSSIL, &"normal", spec
			)
			assert_object(setup).is_not_null()
			var runner: MatchRunner = await _open(setup)
			var played: ScenarioDef = runner.played_scenario
			assert_object(played).is_not_same(runner.scenario)
			var start: Vector2 = IsoProjection.cell_centre_px(
				played.camera_start_tile.x, played.camera_start_tile.y
			)
			var camera: RtsCamera = _made.back().get_node("Camera") as RtsCamera
			(
				assert_float(camera.position.distance_to(start))
				. override_failure_message(
					(
						"%s seed %d: the camera opens at %s, the local start is %s"
						% [map, map_seed, camera.position, start]
					)
				)
				. is_less(1.0)
			)
			checked += 1
	assert_int(checked).is_greater(0)


## The local player's start units are in view when the match opens, upright and sideways.
func test_the_local_start_units_are_in_view_in_both_orientations() -> void:
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	for map: StringName in maps.map_ids():
		for size: Vector2i in PHONE_SIZES:
			get_window().size = size
			await await_idle_frame()
			var spec: MapSpec = MapSelect.spec_for(map, SEEDS[0])
			var setup: MatchSetup = MapSelect.make_setup(
				maps, map, MapSelect.FOSSIL, &"normal", spec
			)
			var runner: MatchRunner = await _open(setup)
			var played: ScenarioDef = runner.played_scenario
			var view: Rect2 = (_made.back().get_node("Camera") as RtsCamera).visible_world_rect()
			var seen: int = 0
			for spawn: SpawnDef in played.spawns:
				if spawn.owner != played.local_player:
					continue
				var at: Vector2 = IsoProjection.cell_centre_px(
					spawn.origin_tile.x, spawn.origin_tile.y
				)
				(
					assert_bool(view.has_point(at))
					. override_failure_message(
						(
							"%s at %s: the start unit at %s is outside the view %s"
							% [map, size, at, view]
						)
					)
					. is_true()
				)
				seen += 1
			assert_int(seen).is_greater(0)
			after_test()


## The local HQ is the middle of the opening view (row 243), fixed and generated, upright and
## sideways: the camera's centre is the centre of its footprint, within a quarter of a tile.
func test_the_local_hq_is_centred_upright_and_sideways() -> void:
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	var checked: int = 0
	for map: StringName in maps.map_ids():
		for spec: MapSpec in [null, MapSelect.spec_for(map, SEEDS[0])]:
			for size: Vector2i in PHONE_SIZES:
				get_window().size = size
				await await_idle_frame()
				var setup: MatchSetup = MapSelect.make_setup(
					maps, map, MapSelect.FOSSIL, &"normal", spec
				)
				var runner: MatchRunner = await _open(setup)
				var hq: Vector2 = _hq_centre(runner.played())
				var camera: RtsCamera = _made.back().get_node("Camera") as RtsCamera
				var centre: Vector2 = camera.get_screen_center_position()
				var what: String = (
					"%s %s at %s" % [map, "generated" if spec != null else "fixed", size]
				)
				(
					assert_float(centre.distance_to(hq))
					. override_failure_message(
						"%s: the view's centre is %s, the HQ's %s" % [what, centre, hq]
					)
					. is_less(HQ_TOLERANCE_PX)
				)
				assert_bool(camera.visible_world_rect().has_point(hq)).is_true()
				checked += 1
				after_test()
	assert_int(checked).is_greater_equal(maps.map_ids().size() * 2)


func test_a_fixed_map_opens_on_its_own_camera_tile() -> void:
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	var map: StringName = maps.map_ids()[0]
	var setup: MatchSetup = MapSelect.make_setup(maps, map, MapSelect.FOSSIL, &"normal", null)
	var runner: MatchRunner = await _open(setup)
	var tile: Vector2i = runner.scenario.camera_start_tile
	var camera: RtsCamera = _made.back().get_node("Camera") as RtsCamera
	var want: Vector2 = IsoProjection.cell_centre_px(tile.x, tile.y)
	assert_float(camera.position.distance_to(want)).is_less(1.0)


## The ground centre, world px, of the local player's largest building at the start: its HQ.
func _hq_centre(played: ScenarioDef) -> Vector2:
	var best: SpawnDef = null
	for spawn: SpawnDef in played.spawns:
		var def: BuildingDef = spawn.unit as BuildingDef
		if spawn.owner != played.local_player or def == null:
			continue
		var area: int = def.footprint.x * def.footprint.y
		if (
			best == null
			or (
				area
				> (best.unit as BuildingDef).footprint.x * (best.unit as BuildingDef).footprint.y
			)
		):
			best = spawn
	assert_object(best).is_not_null()
	var size: Vector2i = (best.unit as BuildingDef).footprint
	return IsoProjection.ground_to_px(
		best.origin_tile.x * 1000 + size.x * 500, best.origin_tile.y * 1000 + size.y * 500
	)


func _open(setup: MatchSetup) -> MatchRunner:
	var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner")
	assert_int(setup.apply(runner)).is_equal(OK)
	add_child(main)
	_made.append(main)
	await await_idle_frame()
	runner.wait_idle()
	return runner
