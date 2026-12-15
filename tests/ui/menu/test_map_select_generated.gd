extends GdUnitTestSuite
## P698: players get the generated maps. The Skirmish screen plays a generated map by default (the
## three fixed maps left the catalog's skirmish; their files stay as templates); under the picture
## stand the map code and NEW MAP; the MAP picker holds the SIZE row (SMALL, MEDIUM, LARGE), whose
## choice the summary names; a template that makes no map falls back to its own map; the tutorial's
## first skirmish is a generated map too.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const PlayLevelStub: GDScript = preload("res://tests/ui/menu/support/play_level_stub.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const KESTREL: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const BAD_TEMPLATE: String = "user://p698_no_map_template.tres"
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _menu: Control
var _stack: MenuStack
var _screen: MapSelect
var _progression: Node
var _flow: Node
var _seeds: Array[int] = []


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before
	if FileAccess.file_exists(BAD_TEMPLATE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BAD_TEMPLATE))


func before_test() -> void:
	_progression = FakeRank.new()
	_flow = FakeFlow.new()
	_seeds = [31, 7, 12]
	_flow.seed_source = func() -> int: return _seeds.pop_front() if not _seeds.is_empty() else 99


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


func test_generated_maps_are_the_default_and_the_code_names_the_map_start_plays() -> void:
	assert_bool(GeneratedMatch.skirmish_enabled).is_true()
	await _open(UiProfiles.all()[&"desktop"])
	var spec: MapSpec = _screen.map_spec()
	assert_object(spec).is_not_null()
	assert_int(spec.map_seed).is_equal(31)
	assert_int(spec.size).is_equal(56)  # MEDIUM, the preset's middle size.
	assert_bool(_screen._code_row.visible).is_true()
	assert_str(_screen._code.text).is_equal(MapCode.encode(spec))
	assert_bool(GeneratedMatch.same_spec(MapCode.decode(_screen._code.text), spec)).is_true()
	assert_str(_screen._new_map.text).is_equal("NEW MAP")
	_screen._start.pressed.emit()
	await await_idle_frame()
	assert_bool(GeneratedMatch.same_spec((_flow.started[0] as MatchSetup).map_spec, spec)).is_true()
	_flow.release.emit()


func test_new_map_draws_a_fresh_seed_and_start_plays_it() -> void:
	await _open(UiProfiles.all()[&"desktop"])
	var before_code: String = _screen._code.text
	var before_picture: Texture2D = _screen._preview.texture
	_screen._new_map.pressed.emit()
	assert_int(_screen.map_spec().map_seed).is_equal(7)
	assert_str(_screen._code.text).is_not_equal(before_code)
	assert_str(_screen._code.text).is_equal(MapCode.encode(_screen.map_spec()))
	assert_object(_screen._preview.texture).is_not_same(before_picture)
	# A side or level change keeps the map; another landscape keeps the seed.
	_screen._steppers[&"level"].prev.pressed.emit()
	assert_int(_screen.map_spec().map_seed).is_equal(7)
	_screen._start.pressed.emit()
	await await_idle_frame()
	var setup: MatchSetup = _flow.started[0]
	assert_int(setup.map_spec.map_seed).is_equal(7)
	assert_bool(GeneratedMatch.same_spec(setup.map_spec, _screen.map_spec())).is_true()
	# While the match starts NEW MAP does nothing.
	_screen._new_map.pressed.emit()
	assert_int(_screen.map_spec().map_seed).is_equal(7)
	assert_bool(_screen._new_map.disabled).is_true()
	_flow.release.emit()


