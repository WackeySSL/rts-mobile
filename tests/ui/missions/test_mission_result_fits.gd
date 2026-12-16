extends GdUnitTestSuite
## Every shipped mission's result fits one screen at the floor's cutout profiles (plan row NS21,
## ADR 0066): the real mission scenario on the battle scene, won, with its real objectives, the
## Double XP offer, a rank-up and NEXT MISSION (the guard's worst case, which plays the P701 rig's
## shorter objectives), measured with the guard's own checks (`menu_fit_cases.gd`'s `find`). Each
## objective's line wraps and shows all its lines inside the panel, never cut (NS22's look pass,
## Michael 2026-12-16); a star's line that is longer than the column runs.

const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const FakeAudio: GDScript = preload("res://tests/ui/support/fake_audio.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_menu_flow.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const PROFILES: Array[StringName] = [&"smallest_cut", &"smallest_cut_portrait"]
const SETTLE_FRAMES: int = 4
const RANKS: Array[int] = [0, 100, 250, 500]

var _window_size_before: Vector2i
var _harness: AdServiceHarness
var _made: Array[Node] = []


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	MenuRig.begin()
	_harness = AdServiceHarness.new()


func after_test() -> void:
	_harness.dispose()
	MenuRig.end()
	CommandQueue.clear()
	UiScale.clear_override()
	UiStateGuard.restore(get_window(), _window_size_before)


func test_every_mission_result_fits_the_floor_cutouts() -> void:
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
	_made.append(main)
	await Cases.frames(2)
	var screen: ResultScreen = main.get_node("Hud/ResultScreen")
	_wire(screen, runner, def)
	var local: int = runner.scenario.local_player
	for player: int in range(1, runner.world.player_count + 1):
		if player != local:
			CommandQueue.submit(Command.surrender(player))
	runner.run_ticks(1)
	await Cases.frames(SETTLE_FRAMES)
	screen.settle()
	await Cases.frames(SETTLE_FRAMES)
	var out: Array[String] = []
	var label: String = "%s @ %s" % [def.id, profile_name]
	if not screen.visible:
		out.append(label + ": no result")
	var mission: MissionResult = screen.find_child("MissionResult", true, false) as MissionResult
	var panel: Rect2 = screen.panel.get_global_rect().grow(0.5)
	for row: Node in mission.find_child("Objectives", true, false).get_children():
		var goal: Label = row.get_child(1) as Label
		if goal.get_visible_line_count() < goal.get_line_count():
			out.append(label + ": a goal line is cut: " + goal.text)
		if not panel.encloses(goal.get_global_rect()):
			out.append(label + ": a goal line leaves the panel: " + goal.text)
	for ticker: Node in screen.find_children("*", "TickerLabel", true, false):
		var line: TickerLabel = ticker as TickerLabel
		if line.is_visible_in_tree() and line.overflow_px() > 0.0 and not line.is_running():
			out.append(label + ": a long line does not run")
	for line: String in Cases.find(screen):
		out.append("%s: %s" % [label, line])
	for node: Node in _made:
		if is_instance_valid(node):
			remove_child(node)
			node.free()
	_made.clear()
	CommandQueue.clear()
	return out


## The worst case's wiring (test_modal_fits_one_screen's `result_worst`): a fake flow naming the
## mission and a next one, a real Progression whose award crosses rank 2, the harness's service
## so the Double XP offer shows.
func _wire(screen: ResultScreen, runner: MatchRunner, def: MissionDef) -> void:
	var service: Node = _harness.make(true)
	service.fake_auto_close = false
	add_child(service)
	_made.append(service)
	var flow: FakeFlow = FakeFlow.new()
	add_child(flow)
	_made.append(flow)
	flow.runner = runner
	flow.setup = MatchSetup.new()
	flow.setup.mission_id = def.id
	flow.mission = def
	flow.summary = MatchSummary.new()
	flow.summary.captives_rescued = 2
	flow.next = MissionDef.new()
	flow.next.id = &"next"
	var audio: Node = FakeAudio.new()
	add_child(audio)
	_made.append(audio)
	screen.flow = flow
	screen.audio = audio
	screen.rank_xp = PackedInt32Array(RANKS)
	var progression: Node = ProgressionScript.new()
	add_child(progression)
	_made.append(progression)
	progression.bind(_harness.save_service(), null)
	var summary: MatchSummary = MatchSummary.new()
	summary.outcome = MatchSummary.OUTCOME_WIN
	summary.level = &"normal"
	flow.award = progression.award_match(summary)
	screen.progression = progression
	screen.offer.use_service(service)
