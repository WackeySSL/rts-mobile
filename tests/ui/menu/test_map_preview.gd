extends GdUnitTestSuite
## The map select's picture of the chosen map (plan P666b): built from the scenario's data (the
## terrain in the minimap's colours, each start in its team colour), changing with the map and the
## side, dimmed for a locked map, and in the frame at the six sizes of ADR 0015 section 6.

const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const KESTREL: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const KESTREL_MIRRORED: String = "res://data/scenarios/skirmish_kestrel_flats_mirrored.tres"
const HERON: String = "res://data/scenarios/skirmish_heron_fords.tres"

var _window_size_before: Vector2i
var _menu: Control
var _stack: MenuStack
var _screen: MapSelect
var _progression: Node
var _flow: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	GeneratedMatch.skirmish_enabled = true  # The app default since P698; a test may turn it off.
	_progression = FakeRank.new()
	_flow = FakeFlow.new()


func after_test() -> void:
	GeneratedMatch.skirmish_enabled = true
	UiScale.clear_override()
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
	for node: Node in [_progression, _flow]:
		if is_instance_valid(node):
			node.free()


func test_the_image_comes_from_the_map_data() -> void:
	var scenario: ScenarioDef = load(KESTREL) as ScenarioDef
	var image: Image = MapPreview.build(scenario)
	var size: Vector2i = scenario.map.size_tiles()
	assert_vector(Vector2i(image.get_size())).is_equal(size * MapPreview.PX_PER_CELL)
	# Every cell is the palette's colour of the terrain the map's symbol names (away from a start).
	var by_symbol: Dictionary[String, StringName] = {}
	for def: TerrainDef in scenario.map.terrain.terrains:
		by_symbol[def.symbol] = def.id
	var starts: Dictionary[int, Vector2i] = MapPreview.starts(scenario)
	var reach: int = MapPreview.MARK_RADIUS + MapPreview.OUTLINE
	for y: int in size.y:
		for x: int in size.x:
			if _near_a_start(Vector2i(x, y), starts, reach):
				continue
			var want: Color = TerrainPalette.colour(by_symbol[scenario.map.rows[y][x]])
			(
				assert_object(_centre(image, Vector2i(x, y)))
				. override_failure_message("cell %d,%d" % [x, y])
				. is_equal(want)
			)
	# Two spot checks against the table itself: a sand cell and a grass cell.
	assert_object(_centre(image, Vector2i(51, 2))).is_equal(Color("CDB98F"))
	assert_object(_centre(image, Vector2i(0, 0))).is_equal(Color("5E7D4A"))
	# Both starts are marked in the team colour: Ironward orange, Facet blue.
	assert_array(starts.keys()).contains_exactly([1, 2])
	assert_object(_centre(image, starts[1])).is_equal(Color("#E8681F"))
	assert_object(_centre(image, starts[2])).is_equal(Color("#3F6FE0"))
	# The mark has an ink edge and is wider than one cell.
	var edge: Vector2i = starts[1] + Vector2i(MapPreview.MARK_RADIUS + 1, 0)
	assert_object(_centre(image, edge)).is_equal(MapPreview.INK)
	var inside: Vector2i = starts[1] + Vector2i(MapPreview.MARK_RADIUS, 0)
	assert_object(_centre(image, inside)).is_equal(Color("#E8681F"))
	# Another map is another picture, and the mirrored scenario swaps the two colours.
	var other: Image = MapPreview.build(load(HERON) as ScenarioDef)
	assert_bool(other.get_data() == image.get_data()).is_false()
	var mirrored: Image = MapPreview.build(load(KESTREL_MIRRORED) as ScenarioDef)
	assert_object(_centre(mirrored, starts[1])).is_equal(Color("#3F6FE0"))


