extends GdUnitTestSuite
## Plan row B32: scenes/main.tscn names its default scenario by path (`default_scenario_path`), not
## as an ext_resource, so the match scene does not depend on controls_test or the data/dev files
## behind it, and the Play build can leave them out. The runner loads the path when it enters the
## tree and nothing set `scenario` first, in time for every `_ready`. A scenario set before
## `add_child` (MatchSetup.apply, every shipped match) wins, and the default is never loaded.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const MAIN: String = "res://scenes/main.tscn"
const DEFAULT: String = "res://data/scenarios/controls_test.tres"
const OTHER: String = "res://data/scenarios/skirmish_kestrel_flats.tres"


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()


func test_main_does_not_depend_on_its_default_scenario() -> void:
	var deps: PackedStringArray = ResourceLoader.get_dependencies(MAIN)
	for dep: String in deps:
		assert_str(dep).override_failure_message(dep).not_contains("data/scenarios/")
		assert_str(dep).override_failure_message(dep).not_contains("data/dev/")
	var text: String = FileAccess.get_file_as_string(MAIN)
	assert_str(text).contains('default_scenario_path = "%s"' % DEFAULT)


func test_the_default_is_set_right_after_add_child() -> void:
	var main: Node = (load(MAIN) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
	assert_object(runner.scenario).is_null()  # Not loaded until the runner enters the tree.
	add_child(main)
	assert_object(runner.scenario).is_not_null()
	assert_str(runner.scenario.resource_path).is_equal(DEFAULT)
	remove_child(main)
	main.free()


func test_a_scenario_set_before_add_child_wins() -> void:
	var main: Node = (load(MAIN) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
	runner.scenario = load(OTHER) as ScenarioDef
	add_child(main)
	assert_str(runner.scenario.resource_path).is_equal(OTHER)
	remove_child(main)
	main.free()
