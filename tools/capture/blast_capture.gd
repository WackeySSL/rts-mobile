extends Node
## Developer tool (plan row P773): PNG shots of a blast's fireball over its smoke for Michael's look
## check, one case per blast kind at a few ages. Not part of the game: it lives under
## `tools/capture/`, which every export preset leaves out. It starts a skirmish, pauses it, puts a
## burst of the case's width on the ground beside a unit of player 1 (its sight shows the spot),
## and saves the frame at each age; the layer's clock is the tool's, so the ages are exact. The
## widths are the game's: a vehicle's death and a flyer's crash BURST_PX, a mine blast the circle
## of the mine weapon's `blast_milli`, a splash the circle of SPLASH_MILLI (ADR 0064 section 8),
## a rupture the circle of the roster's rupture radius. Without `--out` it starts no match and
## saves nothing, so the scene scan can open it.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2560x1440 --path . \
##     res://tools/capture/blast_capture.tscn -- --out=<dir> [--tag=land] [--before]
## 2560 x 1440 is the 1280 x 720 base at a device scale of 2; pass 1440x2560 for portrait. Writes
## `<tag>-<case>-<age>ms.png`. `--before` draws no fireball (its alpha 0): the look before P773.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const MINE_WEAPON: String = "res://data/weapons/shot_charge.tres"
const OUT_ARG: String = "--out="
const TAG_ARG: String = "--tag="
const BEFORE_ARG: String = "--before"
const SETTLE_FRAMES: int = 20
const SHOT_FRAMES: int = 6
const ZOOM: float = 1.0
const ORIGIN: Vector2i = Vector2i(20, 30)
## The blast's spot, in milli-tiles: two tiles east of the spotter.
const SPOT: Vector2i = Vector2i(22500, 30500)
const SPOTTER: String = "harvester"
## The splash of an IMPACT for the shot (the hook is dormant in the shipped rules).
const SPLASH_MILLI: int = 1500
const CASES: Array[String] = ["vehicle", "flyer", "mine", "splash", "rupture"]
const AGES_MS: Array[int] = [0, 100, 250, 450]
## Each case is born this far after the last one, so the earlier bursts are gone.
const CASE_GAP_MS: int = 20000

var _out: String = ""
var _tag: String = "land"
var _main: Node
var _frames: int = 0
var _case: int = 0
var _age: int = 0
var _wait: int = 0
var _born_ms: int = 0
var _now_ms: int = 0
var _before: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(TAG_ARG):
			_tag = arg.trim_prefix(TAG_ARG)
		elif arg == BEFORE_ARG:
			_before = true
	if _out.is_empty():
		print("blast_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	var scenario: ScenarioDef = (load(SCENARIO) as ScenarioDef).duplicate()
	var spawns: Array[SpawnDef] = scenario.spawns.duplicate()
	spawns.append(_spawn(1, SPOTTER, ORIGIN))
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
		_effects().clock = func() -> int: return _now_ms
		if _before:
			var life: LifeSettings = _effects()._life().duplicate()
			life.fireball_alpha = 0.0
			_effects().life = life
		_pose()
		_start_case()
		return
	if _wait > 0:
		_wait -= 1
		if _wait > 0:
			return
		var name: String = "%s-%s-%03dms.png" % [_tag, CASES[_case], AGES_MS[_age]]
		var path: String = _out.path_join(name)
		get_viewport().get_texture().get_image().save_png(path)
		print("blast_capture: wrote ", path)
		_age += 1
		if _age >= AGES_MS.size():
			_age = 0
			_case += 1
			if _case >= CASES.size():
				get_tree().quit()
				return
			_start_case()
		_now_ms = _born_ms + AGES_MS[_age]
		_wait = SHOT_FRAMES


## Pushes the burst of the current case at the spot, born now on the tool's clock.
func _start_case() -> void:
	_born_ms = (_case + 1) * CASE_GAP_MS
	_now_ms = _born_ms
	var effects: EffectsLayer = _effects()
	var ground: Vector2 = effects._lifted(Vector2(SPOT), 0.0)
	var kind: String = CASES[_case]
	if kind == "flyer":
		effects.burst_at(ground)  # The landing of a falling flyer (AirLayer's call).
	else:
		var width: float = _width(kind)
		if width <= 0.0:
			set_process(false)  # The run is quitting: no shot of a burst with no size.
			return
		effects._push(EffectsLayer.Kind.BURST, _now_ms, ground, Vector2.ZERO, width)
	_now_ms = _born_ms + AGES_MS[_age]
	_wait = SHOT_FRAMES


func _width(kind: String) -> float:
	if kind == "mine":
		var blast: int = (load(MINE_WEAPON) as WeaponDef).blast_milli
		return 2.0 * IsoProjection.ellipse_px(blast).x
	if kind == "splash":
		return 2.0 * IsoProjection.ellipse_px(SPLASH_MILLI).x
	if kind == "rupture":
		var radius: int = StrikeLandings.rupture_radius(_runner().snapshot)
		if radius <= 0:
			print("blast_capture: the roster has no rupture")
			get_tree().quit(1)
			return 0.0
		return 2.0 * IsoProjection.ellipse_px(radius).x
	return EffectsLayer.BURST_PX


func _pose() -> void:
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(ZOOM, ZOOM)
	camera.centre_on(IsoProjection.ground_to_px(SPOT.x, SPOT.y) - Vector2(0.0, 40.0))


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
