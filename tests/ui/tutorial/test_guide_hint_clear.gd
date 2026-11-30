extends GdUnitTestSuite
## The pointing hand leaves an item card's words readable (plan row TUT1): its price, the Ready
## banner, the name, the count and the progress fill stay uncovered, from the same plan in landscape
## and portrait, at the smallest phone a reviewer plays on (915x412 and 412x915 at a ratio of 2) and
## at the six sizes of ADR 0015.

const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Lesson: GDScript = preload("res://tests/ui/tutorial/support/lesson_rig.gd")

var _window_before: Vector2i
var _root: Control
var _tile: ItemTile
var _button: Button
var _plan: GuideHintPlan = GuideHintPlan.new()
var _settings: GuideSettingsDef = preload("res://data/tutorial/guide_settings.tres")


func before() -> void:
	_window_before = get_window().size


func after() -> void:
	get_window().size = _window_before


func after_test() -> void:
	UiScale.clear_override()
	if is_instance_valid(_root):
		_root.get_parent().remove_child(_root)
		_root.free()


func _profiles() -> Array[UiMetrics]:
	var out: Array[UiMetrics] = []
	for profiles: Dictionary[StringName, UiMetrics] in [
		UiProfiles.review_phone(), UiProfiles.all(), UiProfiles.portrait()
	]:
		out.append_array(profiles.values())
	return out


## A card of the named size at `fraction` of the screen, in `state`, with `share` of progress.
func _open(
	profile: UiMetrics, fraction: Vector2, state: ItemTile.State, share: float, count: int
) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_tile = ItemTile.new()
	_tile.setup(0, 0, null, 120, "Refinery")
	_tile.set_card(ItemTile.CARD_DP)
	_root.add_child(_tile)
	_tile.show_state(state, count, share)
	var view: Vector2 = get_viewport().get_visible_rect().size
	_tile.size = ItemTile.CARD_DP * UiScale.base_px_per_dp()
	_tile.position = (view - _tile.size) * fraction
	await await_idle_frame()
	await await_idle_frame()


func _plan_for() -> Array[Rect2]:
	var dp: float = UiScale.base_px_per_dp()
	var safe: Rect2 = SafeAreaMargin.rect_inside(
		get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
	)
	var aim: TutorialLeadInDef = Lesson.lead_in("Tile", TutorialConditions.Kind.NEXT)
	var beat: TutorialBeatDef = Lesson.beat("tap", TutorialConditions.Kind.NEXT, {})
	beat.gesture = TutorialBeatDef.Gesture.TAP
	var ring: Rect2 = _tile.get_global_rect().grow(GuideRing.RING_GROW_DP * dp)
	var words: Array[Rect2] = []
	_tile.readable_rects(words)
	_plan.keep_clear = words
	_plan.resolve(
		beat,
		aim,
		false,
		ring,
		null,
		func() -> Vector2: return safe.get_center(),
		safe,
		dp,
		_settings
	)
	return words


func _expect_clear(label: String) -> void:
	var words: Array[Rect2] = _plan_for()
	assert_bool(words.is_empty()).override_failure_message(label + ": no words").is_false()
	assert_int(_plan.kind).override_failure_message(label).is_equal(TutorialBeatDef.Gesture.TAP)
	var side: float = _settings.hint_size_dp * UiScale.base_px_per_dp()
	var hand: Rect2 = GuideHintPlan.hand_box(_plan.point, side, _plan.flip_x, _plan.flip_y)
	for word: Rect2 in words:
		(
			assert_bool(hand.intersects(word, false))
			. override_failure_message("%s: hand %s covers %s" % [label, hand, word])
			. is_false()
		)
	var control: Rect2 = _tile.get_global_rect().grow(1.0)
	(
		assert_bool(control.has_point(_plan.point))
		. override_failure_message(label + ": tip off card")
		. is_true()
	)


func test_the_hand_leaves_the_price_and_name_of_an_available_card() -> void:
	for profile: UiMetrics in _profiles():
		await _open(profile, Vector2(0.5, 0.4), ItemTile.State.AVAILABLE, 0.0, 0)
		_expect_clear("available %s" % profile.window_size)
		_root.free()


func test_the_hand_leaves_the_ready_banner_and_the_count() -> void:
	for profile: UiMetrics in _profiles():
		await _open(profile, Vector2(0.9, 0.5), ItemTile.State.READY, 0.0, 2)
		_expect_clear("ready %s" % profile.window_size)
		_root.free()


