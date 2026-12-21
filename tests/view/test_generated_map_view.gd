extends GdUnitTestSuite
## A generated Skirmish draws the map it plays (MatchRunner.played()), not its template's. The
## template's fixed map had no relief (kestrel's has since row 257), so the views that read
## `runner.scenario` drew a generated map flat: no cliffs, no ramps, no woods props (Michael's
## report of 2026-12-16, row 241b: "you can't see the high ground").

const CATALOG_PATH: String = "res://data/maps/catalog.tres"
const MAP_SEED: int = 12345

var _made: Array[Node] = []


func after_test() -> void:
	for node: Node in _made:
		if is_instance_valid(node):
			remove_child(node)
			node.free()
	_made.clear()
	CommandQueue.clear()


func test_played_is_the_generated_copy_and_the_template_without_a_spec() -> void:
	var runner: MatchRunner = MatchRunner.new()
	runner.scenario = ScenarioDef.new()
	assert_object(runner.played()).is_same(runner.scenario)
	runner.played_scenario = ScenarioDef.new()
	assert_object(runner.played()).is_same(runner.played_scenario)
	runner.free()


func test_a_generated_skirmish_raises_its_relief() -> void:
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	var flat_templates: int = 0  # Kestrel's own map is raised since row 257; the others are flat.
	for map: StringName in maps.map_ids():
		var spec: MapSpec = MapSelect.spec_for(map, MAP_SEED)
		var setup: MatchSetup = MapSelect.make_setup(maps, map, MapSelect.FOSSIL, &"normal", spec)
		var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
		var runner: MatchRunner = main.get_node("MatchRunner")
		assert_int(setup.apply(runner)).is_equal(OK)
		add_child(main)
		_made.append(main)
		await await_idle_frame()
		runner.wait_idle()
		await await_idle_frame()
		flat_templates += 0 if runner.scenario.map.relief else 1
		assert_bool(runner.played().map.relief).is_true()
		var walls: WallLayer = main.get_node("WallLayer") as WallLayer
		(
			assert_bool(walls.raises_walls)
			. override_failure_message("%s: the generated map's relief is not raised" % map)
			. is_true()
		)
		(
			assert_int(walls.row_count())
			. override_failure_message("%s: no relief row is drawn" % map)
			. is_greater(0)
		)
		after_test()
	(
		assert_int(flat_templates)
		. override_failure_message("the case needs a template without relief")
		. is_greater(0)
	)
