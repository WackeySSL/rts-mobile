extends GdUnitTestSuite
## The step after Basics (TUT1): the first finish of Basics, before any skirmish, leads to the
## "play your first match" screen; its action builds an Easy skirmish on the first map through the
## flow, the other action opens the lesson list, and later finishes go to the lesson list.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = false
var _menu: Control
var _stack: MenuStack
var _screen: TutorialNext
var _flow: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	PrefsRig.begin()
	_quit_on_go_back_before = get_tree().quit_on_go_back
	MenuRoutes.shared.clear()
	MenuRoutesDefaults.register(MenuRoutes.shared)


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	UiStateGuard.restore(get_window(), _window_size_before)
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
	PrefsRig.end()


func test_the_first_basics_finish_offers_the_match_step_and_a_later_one_the_list() -> void:
	assert_str(String(TutorialStart.finish_screen(&"basics"))).is_equal("tutorial_next")
	assert_str(String(TutorialStart.finish_screen(&"strikes"))).is_equal("tutorial")
	SaveService.set_section(&"ads", {"completed_matches": 1})
	assert_str(String(TutorialStart.finish_screen(&"basics"))).is_equal("tutorial")


func test_the_route_is_registered() -> void:
	var made: MenuScreen = MenuRoutes.shared.make(MenuRoutes.TUTORIAL_NEXT)
	assert_object(made).is_instanceof(TutorialNext)
	made.free()


func test_the_action_starts_an_easy_skirmish_on_the_first_map_once() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	_screen.play.pressed.emit()
	_screen.play.pressed.emit()
	assert_int(_flow.started.size()).is_equal(1)
	var setup: MatchSetup = _flow.started[0]
	var maps: MapCatalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	assert_str(String(setup.map_id)).is_equal(String(maps.map_ids()[0]))
	assert_str(setup.opponent_levels[0].resource_path).is_equal(
		"res://data/ai/difficulty/easy.tres"
	)
	assert_str(String(setup.lesson_id)).is_empty()
	assert_bool(_screen.on_back()).is_true()
	assert_bool(_screen.lessons.disabled).is_true()
	_flow.release.emit()
	await await_idle_frame()


func test_a_refused_start_warns_and_the_buttons_work_again() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	_flow.refuse = ERR_BUSY
	await (
		assert_error(func() -> void: _screen.play.pressed.emit())
		. is_push_warning("TutorialNext: the match did not start (Busy)")
	)
	assert_bool(_screen.play.disabled).is_false()
	assert_bool(_screen.on_back()).is_false()


func test_the_other_action_opens_the_lesson_list_in_its_place() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var depth: int = _stack.depth()
	_screen.lessons.pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	assert_int(_stack.depth()).is_equal(depth)
	assert_object(_stack.current()).is_instanceof(TutorialScreen)
	assert_int(_flow.started.size()).is_equal(0)


func test_both_actions_are_big_and_inside_the_safe_area_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		var safe: Rect2 = UiScale.safe_rect_base()
		for button: Button in [_screen.play, _screen.lessons]:
			var rect: Rect2 = button.get_global_rect()
			assert_float(rect.size.y).override_failure_message(label).is_greater_equal(
				UiScale.dp(48.0) - TOLERANCE_PX
			)
			var shown: Rect2 = rect.intersection(_screen.scroll.get_global_rect())
			(
				assert_bool(safe.grow(TOLERANCE_PX).encloses(shown))
				. override_failure_message(label)
				. is_true()
			)
		assert_str(_screen.play.text).is_equal("PLAY YOUR FIRST MATCH (EASY)")
		assert_str(String(_screen.play.theme_type_variation)).is_equal("MenuPrimary")
		_close()
		UiScale.clear_override()


func test_portrait_centres_the_block_and_its_text_and_landscape_stays_at_the_top() -> void:
	var heights: Array[float] = []
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		var portrait: bool = UiScale.is_portrait_size(size)
		var free: Rect2 = _screen.scroll.get_global_rect()
		var block: Rect2 = _screen.column.get_global_rect()
		var centre_gap: float = absf(block.get_center().y - free.get_center().y)
		var expected: int = HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
		assert_int(_screen.heading.horizontal_alignment).override_failure_message(label).is_equal(
			expected
		)
		assert_int(_screen.body.horizontal_alignment).override_failure_message(label).is_equal(
			expected
		)
		if portrait:
			assert_float(centre_gap).override_failure_message(label).is_less(UiScale.dp(4.0))
		else:
			# Top-aligned: the block starts at the top of the free area (inside its gap).
			(
				assert_float(block.position.y - free.position.y)
				. override_failure_message(label)
				. is_less(UiScale.dp(MenuScreen.GAP_DP) + TOLERANCE_PX)
			)
		# The order and the sizes are the same in both orientations.
		var column: Array[Node] = _screen.column.get_children()
		assert_object(column[2]).is_same(_screen.play)
		assert_object(column[3]).is_same(_screen.lessons)
		(
			assert_float(_screen.play.get_global_rect().size.y)
			. override_failure_message(label)
			. is_greater_equal(UiScale.dp(64.0) - TOLERANCE_PX)
		)
		(
			assert_float(_screen.lessons.get_global_rect().size.y)
			. override_failure_message(label)
			. is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
		)
		assert_float(_screen.play.get_global_rect().position.y).is_less(
			_screen.lessons.get_global_rect().position.y
		)
		heights.append(_screen.play.size.y)
		_close()
		UiScale.clear_override()
	assert_int(heights.size()).is_equal(ScreenSizes.ALL.size())


func _open(profile: UiMetrics) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	add_child(_menu)
	await await_idle_frame()
	_stack.push(MenuScreen.new())  # A root to go back to.
	await await_idle_frame()
	_flow = auto_free(FakeFlow.new())
	add_child(_flow)
	_screen = TutorialNext.new()
	_screen.flow = _flow
	_stack.push(_screen)
	await await_idle_frame()
	await await_idle_frame()


func _close() -> void:
	remove_child(_menu)
	_menu.free()
	_menu = null


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	return null
