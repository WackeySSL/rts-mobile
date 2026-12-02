extends Node
## Developer tool (plan row P733): PNG shots of a lost mission's result with and without the
## rewarded retry (the ad ready and not ready), for Michael's look gate. Not part of the game. It
## opens mission c1m1, ends it as a loss and wires the result screen to the test suites' fake
## MenuFlow and a fake-mode AdService (no real ad is requested).
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2400x1080 --path . \
##     res://tools/capture/retry_capture.tscn -- --out=<dir> --profile=android_6in
## Profiles: android_6in (2400 x 1080) and android_6in_portrait (1080 x 2400). Writes
## `<profile>-with.png` and `<profile>-without.png`, and a 2x crop of the panel of each.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const MISSION: String = "res://data/missions/c1m1.tres"
const MenuFlowScript: GDScript = preload("res://game/ui/menu/menu_flow_service.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_menu_flow.gd")
const OUT_ARG: String = "--out="
const PROFILE_ARG: String = "--profile="
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 12

var _out: String = ""
var _profile: String = "android_6in"
var _main: Node
var _flow: FakeFlow
var _harness: AdServiceHarness
var _service: Node
var _frames: int = 0
var _shots: Array[String] = ["with", "without"]
var _shot: int = 0
var _wait: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(PROFILE_ARG):
			_profile = arg.trim_prefix(PROFILE_ARG)
	if _out.is_empty():
		print("retry_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	UiScale.set_override(_metrics(_profile))
	_open()


## A fresh service per shot: a loaded ad stays loaded, so "without" needs one that never filled.
func _open() -> void:
	_harness = AdServiceHarness.new()
	_service = _harness.make(true)
	AdServiceHarness.fake(_service).fill = _shots[_shot] == "with"
	add_child(_service)
	var def: MissionDef = load(MISSION) as MissionDef
	var setup: MatchSetup = MenuFlowScript.mission_setup(def)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	setup.apply(runner)
	_flow = FakeFlow.new()
	add_child(_flow)
	_flow.runner = runner
	_flow.setup = setup
	_flow.mission = def
	_flow.summary = MatchSummary.new()
	var screen: ResultScreen = _main.get_node("Hud/ResultScreen") as ResultScreen
	screen.flow = _flow
	add_child(_main)
	screen.retry_offer.use_service(_service)
	screen.offer.use_service(_service)
	_frames = 0


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	if _frames == SETTLE_FRAMES:
		runner.paused = true
		CommandQueue.submit(Command.surrender(_seat()))
		runner.run_ticks(2)
		print("retry_capture: end tick ", runner.snapshot.match_end_tick, " seat ", _seat())
		_wait = SHOT_FRAMES
		return
	_wait -= 1
	if _wait > 0:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var stem: String = "%s-%s" % [_profile, _shots[_shot]]
	image.save_png(_out.path_join(stem + ".png"))
	var screen: ResultScreen = _main.get_node("Hud/ResultScreen") as ResultScreen
	# The panel's rect in canvas units, scaled to the image's pixels.
	var scale: float = float(image.get_width()) / get_viewport().get_visible_rect().size.x
	var shown: Rect2 = screen.panel.get_global_rect().grow(8.0)
	var on_screen: Rect2 = Rect2(shown.position * scale, shown.size * scale)
	var rect: Rect2i = Rect2i(on_screen)
	rect = rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var crop: Image = image.get_region(rect)
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(_out.path_join(stem + "-crop2x.png"))
	print("retry_capture: wrote ", stem, " offered=", screen.retry_offer.is_offered())
	_main.free()
	_flow.free()
	_service.free()
	_harness.dispose()
	CommandQueue.clear()
	_shot += 1
	if _shot >= _shots.size():
		get_tree().quit()
		return
	_open()


func _seat() -> int:
	return (
		_flow.setup.local_seat
		if _flow.setup.local_seat != 0
		else _flow.runner.scenario.local_player
	)


func _metrics(profile: String) -> UiMetrics:
	if profile == "android_6in_portrait":
		return UiMetrics.create("Android", 420, 1.0, 1.5, Vector2i(1080, 2400), Rect2i())
	return UiMetrics.create("Android", 420, 1.0, 1.5, Vector2i(2400, 1080), Rect2i())
