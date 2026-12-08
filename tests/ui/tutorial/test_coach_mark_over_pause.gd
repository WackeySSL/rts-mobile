extends GdUnitTestSuite
## Row 113, option A: the coach card docked over the open pause menu in a tutorial lesson. The menu
## shows the lesson's goal on its card; a see-through plate (alpha 0.35) printed the card's prompt
## over that line and neither could be read. Over a modal the plate is the opaque `PauseCard`: it
## hides the goal while it shows, stays where it was docked, and its body still lets every touch
## through to the button the ring points at. At the four floor profiles of
## `UiProfiles.smallest_phone()`.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Lesson: GDScript = preload("res://tests/ui/tutorial/support/lesson_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const BASICS: String = "res://data/tutorial/basics.tres"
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
	MenuRig.end()
	UiScale.clear_override()
	UiStateGuard.restore(get_window(), _window_size_before)


func test_the_docked_card_uses_the_opaque_plate_over_the_pause_menu_at_the_floor() -> void:
	for profile_name: StringName in PROFILES:
		var mark: CoachMark = await _stage(profile_name)
		var card: Control = mark.find_child("Card", true, false) as Control
		var label: String = String(profile_name)
		assert_bool(mark.card_rect().has_area()).override_failure_message(label).is_true()
		assert_bool(mark.see_through()).override_failure_message(label).is_false()
		assert_str(String(card.theme_type_variation)).override_failure_message(label).is_equal(
			"PauseCard"
		)
		# The plate is opaque, but the body still lets a touch through to Resume.
		assert_int(card.mouse_filter).override_failure_message(label).is_equal(
			Control.MOUSE_FILTER_IGNORE
		)
		var resume: Control = _main.find_child("ResumeButton", true, false) as Control
		assert_object(mark.target_control()).override_failure_message(label).is_same(resume)
		assert_bool(mark.ring_rect().has_area()).override_failure_message(label).is_true()
		await _free_stage()


## The stage: the main scene at the profile, a lesson's pause menu open and the Basics
## "resume" beat up. Returns the coach mark.
func _stage(profile_name: StringName) -> CoachMark:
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
	await await_idle_frame()