func test_the_map_picker_holds_the_size_row_and_a_size_follows_everywhere() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"])
	var picker: SkirmishPicker = await _tap_value(&"map")
	# SMALL, MEDIUM and LARGE in that order, from the data (Michael, 2026-12-15: SMALL is back);
	# MEDIUM is the one ticked at first (the catalog's default_size).
	assert_array(picker.choice_buttons.keys()).is_equal(MapSelect.SIZES_IDS)
	assert_str(picker.choice_buttons[&"medium"].text).is_equal("✓ MEDIUM")
	assert_str(picker.choice_buttons[&"small"].text).is_equal("SMALL")
	assert_str(picker.choice_buttons[&"large"].text).is_equal("LARGE")
	assert_str(picker.choice_buttons[&"medium"].theme_type_variation).is_equal("MenuItemOn")
	var picture: Texture2D = picker._arts[&"kestrel_flats"].texture
	picker.choice_buttons[&"large"].pressed.emit()
	await _settle()
	# The picker stays; LARGE is marked; the tiles show the large maps.
	assert_object(_stack.current()).is_same(picker)
	assert_str(picker.choice_buttons[&"large"].text).is_equal("✓ LARGE")
	assert_str(picker.choice_buttons[&"medium"].text).is_equal("MEDIUM")
	assert_object(picker._arts[&"kestrel_flats"].texture).is_not_same(picture)
	assert_int(_screen.map_spec().size).is_equal(64)
	assert_str(_screen._summary.text).is_equal(
		"IRONWARD\u00a0· OPEN PLAINS\u00a0· LARGE\u00a0· NORMAL"
	)
	picker.choice_buttons[&"small"].pressed.emit()
	assert_int(_screen.map_spec().size).is_equal(48)
	assert_str(picker.choice_buttons[&"small"].text).is_equal("✓ SMALL")
	picker.choice_buttons[&"medium"].pressed.emit()
	assert_int(_screen.map_spec().size).is_equal(56)
	assert_int(_screen.map_spec().map_seed).is_equal(31)  # The size keeps the seed.
	# Every size button is a full touch target inside the safe area.
	var safe: Rect2 = UiScale.safe_rect_base().grow(TOLERANCE_PX)
	for button: Button in picker.choice_buttons.values():
		var rect: Rect2 = button.get_global_rect()
		assert_float(rect.size.y).is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
		assert_bool(safe.encloses(rect)).is_true()
	# The other pickers have no size row.
	_stack.pop()
	await _settle()
	for key: StringName in [&"side", &"level"]:
		var other: SkirmishPicker = await _tap_value(key)
		assert_bool(other.choice_buttons.is_empty()).is_true()
		_stack.pop()
		await _settle()


func test_the_offered_sizes_and_the_first_one_come_from_the_catalog_data() -> void:
	var shipped: MapCatalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	assert_array(shipped.size_ids).is_equal(MapSelect.SIZES_IDS)  # SMALL is back (2026-12-15).
	assert_str(String(shipped.default_size)).is_equal("medium")
	# The data decides: a catalog's list (an unknown id left out) and its default lead.
	var catalog: MapCatalog = shipped.duplicate() as MapCatalog
	catalog.size_ids = [&"small", &"medium", &"large", &"huge"]
	catalog.default_size = &"large"
	await _open(UiProfiles.all()[&"desktop"], catalog)
	assert_array(_screen.offered_sizes()).is_equal(MapSelect.SIZES_IDS)  # An unknown id is left out.
	assert_str(String(_screen.map_size)).is_equal("large")
	assert_int(_screen.map_spec().size).is_equal(64)
	var picker: SkirmishPicker = await _tap_value(&"map")
	assert_array(picker.choice_buttons.keys()).is_equal(MapSelect.SIZES_IDS)
	picker.choice_buttons[&"small"].pressed.emit()
	assert_int(_screen.map_spec().size).is_equal(48)


func test_the_size_words_come_from_the_presets_sizes() -> void:
	for id: StringName in [&"kestrel_flats", &"map_2", &"map_3"]:
		var preset: MapGenPresetDef = GeneratedMatch.preset_of(id)
		for index: int in MapSelect.SIZES_IDS.size():
			assert_int(MapSelect.tiles_of(id, MapSelect.SIZES_IDS[index])).is_equal(
				preset.sizes[index]
			)
	assert_int(MapSelect.tiles_of(&"no_such_landscape", &"small")).is_equal(0)


