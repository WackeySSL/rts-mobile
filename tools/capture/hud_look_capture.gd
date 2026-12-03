extends Node
## Developer tool (plan row P609): PNG shots of the battle HUD's corners (the economy pill, the
## radar scope, the toast and BUILD) in a mission with a base and one without, for Michael's look
## gate. Not part of the game. It opens the mission, lets it settle, pauses it, raises the toast's
## "Can't deploy here" notice and gives BUILD a part-filled bar and a count, then writes one PNG.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2400x1080 --path . \
##     res://tools/capture/hud_look_capture.tscn -- --out=<dir> --profile=android_6in --mission=c1m1
## Profiles: android_6in (2400 x 1080) and android_6in_portrait (1080 x 2400). Writes
## `<profile>-<mission>.png`.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const MISSION: String = "res://data/missions/%s.tres"
const MenuFlowScript: GDScript = preload("res://game/ui/menu/menu_flow_service.gd")
const SETTLE_FRAMES: int = 45
const SHOT_FRAMES: int = 10

var _out: String = ""
var _profile: String = "android_6in"
var _mission: String = "c1m1"
var _main: Node
var _frames: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--profile="):
			_profile = arg.trim_prefix("--profile=")
		elif arg.begins_with("--mission="):
			_mission = arg.trim_prefix("--mission=")
	if _out.is_empty():
		print("hud_look_capture: pass --out=<dir> after -- to save the shot")
		set_process(false)
		return
	UiScale.set_override(_metrics(_profile))
	var def: MissionDef = load(MISSION % _mission) as MissionDef
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	MenuFlowScript.mission_setup(def).apply(_main.get_node("MatchRunner") as MatchRunner)
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == SETTLE_FRAMES:
		(_main.get_node("MatchRunner") as MatchRunner).paused = true
		var toast: AttackToast = _main.find_child("AttackToast", true, false) as AttackToast
		if toast != null:
			toast.notice(AttackToast.REFUSED_TEXT, 600000.0)
		var build: BuildButton = _main.find_child("BuildButton", true, false) as BuildButton
		if build != null:
			build.progress = 0.4
			build.count = 2
			build.queue_redraw()
	if _frames < SETTLE_FRAMES + SHOT_FRAMES:
		return
	var path: String = _out.path_join("%s-%s.png" % [_profile, _mission])
	get_viewport().get_texture().get_image().save_png(path)
	print("hud_look_capture: wrote ", path)
	get_tree().quit()


func _metrics(profile: String) -> UiMetrics:
	if profile == "android_6in_portrait":
		return UiMetrics.create("Android", 420, 1.0, 1.5, Vector2i(1080, 2400), Rect2i())
	return UiMetrics.create("Android", 420, 1.0, 1.5, Vector2i(2400, 1080), Rect2i())
