extends GdUnitTestSuite
## Plan row NS8 (ADR 0066 sections 5 and 10): `MenuTabs` and the browser-tab scroll cue of
## `MenuScreen`. The row fits at the floor phones and the six sizes with 3, 4 and 5 tabs; every tab
## is 56 dp tall and at least 48 dp wide; the word keeps the theme's size at every size; the open
## tab differs by more than colour; `tab_changed` fires; the guard's states walk presses every tab.
## The cue shows only below the floor, in a web tab, and while the scroll has more below.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const Stage: GDScript = preload("res://tests/ui/menu/support/tabs_stage_screen.gd")
const NamedRoot: GDScript = preload("res://tests/ui/menu/support/named_root_screen.gd")
const TOLERANCE_PX: float = 0.5
const TAB_DP: float = 56.0
const TOUCH_DP: float = 48.0

var _window_size_before: Vector2i
var _menu: Control
var _stack: MenuStack
var _stage: MenuScreen
var _tabs: MenuTabs


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	PrefsRig.begin()


func after_test() -> void:
	UiScale.clear_override()
	_close()
	PrefsRig.end()


func test_the_row_fits_every_profile_with_three_four_and_five_tabs() -> void:
	for profile: UiMetrics in _profiles():
		for count: int in [3, 4, 5]:
			var label: String = "%s x %d" % [profile.window_size, count]
			await _open(profile, count)
			var safe: Rect2 = UiScale.safe_rect_base()
			var row: Rect2 = _tabs.get_global_rect()
			assert_float(row.position.x).override_failure_message(label).is_greater_equal(
				safe.position.x - TOLERANCE_PX
			)
			assert_float(row.end.x).override_failure_message(label).is_less_equal(
				safe.end.x + TOLERANCE_PX
			)
			(
				assert_float(_tabs.get_combined_minimum_size().x)
				. override_failure_message(label)
				. is_less_equal(_stage.column.custom_minimum_size.x + TOLERANCE_PX)
			)
			_close()


func test_every_tab_is_at_least_48_dp_wide_and_56_dp_tall() -> void:
	for profile: UiMetrics in _profiles():
		for count: int in [3, 4, 5]:
			var label: String = "%s x %d" % [profile.window_size, count]
			await _open(profile, count)
			var buttons: Array[Node] = _tabs.get_children()
			assert_int(buttons.size()).override_failure_message(label).is_equal(count)
			for node: Node in buttons:
				var size: Vector2 = (node as Control).size
				assert_float(size.x).override_failure_message(label).is_greater_equal(
					UiScale.dp(TOUCH_DP) - TOLERANCE_PX
				)
				assert_float(size.y).override_failure_message(label).is_greater_equal(
					UiScale.dp(TAB_DP) - TOLERANCE_PX
				)
			_close()


func test_the_word_is_never_smaller_than_the_themes() -> void:
	for profile: UiMetrics in _profiles():
		await _open(profile, 5)
		var model: Label = auto_free(Label.new())
		model.theme_type_variation = MenuTabs.WORD_VARIATION
		_stage.column.add_child(model)
		var want: int = model.get_theme_font_size(&"font_size")
		var shown: int = 0
		for word: Label in _words():
			assert_bool(word.has_theme_font_size_override(&"font_size")).is_false()
			(
				assert_int(word.get_theme_font_size(&"font_size"))
				. override_failure_message(str(profile.window_size))
				. is_equal(want)
			)
			shown += 1 if word.visible else 0
		assert_int(shown).is_greater_equal(1)  # At least the open tab keeps its word.
		_close()


## The drawer's fallback, measured: a room too narrow for every word keeps the open tab's, and a
## narrower one shows icons alone; the tabs stay 48 dp wide and 56 dp tall.
func test_a_crowded_row_falls_back_like_the_drawer() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"], 5)
	var words: Array[Label] = _words()
	for word: Label in words:
		assert_bool(word.visible).is_true()  # 336 dp holds five words.
	_tabs.room_px = UiScale.dp(TOUCH_DP) * 4.0 + UiScale.dp(MenuTabs.GAP_DP) * 4.0 + 160.0
	_tabs.select(2)
	var shown: Array[bool] = []
	for word: Label in words:
		shown.append(word.visible)
	assert_array(shown).is_equal([false, false, true, false, false])
	_tabs.room_px = UiScale.dp(TOUCH_DP) * 5.0 + UiScale.dp(MenuTabs.GAP_DP) * 4.0
	_tabs.select(1)
	for word: Label in words:
		assert_bool(word.visible).is_false()
	for node: Node in _tabs.get_children():
		assert_float((node as Control).custom_minimum_size.x).is_greater_equal(
			UiScale.dp(TOUCH_DP) - TOLERANCE_PX
		)


func test_a_tab_without_an_icon_keeps_its_word_when_the_row_is_crowded() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"], 5)
	var icons: Array[Texture2D] = [
		MenuTabs.icon(&"glyph_alert"), null, MenuTabs.icon(&"glyph_star")
	]
	icons.append(MenuTabs.icon(&"glyph_lock"))
	icons.append(MenuTabs.icon(&"glyph_credits"))
	_tabs.set_tabs(_stage.call("words"), icons)  # Tab 1 has no icon.
	_tabs.room_px = UiScale.dp(TOUCH_DP) * 5.0 + UiScale.dp(MenuTabs.GAP_DP) * 4.0
	_tabs.select(3)
	await _settle()
	var words: Array[Label] = _words()
	assert_bool(words[1].visible).is_true()  # No icon: its word stays, never a blank tab.
	assert_bool(words[0].visible).is_false()  # Icons carry the rest.
	for node: Node in _tabs.get_children():
		var tab: Control = node as Control
		var shows: bool = false
		for child: Node in tab.find_children("*", "Control", true, false):
			var part: Control = child as Control
			if part.is_visible_in_tree() and (part is Label or (part as TextureRect) != null):
				shows = shows or (part is Label) or (part as TextureRect).texture != null
		assert_bool(shows).override_failure_message(tab.name + " is blank").is_true()


