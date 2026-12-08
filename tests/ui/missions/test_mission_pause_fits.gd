extends GdUnitTestSuite
## Every shipped mission's pause menu fits one screen at the floor's cutout profiles (plan row
## NS20, ADR 0066): the real mission scenario on the battle scene, its real objectives on the card
## (the guard's `pause_mission` case plays the P701 rig's shorter ones), measured with the guard's
## own checks (`menu_fit_cases.gd`'s `find`). Each objective is one line (five wrapped lines do not
## fit the floor), a `TickerLabel` that runs when it is longer than the card (Michael, 2026-12-08).

const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const PROFILES: Array[StringName] = [&"smallest_cut", &"smallest_cut_portrait"]
const SETTLE_FRAMES: int = 4


## Stands in for MenuFlow: the menu reads its mission from the setup.
class FlowStub:
	extends Node
	var runner: MatchRunner = null
	var setup: MatchSetup = null

	func current_runner() -> MatchRunner:
		return runner

	func current_setup() -> MatchSetup:
		return setup


var _window_size_before: Vector2i


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()
	UiScale.clear_override()
	UiStateGuard.restore(get_window(), _window_size_before)


func test_every_mission_pause_fits_the_floor_cutouts() -> void:
	var found: Array[String] = []
	var checked: int = 0
	for chapter: MissionChapterDef in MissionCatalog.load_default().chapters:
		for def: MissionDef in chapter.missions:
			for profile_name: StringName in PROFILES:
				found.append_array(await _measure(def, profile_name))
				checked += 1
	assert_int(checked).is_greater(0)
	assert_array(found).is_empty()


func _measure(def: MissionDef, profile_name: StringName) -> Array[String]:
	var profile: UiMetrics = UiProfiles.smallest_phone()[profile_name]
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner")
	runner.scenario = load(def.scenario_path) as ScenarioDef
	add_child(main)
	await Cases.frames(2)
	var stub: FlowStub = FlowStub.new()
	add_child(stub)
	stub.runner = runner
	stub.setup = MatchSetup.new()
	stub.setup.mission_id = def.id
	var menu: PauseMenu = main.get_node("Hud/PauseMenu")
	menu.menu_flow = stub
	(main.get_node("Hud/HudStateFeed") as HudStateFeed).state.open(HudState.Unfold.PAUSE)
	await Cases.frames(SETTLE_FRAMES)
	var out: Array[String] = []
	for ticker: Node in menu.find_children("*", "TickerLabel", true, false):
		var line: TickerLabel = ticker as TickerLabel
		if line.is_visible_in_tree() and line.overflow_px() > 0.0 and not line.is_running():
			out.append("%s @ %s: a long line does not run" % [def.id, profile_name])
	for line: String in Cases.find(menu):
		out.append("%s @ %s: %s" % [def.id, profile_name, line])
	if not menu.visible:
		out.append("%s @ %s: the menu did not open" % [def.id, profile_name])
	remove_child(main)
	main.free()
	remove_child(stub)
	stub.free()
	CommandQueue.clear()
	return out