func test_a_template_that_makes_no_map_plays_its_own_map_and_new_map_stays() -> void:
	var template: ScenarioDef = (load(KESTREL) as ScenarioDef).duplicate() as ScenarioDef
	template.local_player = 3  # No third start: `GeneratedMatch.scenario_for` refuses it.
	assert_int(ResourceSaver.save(template, BAD_TEMPLATE)).is_equal(OK)
	var catalog: MapCatalog = MapCatalog.new()
	var row: Dictionary = {
		MapCatalog.KEY_PATH: BAD_TEMPLATE,
		MapCatalog.KEY_PLAYER: &"fossil",
		MapCatalog.KEY_OPPONENT: &"renew",
	}
	(
		catalog
		. entries
		. append(
			{
				MapCatalog.KEY_ID: &"kestrel_flats",
				MapCatalog.KEY_TITLE: "Open Plains",
				MapCatalog.KEY_SCENARIOS: [row],
			}
		)
	)
	assert_object(MapSelect.usable_spec(catalog, &"kestrel_flats", &"fossil", 31)).is_null()
	await _open(UiProfiles.all()[&"desktop"], catalog)
	assert_object(_screen.map_spec()).is_null()
	# The code hides; NEW MAP stays, so the player can draw the next seed (lead review, item 4).
	assert_bool(_screen._code_row.visible).is_false()
	assert_bool(_screen._new_map.is_visible_in_tree()).is_true()
	_screen._new_map.pressed.emit()
	assert_int(_screen.map_seed()).is_equal(7)
	assert_object(_screen.map_spec()).is_null()
	assert_str(_screen._summary.text).is_equal("IRONWARD\u00a0· OPEN PLAINS\u00a0· NORMAL")
	var setup: MatchSetup = _screen.build_setup()
	assert_object(setup.map_spec).is_null()
	assert_str(setup.scenario_path).is_equal(BAD_TEMPLATE)


## Lead review item 3: a refused seed at one size moves only that size's map; the player's seed
## stays, so going back shows the map it showed before. The refusal is planted in the picture's
## cache, the check the screen asks (`MapPreview.makes_map`).
func test_a_refused_seed_at_one_size_leaves_the_others_on_the_players_seed() -> void:
	MapPreview.forget()
	await _open(UiProfiles.all()[&"desktop"])
	assert_int(_screen.map_spec().map_seed).is_equal(31)
	var large: MapSpec = MapGen.spec_for(31, &"kestrel_flats", 64)
	MapPreview._refused["%s@%s" % [MapCode.encode(large), KESTREL]] = true
	_screen.map_size = &"large"
	_screen._refresh()
	assert_int(_screen.map_spec().size).is_equal(64)
	assert_int(_screen.map_spec().map_seed).is_equal(32)  # 31 is refused at LARGE.
	assert_int(_screen.map_seed()).is_equal(32)
	assert_str(_screen._code.text).is_equal(MapCode.encode(_screen.map_spec()))
	_screen.map_size = &"medium"
	_screen._refresh()
	assert_int(_screen.map_spec().map_seed).is_equal(31)  # Back on the player's seed.
	MapPreview.forget()


func test_with_generated_maps_off_there_is_no_code_row() -> void:
	GeneratedMatch.skirmish_enabled = false
	await _open(UiProfiles.all()[&"desktop"])
	assert_object(_screen.map_spec()).is_null()
	assert_bool(_screen._code_row.visible).is_false()
	assert_bool(_screen._new_map_row.visible).is_false()


func test_the_tutorials_first_skirmish_is_a_generated_map() -> void:
	var setup: MatchSetup = TutorialStart.first_match_setup(31)
	assert_object(setup).is_not_null()
	assert_object(setup.map_spec).is_not_null()
	assert_str(String(setup.map_spec.type)).is_equal("kestrel_flats")
	assert_int(setup.map_spec.map_seed).is_equal(31)