func test_the_open_tab_differs_by_more_than_colour() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"], 4)
	var open: Button = _tabs.get_child(0) as Button
	var rest: Button = _tabs.get_child(1) as Button
	assert_bool(open.button_pressed).is_true()
	assert_bool(rest.button_pressed).is_false()
	var lit: StyleBoxFlat = open.get_theme_stylebox(&"pressed") as StyleBoxFlat
	var dim: StyleBoxFlat = rest.get_theme_stylebox(&"normal") as StyleBoxFlat
	assert_bool(lit.bg_color != dim.bg_color).is_true()  # The fill.
	assert_int(lit.get_border_width(SIDE_BOTTOM)).is_greater(dim.get_border_width(SIDE_BOTTOM))
	_tabs.select(1)
	assert_bool(open.button_pressed).is_false()
	assert_bool(rest.button_pressed).is_true()


func test_tab_changed_fires_once_per_change_and_not_for_the_open_tab() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"], 3)
	var seen: Array[int] = []
	_tabs.tab_changed.connect(func(index: int) -> void: seen.append(index))
	(_tabs.get_child(2) as Button).pressed.emit()
	(_tabs.get_child(2) as Button).pressed.emit()
	_tabs.select(0)
	_tabs.select(9)  # Out of range: ignored.
	assert_array(seen).is_equal([2, 0])
	assert_str((_stage as Stage).open_word.text).is_equal("OPEN: RANK")


func test_the_states_walk_presses_every_tab_of_the_row() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"], 4)
	var visited: Array[String] = []
	var record: Callable = func(label: String) -> Array[String]:
		visited.append(label)
		return []
	var found: Array[String] = await Cases.walk_states(_stage, "stage", record)
	assert_array(found).is_empty()
	# Then the footer's pager, which every screen with a footer has (one page here).
	assert_array(visited).is_equal(
		[
			"stage tab TabSOUND",
			"stage tab TabVOICES",
			"stage tab TabGAME",
			"stage tab TabACCOUNT",
			"stage page 0"
		]
	)
	assert_int(_tabs.selected).is_equal(3)


func test_the_cue_shows_only_below_the_floor_in_a_web_tab() -> void:
	var web: Dictionary[StringName, UiMetrics] = UiProfiles.all()
	for key: StringName in [&"web_phone", &"web_phone_small"]:
		await _open(web[key], 4, 14)
		var cue: Control = _stage.scroll_cue
		assert_bool(_stage.below_floor()).override_failure_message(key).is_true()
		assert_bool(cue.visible).override_failure_message(key).is_true()
		assert_float(cue.size.y).is_greater_equal(UiScale.dp(MenuScreen.CUE_DP) - TOLERANCE_PX)
		var scroll_rect: Rect2 = _stage.scroll.get_global_rect()
		assert_float(cue.get_global_rect().end.y).is_less_equal(scroll_rect.end.y + TOLERANCE_PX)
		# At the foot there is nothing more: the cue goes.
		var bar: VScrollBar = _stage.scroll.get_v_scroll_bar()
		_stage.scroll.scroll_vertical = int(bar.max_value)
		await _settle()
		assert_bool(cue.visible).override_failure_message(key).is_false()
		_close()


func test_the_cue_never_shows_at_or_above_the_floor() -> void:
	var phones: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	for profile: UiMetrics in _profiles():
		await _open(profile, 4, 14)  # Taller than a phone: it scrolls, and still no cue.
		var bar: VScrollBar = _stage.scroll.get_v_scroll_bar()
		var label: String = str(profile.window_size)
		assert_bool(_stage.below_floor()).override_failure_message(label).is_false()
		assert_bool(_stage.scroll_cue.visible).override_failure_message(label).is_false()
		if profile == phones[&"smallest"]:
			assert_float(bar.max_value).is_greater(bar.page)  # It does scroll here.
		_close()
	# A tab that is not the web never shows it, below the floor too.
	var app: UiMetrics = UiMetrics.create(
		"Android", 420, 2.625, 932.0 / 720.0, Vector2i(2400, 932), Rect2i()
	)
	await _open(app, 4, 14)
	assert_bool(_stage.below_floor()).is_true()
	assert_bool(_stage.scroll_cue.visible).is_false()


func _profiles() -> Array[UiMetrics]:
	var out: Array[UiMetrics] = []
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		out.append(profile)
	for size: Vector2i in ScreenSizes.ALL:
		out.append(_profile_with_window(size))
	return out


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for group: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile: UiMetrics in group.values():
			if profile.window_size == size:
				return profile
	return null


func _words() -> Array[Label]:
	var out: Array[Label] = []
	for button: Node in _tabs.get_children():
		out.append(button.find_child("Word", true, false) as Label)
	return out


func _open(profile: UiMetrics, count: int, extra: int = 0) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(NamedRoot.new())
	await await_idle_frame()
	_stage = Stage.new()
	_stage.set("tab_count", count)
	_stage.set("extra", extra)
	_stack.push(_stage)
	await _settle()
	_tabs = _stage.get("tabs") as MenuTabs


func _settle() -> void:
	for _frame: int in 4:
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