## A mission's spawn in a captive site's groups or a hidden objective's group is never a start:
## the enemy's start is then its next spawn, or none (ADR 0056 section 14: no unfound site shows).
func test_a_missions_secret_spawn_is_never_a_start() -> void:
	var Rig: GDScript = load("res://tests/sim/mission/mission_rig.gd")
	var scenario: ScenarioDef = Rig.scenario()
	assert_dict(MapPreview.starts(scenario)).is_equal({1: Vector2i(1, 1), 2: Vector2i(10, 10)})
	var captive: MissionCaptiveDef = MissionCaptiveDef.new()
	captive.guard_group = &"guards"
	scenario.mission.captives = [captive]
	assert_dict(MapPreview.starts(scenario)).is_equal({1: Vector2i(1, 1), 2: Vector2i(13, 13)})
	for objective: MissionObjectiveDef in scenario.mission.objectives:
		objective.starts_hidden = objective.starts_hidden or objective.group == &"target"
	assert_dict(MapPreview.starts(scenario)).is_equal({1: Vector2i(1, 1)})
	captive.guard_group = &""
	captive.holding_group = &"guards"
	assert_dict(MapPreview.starts(scenario)).is_equal({1: Vector2i(1, 1)})
	scenario.mission = null  # A skirmish: every first spawn.
	assert_dict(MapPreview.starts(scenario)).is_equal({1: Vector2i(1, 1), 2: Vector2i(10, 10)})


func test_the_picture_is_kept_per_scenario_file() -> void:
	MapPreview.forget()
	var first: ImageTexture = MapPreview.texture_for(KESTREL)
	assert_object(first).is_not_null()
	assert_object(MapPreview.texture_for(KESTREL)).is_same(first)
	assert_object(MapPreview.texture_for(HERON)).is_not_same(first)
	assert_object(MapPreview.texture_for("res://data/nothing.tres")).is_null()


func test_a_generated_picture_is_kept_per_map_code_and_drawn_from_the_generated_map() -> void:
	MapPreview.forget()
	var spec: MapSpec = GeneratedMatch.default_spec(&"kestrel_flats", 31)
	var first: ImageTexture = MapPreview.texture_for_spec(KESTREL, spec)
	assert_object(first).is_not_null()
	# The same code again (even from a fresh spec object) is the kept texture.
	var again: MapSpec = MapCode.decode(MapCode.encode(spec))
	assert_object(MapPreview.texture_for_spec(KESTREL, again)).is_same(first)
	# Another seed, another code, another picture; the side's template changes the key too.
	var other: MapSpec = GeneratedMatch.default_spec(&"kestrel_flats", 32)
	assert_object(MapPreview.texture_for_spec(KESTREL, other)).is_not_same(first)
	assert_object(MapPreview.texture_for_spec(KESTREL_MIRRORED, spec)).is_not_same(first)
	# The picture is the generated map's, not the fixed one's: the spec's size, and the starts
	# marked where the generator put them.
	var played: ScenarioDef = GeneratedMatch.scenario_for(load(KESTREL) as ScenarioDef, spec)
	var image: Image = first.get_image()
	assert_vector(Vector2i(image.get_size())).is_equal(
		Vector2i(spec.size, spec.size) * MapPreview.PX_PER_CELL
	)
	assert_bool(MapPreview.build(played).get_data() == image.get_data()).is_true()
	assert_object(first).is_not_same(MapPreview.texture_for(KESTREL))


func test_a_refused_or_missing_spec_shows_the_templates_picture() -> void:
	MapPreview.forget()
	var fixed: ImageTexture = MapPreview.texture_for(KESTREL)
	var stale: MapSpec = GeneratedMatch.default_spec(&"kestrel_flats", 31)
	stale.version = MapGen.VERSION + 1
	assert_object(MapPreview.texture_for_spec(KESTREL, stale)).is_same(fixed)
	var unknown: MapSpec = MapSpec.make(MapGen.VERSION, 31, &"no_such_type", 56)
	assert_object(MapPreview.texture_for_spec(KESTREL, unknown)).is_same(fixed)
	assert_object(MapPreview.texture_for_spec(KESTREL, null)).is_same(fixed)
	assert_object(MapPreview.texture_for_spec("res://data/nothing.tres", stale)).is_null()


