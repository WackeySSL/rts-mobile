extends Node
## Developer and CI tool (plan row P780, ADR 0059 section 4): the draw calls of the perf arena on a
## real renderer, for CI's report. It opens the perf arena scene (`scenes/dev/perf_arena.tscn`) as
## the dev menu does, with `arena_kind` set, hides its card (the forecast leaves the HUD out), lets
## the match play `SETTLE_FRAMES` frames and then reads `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` for
## `--frames` frames (default `FRAMES`). It prints one line and quits:
##   `draw_calls: arena <kind> effects <full|reduced> | p95 <n> max <n> over <n> frames | forecast
##   <20>, <21> while a strike is aimed or in flight, <27> at worst (PerfBases; HUD hidden)`
## A count, not a timing: the card's own timing is not read. Report only; Mesa is not the phone's
## driver, so the phone card is the gate (Michael). `--reduced` sets the shared look's Reduced
## effects, as the menu does before a match.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path . \
##     res://tools/capture/draw_calls.tscn -- --report --arena=bases [--reduced] [--frames=600]
## Arenas: units (the seed-42 arena), bases, air, support. Without `--report` it does nothing, so
## the scene scan can open it. Not part of the game: `tools/capture/` is left out of every export
## preset.

const ARENA_SCENE: String = "res://scenes/dev/perf_arena.tscn"
const LIFE: String = "res://data/life_settings.tres"
const REPORT_ARG: String = "--report"
const ARENA_ARG: String = "--arena="
const FRAMES_ARG: String = "--frames="
const REDUCED_ARG: String = "--reduced"
const SETTLE_FRAMES: int = 120
## The tick an arena is played on to before the frames settle (0 when not listed): the support
## arena's mines lie from tick 275, Mend runs from 360 and the vehicles are repaired from about 500.
const START_TICK: Dictionary[String, int] = {"support": 540}
const FRAMES: int = 600
const ARENAS: Dictionary[String, String] = {
	"units": PerfBases.ARENA_UNITS,
	"bases": PerfBases.ARENA_BASES,
	"air": PerfBases.ARENA_AIR,
	"support": PerfBases.ARENA_SUPPORT,
}

var _arena: String = "units"
var _reduced: bool = false
var _frames: int = FRAMES
var _seen: int = 0
var _calls: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.has(REPORT_ARG):
		print("draw_calls: pass --report after -- to measure")
		set_process(false)
		return
	for arg: String in args:
		if arg.begins_with(ARENA_ARG):
			_arena = arg.trim_prefix(ARENA_ARG)
		elif arg.begins_with(FRAMES_ARG):
			_frames = maxi(arg.trim_prefix(FRAMES_ARG).to_int(), 1)
		elif arg == REDUCED_ARG:
			_reduced = true
	if not ARENAS.has(_arena):
		print("draw_calls: unknown arena %s (units, bases, air or support)" % _arena)
		get_tree().quit(2)
		return
	(load(LIFE) as LifeSettings).reduced = _reduced  # The shared look, as the menu sets it.
	var arena: Node = (load(ARENA_SCENE) as PackedScene).instantiate()
	arena.arena_kind = ARENAS[_arena]
	add_child(arena)
	(arena.get_node("Hud") as CanvasLayer).visible = false
	var start: int = START_TICK.get(_arena, 0)
	if start > 0:
		var runner: MatchRunner = arena.runner
		runner.run_ticks(start - runner.snapshot.tick)
		print("draw_calls_start: arena %s at tick %d" % [_arena, runner.snapshot.tick])
	_calls.resize(_frames)


func _process(_delta: float) -> void:
	_seen += 1
	if _seen <= SETTLE_FRAMES:
		return
	var at: int = _seen - SETTLE_FRAMES - 1
	if at < _frames:
		_calls[at] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		return
	var sorted: PackedInt32Array = _calls.duplicate()
	sorted.sort()
	var p95: int = sorted[mini(ceili(0.95 * _frames) - 1, _frames - 1)]
	print(
		(
			(
				"draw_calls: arena %s effects %s | p95 %d max %d over %d frames | forecast %d, %d "
				+ "while a strike is aimed or in flight, %d at worst (PerfBases; HUD hidden)"
			)
			% [
				_arena,
				"reduced" if _reduced else "full",
				p95,
				sorted[_frames - 1],
				_frames,
				PerfBases.CALLS_FORECAST,
				PerfBases.CALLS_STRIKE,
				PerfBases.CALLS_WORST,
			]
		)
	)
	set_process(false)
	get_tree().quit(0)
