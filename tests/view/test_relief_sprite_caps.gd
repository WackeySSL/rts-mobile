extends GdUnitTestSuite
## ADR 0055's sorted-item budget, as amended on 2026-12-21 (WOOD2): per 64 x 64 map at most
## `RELIEF_MAX` relief items (tops, faces, rims, crest shades, ramps) and `PROPS_MAX` props (trees
## and houses), over the plan's 30 generated maps. The worst 64 map of that sweep is pinned here
## exactly, so a change to what the relief or the woods draw shows up as a re-pin with its reason.

## The caps: the sweep's worst plus about 15 % (relief worst 2,837 on kestrel_flats 64 seed 3;
## props worst 1,379 on kestrel_flats 56 seed 6, more than any 64 map's 1,071).
const RELIEF_MAX: int = 3300
const PROPS_MAX: int = 1600
## The worst 64 map by total: map_3, size 64, seed 4 (MapGen VERSION 16, row 254's crest shades).
const TYPE: StringName = &"map_3"
const SIZE: int = 64
const MAP_SEED: int = 4
const PIECES: int = 3860
const PROPS: int = 1071

var _main: Node = null


func after_test() -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	_main = null
	CommandQueue.clear()


func test_the_worst_64_map_is_pinned_and_under_both_caps() -> void:
	var spec: MapSpec = MapGen.spec_for(MAP_SEED, TYPE, SIZE)
	assert_object(spec).is_not_null()
	assert_array(GeneratedMatch.problems(spec)).is_empty()
	var maps: MapCatalog = load("res://data/maps/catalog.tres") as MapCatalog
	_main = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner")
	var setup: MatchSetup = MapSelect.make_setup(maps, TYPE, MapSelect.FOSSIL, &"normal", spec)
	assert_int(setup.apply(runner)).is_equal(OK)
	var walls: WallLayer = _main.get_node("WallLayer") as WallLayer
	walls.fog = null  # Every piece made and lit; the count does not depend on the fog.
	add_child(_main)
	await await_idle_frame()
	runner.wait_idle()
	await await_idle_frame()
	var props: int = walls.prop_count()
	var relief: int = walls.piece_count() - props
	assert_int(walls.piece_count()).is_equal(PIECES)
	assert_int(props).is_equal(PROPS)
	assert_int(relief).override_failure_message("relief %d" % relief).is_less_equal(RELIEF_MAX)
	assert_int(props).override_failure_message("props %d" % props).is_less_equal(PROPS_MAX)
