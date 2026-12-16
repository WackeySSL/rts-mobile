extends GdUnitTestSuite
## The guard's own checks (plan 2026-12-07-no-scroll-menus, section 3; row NS4): the case table is
## well formed, the one allowed scroll is pinned, the three screen-list scans find every screen (a
## global class under game/ that reaches MenuScreen or ModalFrame, a route of MenuRoutesDefaults, a
## CanvasLayer screen) and bite when one has no case, and the measuring finds each kind of overflow
## on fixtures. The screens themselves are `test_menu_fits_one_screen.gd` and
## `tests/ui/test_modal_fits_one_screen.gd`.

const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const SETTLE_FRAMES: int = 2

var _window_size_before: Vector2i


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func after_test() -> void:
	UiStateGuard.restore(get_window(), _window_size_before)


# ---- The tables and the ratchet. ----


func test_the_table_is_well_formed() -> void:
	var seen: Array[StringName] = []
	var global_names: Array[StringName] = []
	for row: Dictionary in ProjectSettings.get_global_class_list():
		global_names.append(StringName(row["class"]))
	for row: Dictionary in Cases.CASES:
		var id: StringName = row["id"]
		assert_bool(seen.has(id)).override_failure_message("duplicate case " + id).is_false()
		seen.append(id)
		assert_array([Cases.MENU, Cases.MODAL, Cases.LAYER]).contains([row["kind"]])
		assert_array(row["classes"]).override_failure_message(id + " has no class").is_not_empty()
		for covered: StringName in row["classes"]:
			(
				assert_array(global_names)
				. override_failure_message("%s names %s, which is no global class" % [id, covered])
				. contains([covered])
			)
	for stale: StringName in Cases.STILL_SCROLLS:
		assert_array(seen).override_failure_message("STILL_SCROLLS names " + stale).contains(
			[stale]
		)
	for stale: StringName in Cases.ALLOWED_SCROLL:
		assert_array(seen).override_failure_message("ALLOWED_SCROLL names " + stale).contains(
			[stale]
		)


## Michael's exception 5b: only the licence texts may scroll, and an allowed case is never also
## on the ratchet (NS18 moves `licence_text` from one to the other, never off the guard).
func test_the_allowed_scroll_holds_at_most_the_licence_text() -> void:
	assert_int(Cases.ALLOWED_SCROLL.size()).is_less_equal(1)
	for key: StringName in Cases.ALLOWED_SCROLL:
		assert_array(Cases.ALLOWED_KEYS).contains([key])
		assert_bool(Cases.STILL_SCROLLS.has(key)).override_failure_message(key).is_false()
	assert_array(Cases.ALLOWED_KEYS).is_equal([&"licence_text"])


## NS23: every screen row has removed its entries, so the ratchet is pinned empty. A new entry fails
## here: a menu that scrolls again is fixed, never listed (the licence texts are ALLOWED_SCROLL).
func test_no_menu_is_left_on_the_scroll_ratchet() -> void:
	assert_dict(Cases.STILL_SCROLLS).is_empty()


# ---- The screen-list scans. ----


func test_every_menu_screen_class_has_a_case() -> void:
	var missing: Array[String] = Cases.uncovered_classes(
		ProjectSettings.get_global_class_list(), Cases.CASES
	)
	(
		assert_array(missing)
		. override_failure_message(
			"a MenuScreen or ModalFrame without a case in menu_fit_cases.gd:\n" + "\n".join(missing)
		)
		. is_empty()
	)


func test_every_route_of_the_defaults_has_a_case_and_opens_the_class_the_case_names() -> void:
	var routes: MenuRoutes = MenuRoutes.new()  # A fresh table, never a copy of the shared one.
	MenuRoutesDefaults.register(routes)
	var ids: Array[StringName] = []
	for route: StringName in routes._factories.keys():
		ids.append(route)
	assert_array(ids).is_not_empty()
	var missing: Array[String] = Cases.uncovered_routes(ids, Cases.CASES)
	(
		assert_array(missing)
		. override_failure_message(
			"a route of MenuRoutesDefaults without a case: " + ", ".join(missing)
		)
		. is_empty()
	)
	for route: StringName in ids:
		var made: MenuScreen = routes.make(route)
		var script: Script = made.get_script() as Script
		var opened: StringName = script.get_global_name()
		made.free()
		var named: bool = false
		for row: Dictionary in Cases.CASES:
			if row["routes"].has(route) and row["classes"].has(opened):
				named = true
		(
			assert_bool(named)
			. override_failure_message(
				"route %s opens %s, which no case that lists the route names" % [route, opened]
			)
			. is_true()
		)