func test_new_map_and_the_code_fit_at_the_six_sizes_and_the_floors() -> void:
	var profiles: Array[UiMetrics] = []
	var names: Array[StringName] = []
	for group: Dictionary[StringName, UiMetrics] in [
		UiProfiles.all(), UiProfiles.portrait(), UiProfiles.smallest_phone()
	]:
		for profile_name: StringName in group:
			profiles.append(group[profile_name])
			names.append(profile_name)
	for index: int in profiles.size():
		var profile: UiMetrics = profiles[index]
		await _open(profile)
		var label: String = str(profile.window_size)
		var safe: Rect2 = UiScale.safe_rect_base().grow(TOLERANCE_PX)
		var bar: VScrollBar = _screen.scroll.get_v_scroll_bar()
		assert_float(bar.max_value - bar.page).override_failure_message(label).is_less_equal(
			TOLERANCE_PX
		)
		var button: Rect2 = _screen._new_map.get_global_rect()
		assert_float(button.size.y).override_failure_message(label).is_greater_equal(
			UiScale.dp(48.0) - TOLERANCE_PX
		)
		assert_bool(safe.encloses(button)).override_failure_message(label).is_true()
		# P698c: NEW MAP stands right under the MAP row, exactly as wide as its value plate.
		var plate: Rect2 = _screen._steppers[&"map"].value.get_global_rect()
		assert_float(button.position.x).override_failure_message(label).is_equal_approx(
			plate.position.x, 1.0
		)
		assert_float(button.size.x).override_failure_message(label).is_equal_approx(
			plate.size.x, 1.0
		)
		assert_float(button.position.y).override_failure_message(label).is_greater(plate.end.y)
		var level: Rect2 = _screen._steppers[&"level"].get_global_rect()
		assert_float(button.end.y).override_failure_message(label).is_less(level.position.y)
		var code: Label = _screen._code
		var font: Font = code.get_theme_font("font")
		var full: float = (
			font
			. get_string_size(
				code.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, code.get_theme_font_size("font_size")
			)
			. x
		)
		# The whole code is shown, never trimmed, and it stands under the picture.
		assert_float(code.size.x).override_failure_message(label).is_greater_equal(full - 1.0)
		(
			assert_float(code.get_global_rect().position.y)
			. override_failure_message(label)
			. is_greater_equal(_screen._slot.get_global_rect().end.y - TOLERANCE_PX)
		)
		(
			assert_float(_screen._preview.custom_minimum_size.y)
			. override_failure_message(label)
			. is_greater_equal(UiScale.dp(MapSelect.PREVIEW_MIN_DP) - TOLERANCE_PX)
		)
		# Plan row 180a (Michael's (b)): one column has no summary line; the size stands by the code.
		assert_bool(_screen._summary.visible).override_failure_message(label).is_equal(_screen._two)
		var size_word: String = MapSelectText.ENGLISH[MapSelect.SIZE_TEXT[_screen.map_size]]
		(
			assert_bool(code.text.ends_with("\u00a0· " + size_word))
			. override_failure_message("%s: %s" % [label, code.text])
			. is_equal(not _screen._two)
		)
		_close()
		UiScale.clear_override()


## P698c (Michael, 2026-12-15, choice C): the credits offer gives way only where the page is too
## short for the NEW MAP plate and the offer together; where it fits it stays. Either way nothing
## scrolls, NEW MAP is a full target inside the safe area, and the offer never overlaps a row.
## P698c A+C (Michael, 2026-12-15): where the offer fits only with tight right-column gaps, the
## gaps close (A, `_tight`); where even that is not enough the offer gives way (C). Measured: A
## saves every profile here but web_phone_small, which gives way (C). There the rows alone were
## 2 px over their room at 12 dp (row 175), so its gaps close as well, and nothing scrolls.
func test_the_credits_offer_gives_way_only_where_the_plate_and_it_do_not_fit() -> void:
	# Profile: [tight gaps, offer gives way].
	var outcome: Dictionary[StringName, Array] = {
		&"smallest": [true, false],
		&"smallest_cut": [true, false],
		&"smallest_cut_portrait": [false, false],  # 180a: one column has no summary line.
		&"smallest_portrait": [false, false],
		&"notch_design": [true, false],
		&"notch_design_portrait": [false, false],
		&"web_phone": [true, false],
		&"web_phone_small": [true, true],
		&"desktop": [false, false],
		&"desktop_portrait": [false, false],
		&"android_6in": [false, false],
		&"android_6in_portrait": [false, false],
	}
	for profile_name: StringName in outcome:
		await _open(UiProfiles.by_name(profile_name))
		var label: String = String(profile_name)
		var offer: StartCreditsOffer = _screen.offer
		var gives_way: bool = outcome[profile_name][1]
		assert_array([_screen._tight, offer.no_room]).override_failure_message(label).is_equal(
			outcome[profile_name]
		)
		var want_gap: int = roundi(
			UiScale.dp(MapSelect.TIGHT_GAP_DP if _screen._tight else MapSelect.GAP_DP)
		)
		assert_int(_screen._rows.get_theme_constant("separation")).is_equal(want_gap)
		assert_bool(offer.is_visible_in_tree()).override_failure_message(label).is_equal(
			not gives_way
		)
		for key: StringName in _screen._steppers:
			var row: MenuStepper = _screen._steppers[key]
			for button: Button in [row.prev, row.next, row.value]:
				assert_float(button.size.y).override_failure_message(label).is_greater_equal(
					UiScale.dp(48.0) - TOLERANCE_PX
				)
		assert_float(_screen._new_map.size.y).is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
		var bar: VScrollBar = _screen.scroll.get_v_scroll_bar()
		assert_float(bar.max_value - bar.page).override_failure_message(label).is_less_equal(
			TOLERANCE_PX
		)
		var plate: Rect2 = _screen._new_map.get_global_rect()
		assert_bool(UiScale.safe_rect_base().grow(TOLERANCE_PX).encloses(plate)).is_true()
		if offer.is_visible_in_tree():
			var level: Rect2 = _screen._steppers[&"level"].get_global_rect()
			var slot: Rect2 = _screen._offer_slot.get_global_rect()
			assert_float(slot.position.y).override_failure_message(label).is_greater_equal(
				level.end.y - TOLERANCE_PX
			)
		_close()
		UiScale.clear_override()


