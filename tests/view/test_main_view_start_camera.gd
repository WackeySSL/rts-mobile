extends GdUnitTestSuite
## The match opens on the local player's start (main_view.gd). A generated Skirmish plays a copy of
## its template with the start of the generated map: the camera must use that copy's tile, not the
## template's, which is a corner of another map (Michael's report of 2026-12-16: a Skirmish opened
## on the dark unexplored top corner).

const CATALOG_PATH: String = "res://data/maps/catalog.tres"
const SEEDS: Array[int] = [12345, 7, 90210]

var _made: Array[Node] = []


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


func test_a_fixed_map_opens_on_its_own_camera_tile() -> void:
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	var map: StringName = maps.map_ids()[0]
	var setup: MatchSetup = MapSelect.make_setup(maps, map, MapSelect.FOSSIL, &"normal", null)
	var runner: MatchRunner = await _open(setup)
	var tile: Vector2i = runner.scenario.camera_start_tile
	var camera: RtsCamera = _made.back().get_node("Camera") as RtsCamera
	var want: Vector2 = IsoProjection.cell_centre_px(tile.x, tile.y)
	assert_float(camera.position.distance_to(want)).is_less(1.0)


func _open(setup: MatchSetup) -> MatchRunner:
	var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner")
	assert_int(setup.apply(runner)).is_equal(OK)
	add_child(main)
	_made.append(main)
	await await_idle_frame()
	runner.wait_idle()
	return runner