func test_every_canvas_layer_screen_is_listed_and_has_a_case() -> void:
	var sources: Dictionary[String, String] = {}
	for dir: String in Cases.LAYER_DIRS:
		for path: String in FileScan.list_files(dir, ".gd"):
			sources[path] = "\n".join(FileScan.code_lines(FileAccess.get_file_as_string(path)))
	var unlisted: Array[String] = Cases.unlisted_layers(sources, Cases.OTHER_SCREENS)
	(
		assert_array(unlisted)
		. override_failure_message(
			"a CanvasLayer screen missing from OTHER_SCREENS: " + ", ".join(unlisted)
		)
		. is_empty()
	)
	for screen_class: StringName in Cases.OTHER_SCREENS:
		var path: String = Cases.OTHER_SCREENS[screen_class]
		assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()
		var cased: bool = false
		for row: Dictionary in Cases.CASES:
			cased = cased or row["classes"].has(screen_class)
		assert_bool(cased).override_failure_message(screen_class + " has no case").is_true()


func test_every_exempt_path_exists() -> void:
	for path: String in Cases.EXEMPT:
		var found: bool = FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)
		assert_bool(found).override_failure_message("exempt path gone: " + path).is_true()
		assert_str(Cases.EXEMPT[path]).is_not_empty()


## The scans bite: a MenuScreen (or a class below one) that no case covers is named, a covered one
## and a developer-only one are not, an unknown route and an unlisted CanvasLayer are named.
func test_the_scans_name_a_screen_that_has_no_case() -> void:
	var fixture: Array[Dictionary] = [
		{"class": &"ZzFixtureScreen", "base": &"MenuScreen", "path": "res://game/ui/menu/Zz.gd"},
		{"class": &"ZzFixtureBelow", "base": &"ZzFixtureScreen", "path": "res://game/ui/Zz2.gd"},
		{"class": &"ZzFixtureModal", "base": &"ModalFrame", "path": "res://game/ui/Zz3.gd"},
		{"class": &"ZzFixtureDev", "base": &"MenuScreen", "path": "res://game/ui/dev_menu.gd"},
		{"class": &"ZzFixtureTool", "base": &"MenuScreen", "path": "res://tools/zz/Zz.gd"},
		{"class": &"ZzFixtureNode", "base": &"Node", "path": "res://game/ui/Zz4.gd"},
		{"class": &"MenuScreen", "base": &"Control", "path": "res://game/ui/menu/MenuScreen.gd"},
		{"class": &"MainMenu", "base": &"MenuScreen", "path": "res://game/ui/menu/MainMenu.gd"},
	]
	(
		assert_array(Cases.uncovered_classes(fixture, Cases.CASES))
		. is_equal(
			[
				"ZzFixtureScreen (res://game/ui/menu/Zz.gd)",
				"ZzFixtureBelow (res://game/ui/Zz2.gd)",
				"ZzFixtureModal (res://game/ui/Zz3.gd)",
			]
		)
	)
	var routes: Array[StringName] = [&"zz_route", &"rank"]
	assert_array(Cases.uncovered_routes(routes, Cases.CASES)).is_equal(["zz_route"])
	var sources: Dictionary[String, String] = {
		"res://game/ads/Zz.gd": "class_name Zz\nextends CanvasLayer\n",
		"res://game/ads/Zz2.gd": "extends Node\n# extends CanvasLayer\n",
		"res://game/ads/FakeConsentForm.gd": "extends CanvasLayer\n",
	}
	assert_array(Cases.unlisted_layers(sources, Cases.OTHER_SCREENS)).is_equal(
		["res://game/ads/Zz.gd"]
	)


# ---- The measuring, on fixtures. ----


## Each kind of overflow is found, and a screen that fits has none.
func test_find_names_each_kind_of_overflow_and_leaves_a_fitting_screen_alone() -> void:
	var profile: UiMetrics = Cases.walk_profiles()[&"smallest"]
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	var host: Control = auto_free(Control.new())
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var fits: Button = Button.new()
	fits.text = "OK"
	fits.custom_minimum_size = UiScale.dp_vec(100.0, 48.0)
	fits.position = UiScale.dp_vec(20.0, 20.0)
	host.add_child(fits)
	await Cases.frames(SETTLE_FRAMES)
	assert_array(Cases.find(host)).is_empty()
	var small: Button = Button.new()
	small.size = UiScale.dp_vec(20.0, 20.0)
	small.position = UiScale.dp_vec(20.0, 100.0)
	host.add_child(small)
	var outside: Label = Label.new()
	outside.text = "off"
	outside.position = Vector2(-50.0, 0.0)
	host.add_child(outside)
	var cut: Label = Label.new()
	cut.text = "A WORD THAT IS CUT SHORT BY ITS BOX"
	cut.clip_text = true
	cut.custom_minimum_size.x = 30.0
	cut.size = Vector2(30.0, 30.0)
	cut.position = UiScale.dp_vec(300.0, 20.0)
	host.add_child(cut)
	var trimmed: Label = Label.new()
	trimmed.text = cut.text
	trimmed.clip_text = true
	trimmed.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	trimmed.size = Vector2(30.0, 30.0)
	trimmed.position = UiScale.dp_vec(300.0, 100.0)
	host.add_child(trimmed)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size = UiScale.dp_vec(100.0, 60.0)
	scroll.position = UiScale.dp_vec(20.0, 200.0)
	var tall: Control = Control.new()
	tall.custom_minimum_size = UiScale.dp_vec(50.0, 300.0)
	scroll.add_child(tall)
	host.add_child(scroll)
	await Cases.frames(SETTLE_FRAMES)
	var found: String = "\n".join(Cases.find(host))
	assert_str(found).contains("under 48 dp")
	assert_str(found).contains("outside the safe rect")
	assert_str(found).contains("clips A WORD")
	assert_str(found).not_contains("clips " + trimmed.text.substr(0, 4) + "\n")
	assert_str(found).contains("scrolls: content")
	assert_str(found).contains("has a scroll range")
	assert_int(found.count("clips ")).is_equal(1)


