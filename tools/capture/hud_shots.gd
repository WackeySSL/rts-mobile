extends Node
## Developer tool (plan row P619): PNG shots of the battle HUD in the Treadline look for Michael's
## phone check (P620). Not part of the game. It drives the real main scene through the HUD walk of
## `tests/ui/support/hud_walk.gd` (battle, the drawer, placement, the command bar, the pinned full
## map, pause, the strike aim) on device profiles, sideways and turned upright in every state, plus
## the economy card, and saves the viewport after each state as a PNG:
##   xvfb-run -a godot --rendering-driver opengl3 --path . res://tools/capture/hud_shots.tscn \
##     -- --out=<dir> [--only=<part of a profile name>]
## The profiles (`PAIRS`): the reviewer's phone (a 915 x 412 browser viewport at a device pixel
## ratio of 2, so the shots are 2x: 1830 x 824 and 824 x 1830) and the smallest supported phone
## (640 x 360 dp at 3 window px per dp: 1920 x 1080 and 1080 x 1920), also with its 32 dp camera
## cutout (`smallest_cut`). It needs a checkout: the walk
## and gdUnit4's suite node (which the walk takes for its frames and its window) are loaded by path
## at run time, never preloaded, because the export filter leaves `tests/` and `addons/gdUnit4/`
## out. The PNGs go to `--out` and are never committed.

const WALK_PATH: String = "res://tests/ui/support/hud_walk.gd"
const PROFILES_PATH: String = "res://tests/support/ui_profiles.gd"
const MENU_RIG_PATH: String = "res://tests/support/menu_rig.gd"
const SUITE_PATH: String = "res://addons/gdUnit4/src/GdUnitTestSuite.gd"
const OUT_ARG: String = "--out="
const ONLY_ARG: String = "--only="
## Each profile and its twin held the other way, by name: `review_phone()` or `by_name`.
const PAIRS: Array[Array] = [
	[&"review_phone", &"review_phone_portrait"],
	[&"smallest", &"smallest_portrait"],
	[&"smallest_cut", &"smallest_cut_portrait"],
]

var _out: String = ""
var _only: String = ""
var _suite: Node
var _walk: GDScript
var _profiles: GDScript
var _prefix: String = ""
var _failures: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(ONLY_ARG):
			_only = arg.trim_prefix(ONLY_ARG)
	if _out.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("hud_shots: pass --out=<dir> after -- to save the shots")
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()
	for line: String in _failures:
		printerr("hud_shots: ", line)
	get_tree().quit(1 if not _failures.is_empty() else 0)


func _run() -> void:
	var suite_script: GDScript = load(SUITE_PATH) as GDScript
	_walk = load(WALK_PATH) as GDScript
	_profiles = load(PROFILES_PATH) as GDScript
	var menu_rig: GDScript = load(MENU_RIG_PATH) as GDScript
	if suite_script == null or _walk == null or _profiles == null or menu_rig == null:
		_failures.append("the walk, the profiles or gdUnit4 are missing: run from a checkout")
		return
	_suite = suite_script.new() as Node
	add_child(_suite)
	menu_rig.begin()
	for pair: Array in PAIRS:
		if not _only.is_empty() and not String(pair[0]).contains(_only):
			continue
		var metrics: UiMetrics = _metrics(pair[0])
		var turned: UiMetrics = _metrics(pair[1])
		for walk: StringName in [&"walk_battle", &"walk_aim"]:
			_prefix = String(pair[0])
			var main: Node2D = await _walk.open(_suite, Vector2i.ZERO, metrics, turned)
			await _walk.call(walk, _suite, main, _shoot)
			main.free()
			await get_tree().process_frame
		for index: int in 2:
			_prefix = String(pair[index])
			var held: UiMetrics = metrics if index == 0 else turned
			var main: Node2D = await _walk.open(_suite, Vector2i.ZERO, held)
			await _walk.frames(_suite)
			await _walk.tap(_suite, _walk.hud(main, "CreditsTap"))
			await _walk.frames(_suite)
			await _save("economy card")
			main.free()
			await get_tree().process_frame
	menu_rig.end()
	UiScale.clear_override()


## The walk's visit, called without an await: the walk has let the state draw, so the frame on
## screen is the state's. A turned state is the twin's shot.
func _shoot(label: String, _main: Node2D) -> void:
	_save_now(label)


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	_save_now(label)


func _save_now(label: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()
	var file: String = "%s-%s.png" % [_prefix, label.replace(" ", "-")]
	var path: String = _out.path_join(file)
	if image.save_png(path) != OK:
		_failures.append("could not save %s" % path)
		return
	print("hud_shots: ", file, " ", image.get_size())


func _metrics(profile_name: StringName) -> UiMetrics:
	var review: Dictionary = _profiles.review_phone()
	if review.has(profile_name):
		return review[profile_name]
	return _profiles.by_name(profile_name)