## Lens 2 of #1189: the give-way and the tight gaps are a function of the screen alone. Over every
## side, map, size and level, `no_room`, the gaps and the rects of the rows, NEW MAP, the offer's
## slot and START stay put, so no choice can slide the offer under the finger that made it.
func test_no_choice_moves_the_offer_or_the_rows() -> void:
	for profile_name: StringName in [
		&"smallest_cut_portrait",
		&"smallest_portrait",
		&"notch_design_portrait",
		&"smallest_cut",
		&"notch_design",
		&"web_phone",
		&"web_phone_small",
	]:
		await _open(UiProfiles.by_name(profile_name))
		var first: Array = []
		for side_id: StringName in MapSelect.SIDES:
			for map: StringName in _screen.catalog.map_ids():
				for size_id: StringName in _screen.catalog.size_ids:
					for level_id: StringName in MapSelect.LEVELS:
						_screen.side = side_id
						_screen.map_id = map
						_screen.map_size = size_id
						_screen.level = level_id
						_screen._refresh()
						await _settle()
						var now: Array = _layout()
						if first.is_empty():
							first = now
						var label: String = (
							"%s %s %s %s %s" % [profile_name, side_id, map, size_id, level_id]
						)
						assert_array(now).override_failure_message(label).is_equal(first)
		_close()
		UiScale.clear_override()


func _layout() -> Array:
	var rects: Array = [_screen.offer.no_room, _screen._offer_slot.visible, _screen._tight]
	rects.append(_screen._rows.get_theme_constant("separation"))
	for key: StringName in _screen._steppers:
		rects.append(_screen._steppers[key].get_global_rect())
	for item: Control in [_screen._new_map, _screen._offer_slot, _screen._start]:
		rects.append(item.get_global_rect())
	return rects


## Row 175: the small phone browser (800x304 CSS px at 3x) fits without a scroll both ways: held
## sideways its rows close to the tight gaps and the offer gives way; upright (its transpose, not a
## named profile) everything fits at the page's gaps, the offer kept.
func test_the_small_phone_browser_fits_both_ways() -> void:
	var sideways: UiMetrics = UiProfiles.all()[&"web_phone_small"]
	var upright: UiMetrics = UiMetrics.create(
		"Web",
		288,
		3.0,
		912.0 / 720.0,
		Vector2i(sideways.window_size.y, sideways.window_size.x),
		Rect2i()
	)
	for case: Array in [[sideways, true, true], [upright, false, false]]:
		await _open(case[0] as UiMetrics)
		var label: String = str((case[0] as UiMetrics).window_size)
		var bar: VScrollBar = _screen.scroll.get_v_scroll_bar()
		assert_float(bar.max_value - bar.page).override_failure_message(label).is_less_equal(
			TOLERANCE_PX
		)
		(
			assert_array([_screen._tight, _screen.offer.no_room])
			. override_failure_message(label)
			. is_equal([case[1], case[2]])
		)
		(
			assert_bool(
				UiScale.safe_rect_base().grow(TOLERANCE_PX).encloses(
					_screen._start.get_global_rect()
				)
			)
			. override_failure_message(label)
			. is_true()
		)
		_close()
		UiScale.clear_override()


func _open(profile: UiMetrics, catalog: MapCatalog = null) -> void:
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
	_screen.catalog = catalog if catalog != null else load(MapCatalog.DEFAULT_PATH) as MapCatalog
	_stack.push(PlayLevelStub.new())
	_stack.push(_screen)
	await _settle()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _tap_value(key: StringName) -> SkirmishPicker:
	_screen._steppers[key].value.pressed.emit()
	await _settle()
	return _stack.current() as SkirmishPicker


func _settle() -> void:
	for _frame: int in range(4):
		await await_idle_frame()