func test_the_hand_leaves_the_progress_fill() -> void:
	for profile: UiMetrics in _profiles():
		await _open(profile, Vector2(0.5, 0.2), ItemTile.State.AVAILABLE, 0.6, 1)
		_expect_clear("progress %s" % profile.window_size)
		_root.free()


func test_a_control_with_no_words_keeps_the_hand_on_its_centre() -> void:
	await _open(
		UiProfiles.review_phone()[&"review_phone"],
		Vector2(0.5, 0.5),
		ItemTile.State.AVAILABLE,
		0.0,
		0
	)
	var dp: float = UiScale.base_px_per_dp()
	var ring: Rect2 = _tile.get_global_rect().grow(GuideRing.RING_GROW_DP * dp)
	var safe: Rect2 = get_viewport().get_visible_rect()
	var aim: TutorialLeadInDef = Lesson.lead_in("Tile", TutorialConditions.Kind.NEXT)
	var beat: TutorialBeatDef = Lesson.beat("tap", TutorialConditions.Kind.NEXT, {})
	beat.gesture = TutorialBeatDef.Gesture.TAP
	_plan.keep_clear = []
	_plan.resolve(
		beat,
		aim,
		false,
		ring,
		null,
		func() -> Vector2: return safe.get_center(),
		safe,
		dp,
		_settings
	)
	assert_vector(_plan.point).is_equal_approx(ring.get_center(), Vector2.ONE)


func test_the_hand_leaves_the_word_of_an_icon_over_word_button() -> void:
	for profile: UiMetrics in _profiles():
		await _open_button(profile, false)
		_expect_button_clear("chip %s" % profile.window_size)
		_root.free()


func test_the_hand_leaves_the_labels_inside_a_button() -> void:
	for profile: UiMetrics in _profiles():
		await _open_button(profile, true)
		_expect_button_clear("strike %s" % profile.window_size)
		_root.free()


## A button of the Ready chip's kind (own text and icon) or the strike button's (labels inside).
func _open_button(profile: UiMetrics, with_label: bool) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	var dp: float = UiScale.base_px_per_dp()
	var view: Vector2 = get_viewport().get_visible_rect().size
	_root = Control.new()
	add_child(_root)
	_button = Button.new()
	_button.size = Vector2(72.0, 72.0) * dp
	_button.position = Vector2(view.x - _button.size.x - 16.0 * dp, view.y * 0.45)
	if with_label:
		var label: Label = Label.new()
		label.text = "Ready"
		label.size = Vector2(_button.size.x, 16.0 * dp)
		label.position = Vector2(0.0, _button.size.y - label.size.y)
		_button.add_child(label)
	else:
		_button.text = "Ready"
		_button.icon = preload("res://assets/art/svg/icons/glyph_check.svg")
	_root.add_child(_button)
	await await_idle_frame()


func _expect_button_clear(label: String) -> void:
	var dp: float = UiScale.base_px_per_dp()
	var labels: Array[Control] = []
	for node: Node in _button.find_children("*", "Label", true, false):
		labels.append(node as Control)
	var words: Array[Rect2] = []
	CoachMark._words_of(_button, labels, words)
	assert_bool(words.is_empty()).override_failure_message(label + ": no words").is_false()
	var safe: Rect2 = SafeAreaMargin.rect_inside(
		get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
	)
	var beat: TutorialBeatDef = Lesson.beat("tap", TutorialConditions.Kind.NEXT, {})
	beat.gesture = TutorialBeatDef.Gesture.TAP
	var aim: TutorialLeadInDef = Lesson.lead_in("Chip", TutorialConditions.Kind.NEXT)
	_plan.keep_clear = words
	_plan.resolve(
		beat,
		aim,
		false,
		_button.get_global_rect().grow(GuideRing.RING_GROW_DP * dp),
		null,
		func() -> Vector2: return safe.get_center(),
		safe,
		dp,
		_settings
	)
	var hand: Rect2 = GuideHintPlan.hand_box(
		_plan.point, _settings.hint_size_dp * dp, _plan.flip_x, _plan.flip_y
	)
	for word: Rect2 in words:
		(
			assert_bool(hand.intersects(word, false))
			. override_failure_message("%s: hand %s covers %s" % [label, hand, word])
			. is_false()
		)
