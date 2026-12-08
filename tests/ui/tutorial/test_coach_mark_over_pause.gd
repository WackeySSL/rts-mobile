extends GdUnitTestSuite
## Row 113, option B: the coach card over the open pause menu in a tutorial lesson stands in the
## free room of the menu, never over its text. The menu shows the lesson's goal on its card; the
## card used to stand over that line and neither could be read. At the four floor profiles of
## `UiProfiles.smallest_phone()` the card's rect meets no visible label, panel or button of the menu
## and stays in the safe area; where no free rect fits the card, it falls back to the opaque plate
## (`PauseCard`) in its dock. The pause menu shows no banner in a lesson (Michael, 2026-12-08), so
## the free room is the same with consent and a banner ready (production) and with none: the suite
## gives the menu its own ad service in both states and never reads the autoload's.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Lesson: GDScript = preload("res://tests/ui/tutorial/support/lesson_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const BASICS: String = "res://data/tutorial/basics.tres"
const AdServiceHarness: GDScript = preload("res://tests/ads/ad_service_harness.gd")
const PROFILES: Array[StringName] = [
	&"smallest", &"smallest_portrait", &"smallest_cut", &"smallest_cut_portrait"
]


## Stands in for MenuFlow: the menu reads the lesson from the setup.
class FlowStub:
	extends Node
	var runner: MatchRunner = null
	var setup: MatchSetup = null

	func current_runner() -> MatchRunner:
		return runner

	func current_setup() -> MatchSetup:
		return setup


var _window_size_before: Vector2i
var _main: Node
var _stub: FlowStub
var _harness: RefCounted
var _service: Node


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	_main = null
	if _stub != null and is_instance_valid(_stub):
		remove_child(_stub)
		_stub.free()
	_stub = null
	CommandQueue.clear()
	_drop_service()
	MenuRig.end()
	UiScale.clear_override()
	UiStateGuard.restore(get_window(), _window_size_before)


func test_the_card_stands_clear_of_every_pause_control_at_the_floor() -> void:
	for banner: bool in [true, false]:
		for profile_name: StringName in PROFILES:
			await _card_stands_clear(profile_name, banner)


## One profile, with consent and a banner ready (`banner`) or with no ads: no band in the lesson,
## and the card in the menu's free room, in the wide form, sized to its content.
func _card_stands_clear(profile_name: StringName, banner: bool) -> void:
	var mark: CoachMark = await _stage(profile_name, banner)
	var label: String = "%s%s" % [profile_name, " banner" if banner else ""]
	(
		assert_array(_main.find_children("*", "AdBannerBand", true, false))
		. override_failure_message(label)
		. is_empty()
	)
	var card: Rect2 = mark.card_rect()
	assert_bool(card.has_area()).override_failure_message(label).is_true()
	var safe: Rect2 = SafeAreaMargin.rect_inside(
		mark.get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
	)
	(
		assert_bool(safe.grow(0.5).encloses(card))
		. override_failure_message("%s card %s outside the safe rect %s" % [label, card, safe])
		. is_true()
	)
	for part: Control in _pause_parts():
		(
			assert_bool(card.intersects(part.get_global_rect()))
			. override_failure_message(
				"%s card %s meets %s %s" % [label, card, part.name, part.get_global_rect()]
			)
			. is_false()
		)
	var plate: Control = mark.find_child("Card", true, false) as Control
	# Sized to its content (the prompt, the pager row and the plate's padding), never to the room.
	var needs: float = plate.get_combined_minimum_size().y
	(
		assert_float(card.size.y)
		. override_failure_message(
			"%s card is %s high, its content needs %s" % [label, card.size.y, needs]
		)
		. is_less_equal(needs + 0.5)
	)
	# The wide form (the pager beside the prompt, no head row) where the free room allows it.
	var head: Control = mark.find_child("Head", true, false) as Control
	assert_bool(head.visible).override_failure_message(label + " head row").is_false()
	assert_int(plate.mouse_filter).override_failure_message(label).is_equal(
		Control.MOUSE_FILTER_IGNORE
	)
	var resume: Control = _main.find_child("ResumeButton", true, false) as Control
	assert_object(mark.target_control()).override_failure_message(label).is_same(resume)
	assert_bool(mark.ring_rect().has_area()).override_failure_message(label).is_true()
	await _free_stage()


