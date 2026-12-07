extends Node
## Developer tool (plan row P281): PNG shots of the repair rows of the art gallery's Life page for
## Michael's look check. Not part of the game: it lives under `tools/capture/`, which every export
## preset leaves out. It opens the gallery, turns to the Life page, scrolls to the repair rows and
## steps every stage's demo clock to the same moments, saving the frame at each. Without `--out` it
## saves nothing, so the scene scan can open it.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2560x1440 --path . \
##     res://tools/capture/repair_capture.tscn -- --out=<dir> [--tag=now] [--reduced]
## 2560 x 1440 is the 1280 x 720 base at a device scale of 2 (1440 x 2560 for portrait). Writes
## `<tag>-<moment>.png` for each of the moments below, in ms of the demo clock.

const GALLERY: String = "res://scenes/dev/art_gallery.tscn"
const LIFE_PAGE: int = 7
const OUT_ARG: String = "--out="
const TAG_ARG: String = "--tag="
const REDUCED_ARG: String = "--reduced"
const SCROLL_ARG: String = "--scroll="  ## Px more, to bring the lower rows up.
## The moments, in ms of the clock: the weld burst mid-flicker and the drone out, the drone
## hovering, the drone flying back, a medic's glow at its fullest.
const MOMENTS: Dictionary[String, int] = {
	"t0250": 250,
	"t0400": 400,
	"t0900": 900,
	"t1450": 1450,
	"t2300": 2300,
	"t3600": 3600,
}
const SETTLE_FRAMES: int = 6

var _out: String = ""
var _tag: String = "now"
var _reduced: bool = false
var _scroll_by: int = 0
var _gallery: Control = null
var _stages: Array[RepairStage] = []
var _clock: float = 0.0
var _frames: int = 0
var _moment: int = 0
var _waiting: int = 0
var _names: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(TAG_ARG):
			_tag = arg.trim_prefix(TAG_ARG)
		elif arg.begins_with(SCROLL_ARG):
			_scroll_by = int(arg.trim_prefix(SCROLL_ARG))
		elif arg == REDUCED_ARG:
			_reduced = true
	if _out.is_empty():
		print("repair_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_names = MOMENTS.keys()
	_gallery = (load(GALLERY) as PackedScene).instantiate() as Control
	add_child(_gallery)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 2:
		for step: int in LIFE_PAGE:
			_gallery.get_node("%PageButton").pressed.emit()
	elif _frames == 4:
		_find_stages()
		var scroll: ScrollContainer = _gallery.get_node("LifePage/Scroll")
		var weld: Control = _gallery.get_node("LifePage/Scroll/Rows/RowRepairWeld")
		scroll.scroll_vertical = int(weld.position.y) - 210 + _scroll_by
	if _stages.is_empty():
		return
	if _waiting > 0:
		_waiting -= 1
		if _waiting == 0:
			_save()
		return
	var name: String = _names[_moment]
	_step_to(float(MOMENTS[name]))
	_waiting = SETTLE_FRAMES


func _find_stages() -> void:
	for node: Node in _gallery.find_children("*", "RepairStage", true, false):
		var stage: RepairStage = node as RepairStage
		stage.set_process(false)  # The tool steps the clock, so every shot is at a known time.
		stage.life.reduced = _reduced
		_stages.append(stage)


func _step_to(ms: float) -> void:
	for stage: RepairStage in _stages:
		stage.advance(maxf(ms - _clock, 0.0))
	_clock = maxf(ms, _clock)


func _save() -> void:
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s-%s.png" % [_out, _tag, _names[_moment]]
	image.save_png(path)
	print("repair_capture: saved ", path)
	_moment += 1
	if _moment >= _names.size():
		get_tree().quit()