func test_the_generated_pictures_kept_are_bounded() -> void:
	MapPreview.forget()
	var first: ImageTexture = MapPreview.texture_for_spec(
		KESTREL, GeneratedMatch.default_spec(&"kestrel_flats", 1)
	)
	for index: int in MapPreview.SPEC_KEPT_MAX:
		MapPreview.texture_for_spec(
			KESTREL, GeneratedMatch.default_spec(&"kestrel_flats", 100 + index)
		)
	assert_int(MapPreview._spec_keys.size()).is_equal(MapPreview.SPEC_KEPT_MAX)
	(
		assert_object(
			MapPreview.texture_for_spec(KESTREL, GeneratedMatch.default_spec(&"kestrel_flats", 1))
		)
		. is_not_same(first)
	)


func test_the_preview_follows_the_map_and_the_side() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	assert_object(_screen._preview.texture).is_same(
		MapPreview.texture_for_spec(KESTREL, _screen.map_spec())
	)
	assert_bool(_screen._preview_dim.visible).is_false()
	_progression.rank_now = 99
	_screen._refresh()
	_pick(&"map_2", _screen.side)
	assert_object(_screen._preview.texture).is_same(
		MapPreview.texture_for_spec(HERON, _screen.map_spec())
	)
	_pick(&"kestrel_flats", _screen.side)
	_pick(_screen.map_id, &"renew")
	assert_object(_screen._preview.texture).is_same(
		MapPreview.texture_for_spec(KESTREL_MIRRORED, _screen.map_spec())
	)


func test_a_locked_map_still_shows_its_picture_dimmed_with_its_lock() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	assert_bool(_screen.is_open(&"map", &"map_2")).is_false()
	_screen.map_id = &"map_2"
	_screen._refresh()
	assert_object(_screen._preview.texture).is_same(
		MapPreview.texture_for_spec(HERON, _screen.map_spec())
	)
	assert_bool(_screen._preview_dim.visible).is_true()
	assert_str(_screen._preview_dim.theme_type_variation).is_equal("MenuMapPreviewDim")
	assert_bool(_screen._steppers[&"map"].is_locked()).is_true()
	assert_str(_screen._steppers[&"map"].note_label.text).is_equal("RANK 2")