## No free rect fits: a panel over the whole safe rect leaves none, and the card falls back to its
## dock on the opaque plate (never see-through over the menu's text).
func test_with_no_free_rect_the_card_falls_back_to_the_opaque_plate_in_its_dock() -> void:
	for profile_name: StringName in PROFILES:
		var mark: CoachMark = await _stage(profile_name)
		var label: String = String(profile_name)
		var safe: Rect2 = SafeAreaMargin.rect_inside(
			mark.get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
		)
		var wall: PanelContainer = PanelContainer.new()
		wall.name = &"Wall"
		_main.get_node("Hud/PauseMenu").add_child(wall)
		wall.set_anchors_preset(Control.PRESET_TOP_LEFT)
		wall.global_position = safe.position
		wall.size = safe.size
		mark.set("_dirty", true)
		for _frame: int in 6:
			await await_idle_frame()
		var card: Rect2 = mark.card_rect()
		assert_bool(card.has_area()).override_failure_message(label).is_true()
		(
			assert_bool(mark.dock_rect().grow(0.5).encloses(card))
			. override_failure_message(
				"%s card %s outside the dock %s" % [label, card, mark.dock_rect()]
			)
			. is_true()
		)
		var plate: Control = mark.find_child("Card", true, false) as Control
		assert_str(String(plate.theme_type_variation)).override_failure_message(label).is_equal(
			"PauseCard"
		)
		assert_bool(mark.see_through()).override_failure_message(label).is_false()
		await _free_stage()


## What the menu shows as text, panels and buttons now: the rects a card must keep off. The scrim
## (it fills the view) is no part.
func _pause_parts() -> Array[Control]:
	var parts: Array[Control] = []
	var view: Rect2 = get_viewport().get_visible_rect()
	for node: Node in _main.get_node("Hud/PauseMenu").find_children("*", "Control", true, false):
		var part: Control = node as Control
		var text: bool = part is TickerLabel or (part is Label and (part as Label).text != "")
		if (
			(text or part is BaseButton or part is PanelContainer)
			and part.is_visible_in_tree()
			and not part.get_global_rect().encloses(view)
		):
			parts.append(part)
	return parts


## The stage: the main scene at the profile, a lesson's pause menu open and the Basics
## "resume" beat up. The menu gets its own ad service: on the fake backend with consent and a
## banner ready (`banner`), or with no consent and so no banner. Returns the coach mark.
func _stage(profile_name: StringName, banner: bool = false) -> CoachMark:
	var profile: UiMetrics = UiProfiles.smallest_phone()[profile_name]
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_main = await MatchRig.open(self)
	var runner: MatchRunner = _main.get_node("MatchRunner")
	_stub = FlowStub.new()
	add_child(_stub)
	_stub.runner = runner
	_stub.setup = MatchSetup.new()
	_stub.setup.lesson_id = &"basics"
	var hud: Node = _main.get_node("Hud")
	(hud.get_node("PauseMenu") as PauseMenu).menu_flow = _stub
	_harness = AdServiceHarness.new()
	_service = _harness.make(banner)
	_service.set(&"fake_auto_close", false)
	add_child(_service)
	(hud.get_node("PauseMenu") as PauseMenu).ad_service = _service
	var feed: HudStateFeed = hud.get_node("HudStateFeed") as HudStateFeed
	var director: TutorialDirector = auto_free(TutorialDirector.new())
	director.runner = runner
	director.hud = feed.state
	director.camera = _main.get_node("Camera")
	var mark: CoachMark = CoachMark.new()
	mark.director = director
	mark.hud_root = hud
	mark.camera = _main.get_node("Camera")
	hud.add_child(mark)
	await await_idle_frame()
	hud.get_node("EconomyPill").menu_pressed.emit()
	var beat: TutorialBeatDef = null
	for candidate: TutorialBeatDef in (load(BASICS) as TutorialLessonDef).beats:
		if candidate.id == &"resume":
			beat = candidate
	assert_object(beat).is_not_null()
	director.start(Lesson.lesson("single", [beat]))
	director.advance()
	for _frame: int in 8:
		await await_idle_frame()
	return mark


func _free_stage() -> void:
	remove_child(_main)
	_main.free()
	_main = null
	remove_child(_stub)
	_stub.free()
	_stub = null
	CommandQueue.clear()
	_drop_service()
	await await_idle_frame()


func _drop_service() -> void:
	if _service != null and is_instance_valid(_service):
		remove_child(_service)
		_service.free()
	_service = null
	if _harness != null:
		_harness.call(&"dispose")
	_harness = null
