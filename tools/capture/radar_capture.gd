extends Node
## Developer tool (plan row P842, ADR 0062 section 3): PNG shots of the radar scope's three dark
## faces, the full map folding when the radar goes off, and the economy card's low-power lines, for
## Michael's look gate. Not part of the game. It opens Kestrel Flats (Derrick League; player 1 has
## no radar building at the start, so the NONE face is the real one), pauses the match and writes
## the local player's `radar_state` and `radar_dark_until` of the published snapshot by hand for the
## other two faces (as the capture would after a power dip or a Dusk Array).
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2400x912 --path . \
##     res://tools/capture/radar_capture.tscn -- --out=<dir> --profile=web_phone_small
## Profiles (the numbers of `tests/support/ui_profiles.gd`): web_phone_small (2400 x 912, the
## shortest phone screen), web_phone_portrait (1080 x 2100, the smallest upright), android_6in
## (2400 x 1080) and android_6in_portrait (1080 x 2400). Writes `<profile>-<shot>.png` for none,
## low, blackout, folded (the open map before and after the radar went off) and card.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const OPPONENT: String = "res://data/ai/dummy_renew.tres"
const OUT_ARG: String = "--out="
const PROFILE_ARG: String = "--profile="
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 8  ## Frames between a change and its shot.
const RING_LEFT: int = 100  ## Ticks of blackout left in the BLACKOUT shot.

var _out: String = ""
var _profile: String = "android_6in"
var _main: Node
var _frames: int = 0
var _steps: Array[Callable] = []
var _step: int = 0
var _wait: int = 0
var _state: int = Radar.State.NONE  ## What every frame writes into the snapshot.
var _until: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(PROFILE_ARG):
			_profile = arg.trim_prefix(PROFILE_ARG)
	if _out.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("radar_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	UiScale.set_override(_metrics(_profile))
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = load(SCENARIO)
	var opponents: Array[AiDef] = [load(OPPONENT) as AiDef]
	runner.opponents = opponents
	add_child(_main)
	_steps = [_none, _low, _blackout, _folded_open, _folded, _card]


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	if _frames == SETTLE_FRAMES:
		runner.paused = true
	var stepped: bool = _wait == 0
	if stepped:
		var shot: String = _steps[_step].call()
		set_meta(&"shot", shot)
		_wait = SHOT_FRAMES
	var snap: MatchSnapshot = runner.snapshot  # After the step: the HUD reads this frame's face.
	snap.radar_state[1] = _state
	snap.radar_dark_until[1] = _until
	if stepped:
		return
	_wait -= 1
	if _wait > 0:
		return
	var path: String = _out.path_join("%s-%s.png" % [_profile, get_meta(&"shot")])
	get_viewport().get_texture().get_image().save_png(path)
	print("radar_capture: wrote ", path)
	_step += 1
	if _step >= _steps.size():
		get_tree().quit()


func _none() -> String:
	_face(Radar.State.NONE, 0)
	return "none"


func _low() -> String:
	_face(Radar.State.LOW_POWER, 0)
	return "low"


## A third of the ring drained: a blackout of 150 ticks with 100 left.
func _blackout() -> String:
	_face(Radar.State.BLACKOUT, 0)
	var scope: RadarScope = _hud().find_child("RadarScope", true, false) as RadarScope
	scope.set(&"_dark_span", RING_LEFT + 50)
	_until = _snap().tick + RING_LEFT
	return "blackout"


## The full map open while the radar works, the moment before it goes off.
func _folded_open() -> String:
	_face(Radar.State.ON, 0)
	_hud_state().open(HudState.Unfold.RADAR)
	return "folded-before"


## The radar goes off (low power): the open map folds, the face shows.
func _folded() -> String:
	_face(Radar.State.LOW_POWER, 0)
	return "folded-after"


## The economy card on low power: its two lines (production, defences and radar).
func _card() -> String:
	_face(Radar.State.LOW_POWER, 0)
	_snap().power_used[1] = _snap().power_made[1] + 30  # Used above made: low power.
	_hud_state().open(HudState.Unfold.ECONOMY)
	return "card"


func _face(state: int, until: int) -> void:
	_state = state
	_until = until


func _snap() -> MatchSnapshot:
	return (_main.get_node("MatchRunner") as MatchRunner).snapshot


func _hud() -> Node:
	return _main.get_node("Hud")


func _hud_state() -> HudState:
	return (_main.get_node("Hud/HudStateFeed") as HudStateFeed).state


## The numbers of `tests/support/ui_profiles.gd`'s profile `name`.
func _metrics(name: String) -> UiMetrics:
	match name:
		"web_phone_small":
			return UiMetrics.create("Web", 288, 3.0, 912.0 / 720.0, Vector2i(2400, 912), Rect2i())
		"web_phone_portrait":
			return UiMetrics.create("Web", 288, 3.0, 1.5, Vector2i(1080, 2100), Rect2i())
		"android_6in_portrait":
			return UiMetrics.create("Android", 420, 1.0, 1.5, Vector2i(1080, 2400), Rect2i())
		_:
			return UiMetrics.create("Android", 420, 1.0, 1.5, Vector2i(2400, 1080), Rect2i())
