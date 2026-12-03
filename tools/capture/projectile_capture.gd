extends Node
## Developer tool (plan row P880): PNG shots of a weapon's shot in flight at zoom 1 and 0.75 for
## Michael's look check. Not part of the game: it lives under `tools/capture/`, which every export
## preset leaves out. One attacker fires at an unarmed harvester (TARGET) on open ground, so nothing
## fires back; the tool pauses the match when the shot has flown a chosen number of ticks, centres
## the camera on it and saves the frame. Without `--out` it starts no match and saves nothing, so
## the scene scan can open it.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2560x1440 --path . \
##     res://tools/capture/projectile_capture.tscn -- --out=<dir> --case=<name> [--tag=now]
## Cases: breaker, wildcatter, tank, heavy, artillery, turret. 2560 x 1440 is the 1280 x 720 base at
## a device scale of 2. Writes `<tag>-<case>-<phase>-<zoom>.png` for the phases `launch` and `mid`.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const OUT_ARG: String = "--out="
const CASE_ARG: String = "--case="
const TAG_ARG: String = "--tag="
const ZOOMS: Array[float] = [1.0, 0.75]
const SETTLE_FRAMES: int = 20
const SHOT_FRAMES: int = 8
const TICK_GUARD: int = 600
const ORIGIN: Vector2i = Vector2i(20, 30)
## The target of every case: unarmed, so the attacker's shot is the only one in the air.
const TARGET: String = "harvester"
## Case -> [attacker unit, gap in tiles, ticks in flight at the "mid" shot].
const CASES: Dictionary[String, Array] = {
	"breaker": ["renew_rocket", 3, 7],
	"wildcatter": ["rocket_squad", 3, 6],
	"tank": ["light_tank", 3, 3],
	"heavy": ["heavy_tank", 3, 3],
	"artillery": ["artillery", 6, 12],
	"turret": ["defence_turret", 3, 4],
	# P886 proof cases (proof branch only): an AA gun shoots a drone, and a fighter (air to air, hitscan, so the
	# frame is taken on the tick of its SHOT, the tracer at full alpha) shoots the other faction's fighter.
	"aa": ["fossil_aa", 3, 4, "fossil_drone"],
	"aa_renew": ["renew_aa", 3, 4, "fossil_drone"],
	"fighter": ["fossil_fighter", 3, 1, "renew_fighter", true],
	"fighter_renew": ["renew_fighter", 3, 1, "fossil_fighter", true],
}

var _out: String = ""
var _tag: String = "now"
var _case: String = "breaker"
var _main: Node
var _frames: int = 0
var _phase: int = 0  ## 0 launch, 1 mid.
var _flight: int = 0
var _wait: int = 0
var _shot_name: String = ""
var _at: Vector2 = Vector2.ZERO
var _step: int = 0
var _guard: int = 0
var _ordered: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(CASE_ARG):
			_case = arg.trim_prefix(CASE_ARG)
		elif arg.begins_with(TAG_ARG):
			_tag = arg.trim_prefix(TAG_ARG)
	if _out.is_empty() or not CASES.has(_case):
		print("projectile_capture: pass --out=<dir> --case=<name> after -- to save the shots")
		set_process(false)
		return
	var plan: Array = CASES[_case]
	var gap: int = plan[1]
	var scenario: ScenarioDef = (load(SCENARIO) as ScenarioDef).duplicate()
	var spawns: Array[SpawnDef] = scenario.spawns.duplicate()
	spawns.append(_spawn(1, plan[0], ORIGIN))
	var target: String = plan[3] if plan.size() > 3 else TARGET
	spawns.append(_spawn(2, target, ORIGIN + Vector2i(gap, -gap)))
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
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var path: String = _out.path_join("%s-%s-%s.png" % [_tag, _case, _shot_name])
			get_viewport().get_texture().get_image().save_png(path)
			print("projectile_capture: wrote ", path)
			_step += 1
			if _step >= ZOOMS.size():
				_step = 0
				_phase += 1
				_flight = 0
				_guard = 0
				if _phase > 1:
					get_tree().quit()
		return
	if _step == 0 and not _advance():
		return
	_pose(ZOOMS[_step])


## Runs one tick per frame (so the layer's trail fills) until the shot has flown the ticks this
## phase wants; true when it has. Fails the run when no shot flies.
func _advance() -> bool:
	var want: int = 1 if _phase == 0 else int(CASES[_case][2])
	if _flight >= want:
		return true
	_runner().run_ticks(1)
	_guard += 1
	if _guard > TICK_GUARD:
		print("projectile_capture: no shot after %d ticks" % _guard)
		get_tree().quit(1)
		return false
	var snap: MatchSnapshot = _runner().snapshot
	if CASES[_case].size() > 4:  # Hitscan: the frame of the tick that holds a SHOT event.
		return _shot_frame(snap, want)
	var slot: int = _live_slot(snap)
	if slot < 0:
		_flight = 0
		return false
	_flight += 1
	_at = IsoProjection.ground_to_px(snap.proj_x[slot], snap.proj_y[slot])
	return _flight >= want


## Fighters do not pick targets by themselves: the first call orders the attack.
func _order_attack(snap: MatchSnapshot) -> void:
	if _ordered:
		return
	var mine: int = -1
	var theirs: int = -1
	for row: int in snap.unit_id.size():
		var type_id: String = String(snap.type_ids[snap.type_index[row]])
		if snap.owner[row] == 1 and type_id == CASES[_case][0]:
			mine = snap.unit_id[row]
		elif snap.owner[row] == 2 and type_id == CASES[_case][3]:
			theirs = snap.unit_id[row]
	if mine >= 0 and theirs >= 0:
		CommandQueue.submit(Command.attack(1, PackedInt32Array([mine]), theirs))
		_ordered = true


func _shot_frame(snap: MatchSnapshot, want: int) -> bool:
	_order_attack(snap)
	for at: int in range(0, snap.events.size(), World.EVENT_STRIDE):
		if snap.events[at] != World.Event.SHOT:
			continue
		var from: Vector2 = IsoProjection.ground_to_px(snap.events[at + 2], snap.events[at + 3])
		var to: Vector2 = IsoProjection.ground_to_px(snap.events[at + 6], snap.events[at + 7])
		_at = from.lerp(to, 0.5)
		_flight = want
		return true
	_flight = 0
	return false


func _live_slot(snap: MatchSnapshot) -> int:
	for slot: int in snap.proj_id.size():
		if snap.proj_id[slot] != 0 and snap.proj_id[slot] == snap.prev_proj_id[slot]:
			return slot
	return -1


func _pose(zoom: float) -> void:
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(zoom, zoom)
	camera.centre_on(_at - Vector2(0.0, 14.0))
	_shot_name = "%s-zoom%03d" % ["launch" if _phase == 0 else "mid", int(round(zoom * 100.0))]
	_wait = SHOT_FRAMES


func _runner() -> MatchRunner:
	return _main.get_node("MatchRunner") as MatchRunner


func _spawn(owner: int, unit: String, tile: Vector2i) -> SpawnDef:
	var made: SpawnDef = SpawnDef.new()
	made.owner = owner
	made.unit = load("res://data/units/%s.tres" % unit)
	made.count = 1
	made.origin_tile = tile
	return made