func test_the_preview_fits_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		var slot: Control = _screen.find_child("MapPreviewSlot", true, false) as Control
		var rect: Rect2 = slot.get_global_rect()
		var window: Rect2 = Rect2(Vector2.ZERO, Vector2(size))
		assert_float(rect.position.x).override_failure_message(label).is_greater_equal(0.0)
		assert_float(rect.end.x).override_failure_message(label).is_less_equal(window.end.x)
		assert_float(rect.size.y).override_failure_message(label).is_greater(UiScale.dp(60.0))
		# The picture stands left of the steppers where the room holds two panes, else above them.
		var rows: Rect2 = _screen._rows.get_global_rect()
		if _screen._two:
			assert_float(rect.end.x).override_failure_message(label).is_less_equal(rows.position.x)
		else:
			assert_float(rect.end.y).override_failure_message(label).is_less_equal(rows.position.y)
		# The cap of the layout: two panes keep PREVIEW_MAX_DP, one column STACKED_MAX_DP (180a).
		var cap: float = MapSelect.PREVIEW_MAX_DP if _screen._two else MapSelect.STACKED_MAX_DP
		assert_float(rect.size.y).override_failure_message(label).is_less_equal(
			UiScale.dp(cap) + UiScale.dp(16.0)
		)
		assert_int(slot.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
		_close()


func _pick(map: StringName, side: StringName) -> void:
	_screen.map_id = map
	_screen.side = side
	_screen._refresh()


func _centre(image: Image, cell: Vector2i) -> Color:
	var half: int = MapPreview.PX_PER_CELL / 2
	return image.get_pixel(
		cell.x * MapPreview.PX_PER_CELL + half, cell.y * MapPreview.PX_PER_CELL + half
	)


func _near_a_start(cell: Vector2i, starts: Dictionary[int, Vector2i], reach: int) -> bool:
	for start: Vector2i in starts.values():
		if absi(cell.x - start.x) <= reach and absi(cell.y - start.y) <= reach:
			return true
	return false


func _open(profile: UiMetrics) -> void:
	assert_object(profile).is_not_null()
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_screen = MapSelect.new()
	_screen.progression = _progression
	_screen.flow = _flow
	_screen.catalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	_stack.push(_screen)
	for _frame: int in range(3):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	assert_bool(false).override_failure_message("no profile for %s" % size).is_true()
	return null


func test_start_carries_the_generated_map_of_the_chosen_landscape() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	_screen._start.pressed.emit()
	await await_idle_frame()
	var setup: MatchSetup = _flow.started[0]
	var preset: MapGenPresetDef = load("res://data/mapgen/kestrel_flats.tres") as MapGenPresetDef
	assert_object(setup.map_spec).is_not_null()
	assert_str(String(setup.map_spec.type)).is_equal("kestrel_flats")
	assert_int(setup.map_spec.size).is_equal(preset.sizes[1])  # The middle size, 56, from data.
	assert_int(setup.map_spec.version).is_equal(MapGen.VERSION)
	assert_int(setup.map_spec.map_seed).is_between(0, MapCode.SEED_MAX)
	# The spec START sends is the one the picture shows, and the template is the side's file.
	assert_bool(GeneratedMatch.same_spec(setup.map_spec, _screen.map_spec())).is_true()
	assert_str(setup.scenario_path).is_equal("res://data/scenarios/skirmish_kestrel_flats.tres")
	assert_int(MatchSetup.from_dict(setup.to_dict()).map_spec.map_seed).is_equal(
		setup.map_spec.map_seed
	)


func test_each_opening_draws_a_fresh_map_seed_from_the_flows_source() -> void:
	var seeds: Array[int] = [5, 0xFFFFFFFF]
	_flow.seed_source = func() -> int: return seeds.pop_front()
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	assert_int(_screen.map_spec().map_seed).is_equal(5)
	_close()
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	assert_int(_screen.map_spec().map_seed).is_equal(MapCode.SEED_MAX)  # Masked into range.
	_pick(_screen.map_id, &"renew")
	assert_int(_screen.map_spec().map_seed).is_equal(MapCode.SEED_MAX)  # A pick keeps the map.


func test_a_choice_with_no_preset_starts_the_fixed_scenario() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	_screen.map_id = &"no_such_landscape"
	_screen._refresh()
	assert_object(_screen.map_spec()).is_null()
	_screen.map_id = &"kestrel_flats"
	_screen._refresh()
	assert_object(_screen.map_spec()).is_not_null()


func test_with_generated_skirmishes_off_start_and_preview_are_todays() -> void:
	GeneratedMatch.skirmish_enabled = false
	var drawn: Array[int] = [0]
	_flow.seed_source = func() -> int:
		drawn[0] += 1
		return 7
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	assert_int(drawn[0]).is_equal(0)  # No map seed is drawn.
	assert_object(_screen.map_spec()).is_null()
	assert_object(_screen._preview.texture).is_same(MapPreview.texture_for(KESTREL))
	_screen._start.pressed.emit()
	await await_idle_frame()
	var setup: MatchSetup = _flow.started[0]
	assert_object(setup.map_spec).is_null()
	assert_str(setup.scenario_path).is_equal("res://data/scenarios/skirmish_kestrel_flats.tres")
