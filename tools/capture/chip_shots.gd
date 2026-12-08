extends Node
## Developer tool (plan row NS20, proof only): the real pause menu over the real battle scene, at
## the floor of ADR 0066 (640x360 dp sideways, 360x640 dp upright) at 2x, with a consenting fake
## AdService so the foot banner shows where it fits. Not part of the game: `tools/capture/` is left
## out of every export.
##   xvfb-run -a -s "-screen 0 1280x1280x24" godot --rendering-driver opengl3 \
##     --resolution 1280x720 --path . res://tools/capture/pause_capture.tscn -- --out=<dir>
## (add `--mission` for mission c1m1's card, and `--ticker` to catch a long line mid-run).

const MISSION_SCENARIO: String = "res://data/scenarios/mission_c1m1.tres"
const DPI_2X: int = 320  ## 2 window px per dp, as the NS5 mockups.
const SETTLE: int = 30


class FlowStub:
	extends Node
	var runner: MatchRunner = null
	var setup: MatchSetup = null

	func current_runner() -> MatchRunner:
		return runner

	func current_setup() -> MatchSetup:
		return setup


var _out: String = ""
var _mission: bool = false
var _ticker: bool = false  ## Wait until a long objective line is mid-run (`--ticker`).
var _opened_ms: int = 0
var _music_off: bool = false  ## Switch the Music chip off before the shot (`--music-off`).
var _frames: int = 0
var _main: Node
var _harness: AdServiceHarness


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_out = arg.trim_prefix("--out=") if arg.begins_with("--out=") else _out
		_mission = _mission or arg == "--mission"
		_ticker = _ticker or arg == "--ticker"
		_music_off = _music_off or arg == "--music-off"
	var key: String = OS.get_environment("SHOT_PROFILE")
	var profiles: GDScript = load("res://tests/support/ui_profiles.gd")
	var metrics: UiMetrics = profiles.smallest_phone()[StringName(key)]
	get_window().size = metrics.window_size
	UiScale.set_override(metrics)
	# The menu registers the routes before any match (MenuRoot); a battle opened directly has
	# none, and its Settings would show disabled.
	if not MenuRoutes.shared.has(MenuRoutes.SETTINGS):
		MenuRoutesDefaults.register(MenuRoutes.shared)
	_main = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner")
	runner.scenario = load(MISSION_SCENARIO if _mission else DevRoutes.SKIRMISH_DERRICK)
	var opponents: Array[AiDef] = [load(DevRoutes.DUMMY_RENEW) as AiDef]
	runner.opponents = opponents
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		var menu: PauseMenu = _main.get_node("Hud/PauseMenu")
		_harness = AdServiceHarness.new()
		var service: Node = _harness.make(true)
		service.fake_auto_close = false
		add_child(service)
		menu.ad_service = service
		if _mission:
			var stub: FlowStub = FlowStub.new()
			add_child(stub)
			stub.runner = _main.get_node("MatchRunner")
			stub.setup = MatchSetup.new()
			stub.setup.mission_id = &"c1m1"
			menu.menu_flow = stub
		_main.get_node("Hud/EconomyPill").menu_pressed.emit()
		_opened_ms = Time.get_ticks_msec()
		if _music_off:
			(menu.find_child("MusicButton", true, false) as Button).pressed.emit()
	if _frames < SETTLE:
		return
	# The running line holds 1.5 s, then runs: 2.6 s after opening it is about 1 s into its run.
	if _ticker and Time.get_ticks_msec() - _opened_ms < 2600:
		return
	var hold: String = OS.get_environment("SHOT_HOLD")
	if hold != "" and _frames == SETTLE:
		# The look a finger down draws: the chip's own theme `pressed` box (proof only).
		var chip: Button = _main.get_node("Hud/PauseMenu").find_child(hold, true, false) as Button
		chip.add_theme_stylebox_override(&"normal", chip.get_theme_stylebox(&"pressed"))
		return
	if hold != "" and _frames < SETTLE + 3:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var name: String = (
		"chips-%s-%s.png" % [OS.get_environment("SHOT_PROFILE"), OS.get_environment("SHOT_TAG")]
	)
	image.save_png(_out.path_join(name))
	print("pause_capture: ", name)
	var menu_now: PauseMenu = _main.get_node("Hud/PauseMenu")
	for node: Node in menu_now.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if not button.is_visible_in_tree() or button.text.is_empty():
			continue
		var font: Font = button.get_theme_font(&"font")
		var fsize: int = button.get_theme_font_size(&"font_size")
		var word: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var box: StyleBox = button.get_theme_stylebox(&"normal")
		var inner: float = button.size.x - box.get_minimum_size().x
		print("WORD %s '%s' word=%.1f inner=%.1f %s" % [button.name, button.text, word, inner, "CUT" if word > inner + 0.5 else "ok"])
	_harness.dispose()
	get_tree().quit()
