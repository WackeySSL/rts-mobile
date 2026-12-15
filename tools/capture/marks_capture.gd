extends Node
## Developer tool (plan row P753): PNG shots of a bomb's blast and crater and of shell scorches for
## Michael's look check. Not part of the game: it lives under `tools/capture/`, which every export
## preset leaves out. It starts a skirmish, pauses it beside a unit of player 1 (its sight shows the
## spot) and hands `EffectsLayer` the events a tick would: a bomber's SHOT of `drillhead_bombs` at
## the spot (the bomb falls, then blasts and leaves its crater), then, a tick later, shell IMPACTs
## of `tank_cannon` round it (dust, a flash and a scorch each). The layer's clock is the tool's, so
## the ages are exact. Without `--out` it starts no match and saves nothing, so the scene scan can
## open it.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2560x1440 --path . \
##     res://tools/capture/marks_capture.tscn -- --out=<dir> [--tag=land] [--highland]
## `--highland` plays it on the Highland showcase's central plateau (ADR 0055): the marks lie on
## the plateau top in the sorted world (P753's lifted rings).
## 2560 x 1440 is the 1280 x 720 base at a device scale of 2; pass 1440x2560 for portrait. Writes
## `<tag>-<case>-<age>ms.png` for the cases `bomb` and `scorch`.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const HIGHLAND: String = "res://data/scenarios/skirmish_highland_showcase.tres"
const HIGHLAND_ARG: String = "--highland"
## The plateau's middle cell of the Highland showcase (`highland_showcase.gd`'s `plateau`).
const PLATEAU_SPOT: Vector2i = Vector2i(27500, 27500)
const OUT_ARG: String = "--out="
const TAG_ARG: String = "--tag="
const SETTLE_FRAMES: int = 20
const SHOT_FRAMES: int = 6
const ZOOM: float = 1.0
## The target, in milli-tiles: two tiles east of the spotter; the bomber passes north-west of it.
const SPOT: Vector2i = Vector2i(22500, 30500)
const BOMBER_FROM: Vector2i = Vector2i(-2000, -1500)  ## The bomber's offset from the target.
const SPOTTER_FROM: Vector2i = Vector2i(-2, 0)  ## The spotter's tile, from the target's.
const SPOTTER: String = "harvester"
const BOMB: StringName = &"drillhead_bombs"
const SHELL: StringName = &"tank_cannon"
## The shells' landings round the spot, milli-tiles from it.
const SHELLS: Array[Vector2i] = [
	Vector2i(-1400, -300),
	Vector2i(-700, 900),
	Vector2i(300, -1200),
	Vector2i(1200, 600),
	Vector2i(1600, -900),
	Vector2i(-300, 1700),
	Vector2i(2100, 1300),
	Vector2i(-1900, 800),
]
const CASES: Array[String] = ["bomb", "scorch"]
const AGES_MS: Dictionary[String, Array] = {
	"bomb": [0, 250, 450, 600, 900, 2000],
	"scorch": [0, 400, 5000],
}
## Each case's tick is this many ticks after the last, so its own events are born later.
const CASE_TICKS: int = 150

var _out: String = ""
var _tag: String = "land"
var _main: Node
var _frames: int = 0
var _case: int = 0
var _age: int = 0
var _wait: int = 0
var _age_ms: int = 0
var _spot: Vector2i = SPOT


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(TAG_ARG):
			_tag = arg.trim_prefix(TAG_ARG)
		elif arg == HIGHLAND_ARG:
			_spot = PLATEAU_SPOT
	if _out.is_empty():
		print("marks_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	var path: String = HIGHLAND if _spot == PLATEAU_SPOT else SCENARIO
	var scenario: ScenarioDef = (load(path) as ScenarioDef).duplicate()
	var spawns: Array[SpawnDef] = scenario.spawns.duplicate()
	spawns.append(_spawn(1, SPOTTER, Vector2i(_spot.x / 1000, _spot.y / 1000) + SPOTTER_FROM))
	scenario.spawns = spawns
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = scenario
	runner.tick_mode = MatchRunner.TickMode.SYNC
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	if _frames == SETTLE_FRAMES:
		_runner().paused = true
		var snap: MatchSnapshot = _runner().snapshot
		_effects().clock = func() -> int: return int(LifeClock.tick_ms(snap.tick)) + _age_ms
		_pose()
		_start_case()
		return
	if _wait > 0:
		_wait -= 1
		if _wait > 0:
			return
		var ages: Array = AGES_MS[CASES[_case]]
		var name: String = "%s-%s-%04dms.png" % [_tag, CASES[_case], ages[_age]]
		var path: String = _out.path_join(name)
		get_viewport().get_texture().get_image().save_png(path)
		print("marks_capture: wrote ", path)
		_age += 1
		if _age >= ages.size():
			_age = 0
			_case += 1
			if _case >= CASES.size():
				get_tree().quit()
				return
			_start_case()
			return
		_age_ms = ages[_age]
		_wait = SHOT_FRAMES


## Hands the layer the current case's events on a tick of its own, at age 0.
func _start_case() -> void:
	var snap: MatchSnapshot = _runner().snapshot
	snap.tick += CASE_TICKS
	_age_ms = 0
	var events: PackedInt32Array = PackedInt32Array()
	if CASES[_case] == "bomb":
		var weapon: int = _weapon(snap, BOMB)
		var from: Vector2i = _spot + BOMBER_FROM
		var shot: Array = [World.Event.SHOT, 9001, from.x, from.y, 0, weapon]
		events.append_array(PackedInt32Array(shot + [_spot.x, _spot.y]))
	else:
		var weapon: int = _weapon(snap, SHELL)
		for index: int in SHELLS.size():
			var at: Vector2i = _spot + SHELLS[index]
			events.append_array(
				PackedInt32Array([World.Event.IMPACT, 9100 + index, at.x, at.y, 0, weapon, 0, 0])
			)
	snap.events = events
	_effects()._on_ticked(snap.tick)
	_wait = SHOT_FRAMES


func _weapon(snap: MatchSnapshot, weapon_id: StringName) -> int:
	var weapon: int = snap.weapon_ids.find(weapon_id)
	if weapon < 0:
		print("marks_capture: the roster has no ", weapon_id)
		get_tree().quit(1)
	return weapon


func _pose() -> void:
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(ZOOM, ZOOM)
	var lift: float = float(_effects().world_sort.relief.lift_at(_spot.x, _spot.y))
	print("marks_capture: the spot's lift is %d px" % int(lift))
	camera.centre_on(IsoProjection.ground_to_px(_spot.x, _spot.y) - Vector2(0.0, 20.0 + lift))


func _runner() -> MatchRunner:
	return _main.get_node("MatchRunner") as MatchRunner


func _effects() -> EffectsLayer:
	return _main.get_node("EffectsLayer") as EffectsLayer


func _spawn(owner: int, unit: String, tile: Vector2i) -> SpawnDef:
	var made: SpawnDef = SpawnDef.new()
	made.owner = owner
	made.unit = load("res://data/units/%s.tres" % unit)
	made.count = 1
	made.origin_tile = tile
	return made