## The allowed scroll: vertical only, its bar always shown and 8 dp wide, and a case that is not
## allowed to scroll fails on the same tree.
func test_the_allowed_scroll_rules_hold_and_a_forbidden_scroll_fails() -> void:
	var profile: UiMetrics = Cases.walk_profiles()[&"smallest"]
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	var host: Control = auto_free(Control.new())
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.size = UiScale.dp_vec(200.0, 100.0)
	scroll.position = UiScale.dp_vec(20.0, 20.0)
	var tall: Control = Control.new()
	tall.custom_minimum_size = UiScale.dp_vec(100.0, 500.0)
	scroll.add_child(tall)
	host.add_child(scroll)
	scroll.get_v_scroll_bar().custom_minimum_size.x = UiScale.dp(Cases.ALLOWED_BAR_DP) + 1.0
	await Cases.frames(SETTLE_FRAMES)
	assert_array(Cases.find(host, scroll)).override_failure_message("allowed").is_empty()
	assert_array(Cases.find(host)).override_failure_message("not allowed").is_not_empty()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	await Cases.frames(SETTLE_FRAMES)
	assert_str("\n".join(Cases.find(host, scroll))).contains("not SHOW_ALWAYS")
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.get_v_scroll_bar().custom_minimum_size.x = 0.0
	await Cases.frames(SETTLE_FRAMES)
	# The theme's own bar is 8 px, under 8 dp at this phone: too narrow to be the visible cue.
	assert_str("\n".join(Cases.find(host, scroll))).contains("under 8 dp")
	tall.custom_minimum_size.x = UiScale.dp(400.0)  # Wider than the view: it scrolls sideways.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	await Cases.frames(SETTLE_FRAMES)
	assert_str("\n".join(Cases.find(host, scroll))).contains("scrolls sideways")


## The states walk presses every tab and every page, and names an item that is on two pages. With
## neither tabs nor a pager (every screen today) it has nothing to walk.
func test_the_states_walk_presses_every_tab_and_page_and_catches_a_repeated_item() -> void:
	var host: Control = auto_free(Control.new())
	add_child(host)
	assert_array(await Cases.walk_states(host, "bare", _no_problems)).is_empty()
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.set_meta(Cases.TABS_META, true)
	host.add_child(tabs)
	var pressed: Array[String] = []
	for tab_name: String in ["ONE", "TWO"]:
		var tab: Button = Button.new()
		tab.name = tab_name
		tab.text = tab_name
		tab.toggle_mode = true
		tab.pressed.connect(func() -> void: pressed.append(tab_name))
		tabs.add_child(tab)
	var items: VBoxContainer = VBoxContainer.new()
	host.add_child(items)
	var pages: Array = [["a", "b"], ["c"], ["d", "b"]]
	var page: Array[int] = [0]
	var show: Callable = func() -> void:
		for child: Node in items.get_children():
			items.remove_child(child)
			child.free()
		for text: String in pages[page[0]]:
			var item: Button = Button.new()
			item.text = text
			items.add_child(item)
	show.call()
	var next: Button = Button.new()
	next.name = Cases.PAGER_NEXT
	next.text = "NEXT"
	next.pressed.connect(
		func() -> void:
			page[0] += 1
			next.disabled = page[0] == pages.size() - 1
			show.call()
	)
	host.add_child(next)
	await Cases.frames(1)
	var visited: Array[String] = []
	var record: Callable = func(label: String) -> Array[String]:
		visited.append(label)
		return []
	var found: Array[String] = await Cases.walk_states(host, "fx", record)
	assert_array(pressed).is_equal(["ONE", "TWO"])
	assert_array(visited).is_equal(
		["fx tab ONE", "fx tab TWO", "fx page 0", "fx page 1", "fx page 2"]
	)
	assert_array(found).is_equal(["fx: item b is on pages 0 and 2"])


func _no_problems(_label: String) -> Array[String]:
	return []
