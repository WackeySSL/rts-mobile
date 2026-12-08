extends Node
## Developer tool (plan row NS21, proof only): the guard's worst result case on mission c1m1
## (won with a rank-up across an unlock, the Double XP offer and NEXT MISSION) on the real battle
## scene at the floor of ADR 0066, 2 window px per dp. Built with the test fakes; not in the game.
##   xvfb-run -a -s "-screen 0 1280x1280x24" godot --rendering-driver opengl3 \
##     --resolution 1280x720 --path . res://tools/capture/result_capture.tscn -- --out=<dir>

const FakeAudio: GDScript = preload("res://tests/ui/support/fake_audio.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_menu_flow.gd")
const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const DPI_2X: int = 320
const SETTLE: int = 40
const RANKS: Array[int] = [0, 100, 250, 500]

var _out: String = ""
var _frames: int = 0
var _main: Node
var _harness: AdServiceHarness


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_out = arg.trim_prefix("--out=") if arg.begins_with("--out=") else _out
	var size: Vector2i = DisplayServer.window_get_size()
	UiScale.set_override(UiMetrics.create("Android", DPI_2X, 1.0, 1.0, size, Rect2i()))
	_main = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner")
	runner.scenario = load("res://data/scenarios/mission_c1m1.tres") as ScenarioDef
	var opponents: Array[AiDef] = [load(DevRoutes.DUMMY_RENEW) as AiDef]
	runner.opponents = opponents
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		_wire()
		for player: int in [2]:
			CommandQueue.submit(Command.surrender(player))
		(_main.get_node("MatchRunner") as MatchRunner).run_ticks(1)
	if _frames == SETTLE - 10:
		(_main.get_node("Hud/ResultScreen") as ResultScreen).settle()  # The bar at its end.
	if _frames < SETTLE:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var name: String = "result_worst-%dx%d.png" % [image.get_width(), image.get_height()]
	image.save_png(_out.path_join(name))
	print("result_capture: ", name)
	_harness.dispose()
	get_tree().quit()


func _wire() -> void:
	var screen: ResultScreen = _main.get_node("Hud/ResultScreen")
	_harness = AdServiceHarness.new()
	var service: Node = _harness.make(true)
	service.fake_auto_close = false
	add_child(service)
	var flow: FakeFlow = FakeFlow.new()
	add_child(flow)
	flow.runner = _main.get_node("MatchRunner")
	flow.setup = MatchSetup.new()
	flow.setup.mission_id = &"c1m1"
	flow.mission = MissionDef.new()
	flow.mission.id = &"c1m1"
	flow.summary = MatchSummary.new()
	flow.summary.captives_rescued = 2
	flow.next = MissionDef.new()
	flow.next.id = &"c1m2"
	var audio: Node = FakeAudio.new()
	add_child(audio)
	screen.flow = flow
	screen.audio = audio
	screen.rank_xp = PackedInt32Array(RANKS)
	var progression: Node = ProgressionScript.new()
	add_child(progression)
	progression.bind(_harness.save_service(), null)
	var summary: MatchSummary = MatchSummary.new()
	summary.outcome = MatchSummary.OUTCOME_WIN
	summary.level = &"normal"
	flow.award = progression.award_match(summary)
	screen.progression = progression
	screen.offer.use_service(service)
