class_name PerfHud
extends PanelContainer
## The perf card (plan P50a and P50a2; ADR 0012 section 4, ADR 0013 sections 3 and 15, ADR 0014):
## one run of `run_ticks` published ticks, the samples it takes on the main thread, `summary()` and
## the card that shows it (the card's text and the verdicts of a PerfGateDef are PerfCard's, P184).
## A run keeps one row per frame and one per published tick, read from `runner.snapshot` only (ADR
## 0012 section 3, never the World, the loop or the replay). Main-thread CPU verdicts use ADR 0014's
## per-frame normalisation (RefLoop.normalised_p95) against the lower of the burst's peak and the
## run's own (ADR 0067), worker verdicts stay raw. Tests feed
## record_frame() and record_snapshot(); the live path feeds them from `frame_post_draw` and
## `ticked`. The card is hidden while a run records, so it adds no draw call to a measured frame; at
## `run_ticks` it shows and pauses the runner. Put it in a SafeAreaMargin (a full-rect child of a
## CanvasLayer, as the HUD roots are): it fills what that margin leaves, so it lies inside the safe
## area at any size, and its text scrolls. Its look is the inherited theme's (`game/ui/theme.tres`,
## the `PerfCard` variation). Under the text sit two buttons: "Copy report" (the summary as JSON to
## the clipboard) and "Run again" (the burst again, then a new match and a new run). P50b is the
## scene that sets the seams below.

## The run reached `run_ticks` and the card shows its verdict (P692: the arena lets the screen
## sleep again).
signal run_finished

## Aliases of PerfCard.PASS and PerfCard.FAIL (the suites read them here).

const PASS: String = PerfCard.PASS
const FAIL: String = PerfCard.FAIL
## ADR 0067 (Michael, 2026-12-15): the verdicts' peak is the lower of the burst's p25 and the p5
## of the run's own frame samples. The percentile is part of the method, not a tuned number.
const RUN_PEAK_PERCENTILE: int = 5
const NORM_METHOD: String = "min_burst_run_p5"
const REF_FROM_BURST: String = "burst"
const REF_FROM_RUN: String = "run"
const SYNC: String = "SYNC"
const WORKER: String = "WORKER"
## P893e: a run leaves out of every interval each drawn frame until its first published tick (the
## frames that build the whole view for the new match: relief pieces, rigs, ground and fog pages,
## what a real match does under the deploy card), and this many frames more (the one that pays for
## the build's draw). Their intervals go to `match_build_ms` (report-only), not the gate.
const START_SKIP_FRAMES: int = 1
## Why a run is INVALID (a measurement fault, never a verdict): a preflight refused with a job in
## flight; the app paused or lost focus; ADR 0014 section 2's refresh and median rules; ADR 0012
## section 4's monitors that read 0 (a release template compiles them out); the camera moved while
## the run recorded (P50c: the heavy window counts the rigs inside the camera, so a pan or a zoom
## changes what a run measures); the viewport was portrait at a recorded frame (P63b: the gate is a
## landscape measurement and a portrait view shows too few rigs for the heavy window; the APK holds
## landscape, the web preview cannot).
const REASON_JOB_IN_FLIGHT: String = "preflight_job_in_flight"
const REASON_APP_PAUSED: String = "app_paused"
const REASON_REFRESH_CHANGED: String = "refresh_changed"
const REASON_REFRESH_BELOW_CAP: String = "refresh_below_max_fps"
const REASON_MEDIAN_BELOW_PERIOD: String = "median_below_period"
const REASON_NO_DRAW_CALLS: String = "draw_calls_p95_zero"
const REASON_NO_RENDER_CPU: String = "render_cpu_p95_zero"
const REASON_CAMERA_MOVED: String = "camera_moved"
const REASON_PORTRAIT: String = "portrait"
## The self-check seam's results (ADR 0013 section 3): the 60-tick lockstep of the seed-42 arena.
const SELF_CHECK_MATCH: String = "match"
const SELF_CHECK_MISMATCH: String = "mismatch"
const SELF_CHECK_NOT_RUN: String = "not run"
const SELF_CHECK_SEED: int = 42
const SELF_CHECK_TICKS: int = 60
const ARENA: String = "res://data/scenarios/perf_arena.tres"
## A checkpoint hash is kept at every published tick this divides (the golden ticks).
const CHECKPOINT_EVERY: int = 150
## The card's look is this variation of the theme; its text is the theme's Label, a HUD number the
## header's.
const CARD_VARIATION: StringName = &"PerfCard"
const HEADER_VARIATION: StringName = &"NumberLabel"
const GAP_DP: float = 8.0
const COPY_TEXT: String = "Copy report"
const COPIED_TEXT: String = "Copied"
const AGAIN_TEXT: String = "Run again"
## Alias of PerfCard.CARD_ROWS (the suites read it here).
const CARD_ROWS: Array = PerfCard.CARD_ROWS

## Which arena the card judges (P93c): the seed-42 arena or the base arena.
const ARENA_UNITS: String = PerfBases.ARENA_UNITS
const ARENA_BASES: String = PerfBases.ARENA_BASES
const ARENA_AI: String = PerfBases.ARENA_AI
const ARENA_AI_4B: String = PerfBases.ARENA_AI_4B
const ARENA_AIR: String = PerfBases.ARENA_AIR
const ARENA_SHOWCASE: String = PerfBases.ARENA_SHOWCASE

static var _phase_col_names: Array[StringName] = []
static var _part_col_names: Array[StringName] = []

@export var runner: MatchRunner
@export var gate: PerfGateDef = PerfGateDef.new()
@export var run_ticks: int = 900

## The frames the run leaves out after its first published tick; 0 leaves out none at all, not even
## those before that tick (tests that time single frames set it to 0).
var start_skip_frames: int = START_SKIP_FRAMES

## Printed on the card and in the summary; P50b sets them.
var layer_mode: String = "all"
var arena_kind: String = ARENA_UNITS
var zoom: float = 1.0
var atlas_bake_ms: float = 0.0  ## P113, report-only: the scene's atlas bake (0: none) ...
var atlas_page: String = "none"  ## ... and its page, "4096x2258 at 1.000"; `restart()` keeps both.
var atlas_page2: String = "none"  ## The unsorted page (P237), "4096x1040"; kept like the others.
## P692, report-only (PerfRelief): the relief sprites the map draws (pieces and props, and the props
## alone) and one generation's wall time and attempts, 0 where the arena does not measure them.
var relief_sprites: int = 0
var relief_props: int = 0
var mapgen_ms: float = 0.0
var mapgen_attempts: int = 0
## Seams: clock (us), ref_step (one reference run), refresh_source (the panel rate in Hz, -1
## headless), max_fps_source, burst_step (the kept second half of a burst, in us), render_source
## (the viewport's render CPU time of the frame just drawn, in ms: 0 headless) and calls_source
## (its draw calls: 0 headless). P50b sets the last two: rigs_source (rows shown and inside the
## camera now) and fog_source (the fog layer's update time in us when it uploaded since the last
## call, else -1: one FogLayer.upload_count() rise each). camera_source (P50c) gives the view the
## run is measured at, any value that changes when the camera pans or zooms (the arena gives its
## visible world rect): restart() keeps it and every recorded frame compares with it, any change
## being a move. The null Callable is no rule. view_size_source (P63b) gives the viewport's visible
## size (a Vector2i in base px; the default reads it, and is (0, 0) outside the tree): a recorded
## frame at which `UiScale.is_portrait_size()` holds latches the run INVALID, a null Callable is no
## rule. before_restart is called by run_again() after the runner's start and before restart(), so
## the scene can put the view back where a run starts.
## Preflight seams: self_check_step (the 60-tick lockstep, a SELF_CHECK_ text) runs before
## burst_step; kernels_source gives the library's kernels or null; os_name is the platform the
## `impl` verdict judges.
var clock: Callable = Time.get_ticks_usec
var ref_step: Callable = RefLoop.run
var refresh_source: Callable = DisplayServer.screen_get_refresh_rate
var max_fps_source: Callable = Engine.get_max_fps
var burst_step: Callable = _burst
## The next recorded frame's end sample (ADR 0068), set by `_on_post_draw` or a test.
var ref_end_usec: int = 0
var self_check_step: Callable = _run_self_check
var kernels_source: Callable = NativeKernels.create
var os_name: String = OS.get_name()
var render_source: Callable = _render_ms
var calls_source: Callable = _draw_calls
var rigs_source: Callable = func() -> int: return 0
var fog_source: Callable = func() -> int: return -1
var camera_source: Callable = Callable()
var view_size_source: Callable = _visible_size
var before_restart: Callable = Callable()
## Where "Copy report" sends the JSON text. The headless display server cannot read a clipboard
## back (and logs an error when asked), so a test injects its own.
var clipboard_sink: Callable = DisplayServer.clipboard_set
## The build the verdict `build` judges; a release template is false.
var debug_build: bool = OS.is_debug_build()
## The runner's counts and resolved mode, copied at each publish. late_ticks and latency_usec_max
## also count inline ticks, so late_ticks_max is judged for a worker run only.
var late_ticks: int = 0
var held_ticks: int = 0
var latency_usec_max: int = 0
var worker_mode: bool = false
## The panel rate at the start of the run and (set when the run ends) at its end.
var refresh_hz_start: float = 0.0
var refresh_hz_end: float = 0.0
## The FLOW phase is a slice sample on ticks that settled this many cells (RulesDef).
var flow_cells_per_tick: int = RulesDef.new().flow_cells_per_tick

## Sample columns by name, created on first use: per frame (interval, process, render, work in ms;
## calls, rigs, published, ref in us) and per published tick (job, step, flow in ms).
var _series: Dictionary[StringName, PackedFloat64Array] = {}
## The per-tick columns, found once a run (P211), not by name at each append: the phases, the parts.
var _phase_series: Array[PackedFloat64Array] = []
var _part_series: Array[PackedFloat64Array] = []
var _runs: int = 0
var _finished: bool = false
var _active: bool = false
var _timing: TimingProbe = TimingProbe.new()
var _card: PerfCard
var _column: VBoxContainer = VBoxContainer.new()
var _header: Label = Label.new()
var _body: Label = Label.new()
var _buttons: HBoxContainer = HBoxContainer.new()
var _copy: Button = Button.new()
var _again: Button = Button.new()
var _app_paused: bool = false
var _viewport: RID
var _max_fps: int = 0
var _phase_sum: PackedFloat64Array = PackedFloat64Array()
var _phase_ticks: int = 0
var _last_tick: int = -1  ## The last published tick of the run (P893d).
var _frame_max_usec: int = -1  ## The longest frame of the run so far, and the tick it came in.
var _frame_max_tick: int = -1
var _skip_left: int = 0  ## Start frames still to leave out after the first tick (P893e).
var _skip_waiting: bool = false  ## No tick of the run published yet: every frame is left out.
var _skipped: int = 0  ## The start frames left out so far.
var _match_build_usec: int = -1  ## The longest of them, -1 when none was left out.
var _alive: int = 0
var _last_rows: int = -1  ## `rows_version` of the last published tick (P211).
var _rows_changed: bool = false  ## A tick of this frame moved `rows_version`: a merge frame.
var _x: PerfExtras = PerfExtras.new()  ## Report-only extras (row 211).
var _runner_base: int = 0  ## `runner.process_usec_total` at the top of the frame.
var _handlers_base: int = 0  ## `runner.ticked_usec_total` at the top of the frame.
var _last_hash: int = 0
var _checkpoint_ticks: PackedInt32Array = PackedInt32Array()
var _checkpoint_hex: PackedStringArray = PackedStringArray()
## The preflight's results: kept by restart(), replaced only by the next preflight.
var _ref_peak_us: float = 0.0
var _ref_peak_p95_us: float = 0.0
var _preflight_reason: String = ""
var _asked_impl: int = MatchRunner.SimImpl.GDSCRIPT
var _sim_impl: int = MatchRunner.SimImpl.GDSCRIPT
var _native_phases: Array = []
var _native_build: String = ""
var _self_check_result: String = SELF_CHECK_NOT_RUN
## The frame in progress: its interval (-1 until the second frame after restart()), the clock at the
## top of the last frame, after the reference runs and at the draw, its reference sample.
var _interval_usec: int = -1
var _last_top_usec: int = -1
var _work_start_usec: int = 0
var _pre_draw_usec: int = 0
var _ref_usec: int = 0
var _published: bool = false
## The camera's view at restart() and whether a recorded frame saw another (latched, so a pan away
## and back is still a move).
var _camera_start: Variant = null
var _camera_moved: bool = false
## Whether a recorded frame of this run saw a portrait viewport (latched like `_camera_moved`).
var _portrait_seen: bool = false


func _init() -> void:
	_card = PerfCard.new(self)
	theme_type_variation = CARD_VARIATION
	visible = false  # Shown at the end of a run.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_header.theme_type_variation = HEADER_VARIATION
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label: Label in [_header, _body]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.name = "Column"
	scroll.name = "Scroll"
	_header.name = "Header"
	_body.name = "Body"
	_buttons.name = "Buttons"
	add_child(_column)
	_column.add_child(_header)
	_column.add_child(scroll)
	_column.add_child(_buttons)
	scroll.add_child(_body)
	_add_button(_copy, "CopyReport", COPY_TEXT, copy_report)
	_add_button(_again, "RunAgain", AGAIN_TEXT, run_again)
	_phase_sum.resize(SimProbe.Phase.COUNT)


func _ready() -> void:
	process_priority = -1000  # The top of the frame, before any other work.
	get_viewport().size_changed.connect(_apply_dp)
	_apply_dp()
	if runner == null:
		return
	runner.ticked.connect(_on_ticked)
	runner.set_probe(_timing)
	_viewport = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_viewport, true)
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	RenderingServer.frame_post_draw.connect(_on_post_draw)
	_active = true


func _exit_tree() -> void:
	_active = false


## A pause or a lost focus during a run spoils its timing: the run is INVALID (ADR 0011 section 5).
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_app_paused = _app_paused or not _finished


## The top of the frame. While a run is on it times the interval and takes the frame's reference
## sample: a discarded warm-up run, then the sample (ADR 0014 section 3). Both lie before
## `_work_start_usec`, so they are not frame work.
func _process(_delta: float) -> void:
	if not _active or _finished:
		return
	var now: int = int(clock.call())
	_interval_usec = now - _last_top_usec if _last_top_usec >= 0 else -1
	_last_top_usec = now
	_published = false
	_rows_changed = false
	_handlers_base = runner.ticked_usec_total if runner != null else 0
	_runner_base = runner.process_usec_total if runner != null else 0
	_x.begin_frame()
	if _interval_usec < 0:
		return
	ref_step.call(gate.ref_iterations)
	var began: int = int(clock.call())
	ref_step.call(gate.ref_iterations)
	_work_start_usec = int(clock.call())
	_ref_usec = _work_start_usec - began


## The perf arena puts timing probes on the `ticked` handlers and hands the new ones over (row 211).
func add_probes(probes: Array[HandlerProbe]) -> void:
	_x.probes.append_array(probes)


## A new run: every sample cleared, the rates read again, the card hidden and the runner (which the
## card paused) running. The preflight's results stay. The first interval comes from the two frames
## after it, so the burst and the match start before it lie in no interval.
func restart() -> void:
	_runs += 1
	_app_paused = false
	_camera_moved = false
	_portrait_seen = false
	_camera_start = camera_source.call() if camera_source.is_valid() else null
	_copy.text = COPY_TEXT
	visible = false
	if runner != null:
		runner.paused = false
	_series.clear()
	_phase_series.clear()
	_part_series.clear()
	_x.reset()
	_phase_sum.fill(0.0)
	_phase_ticks = 0
	_last_tick = -1
	_frame_max_usec = -1
	_frame_max_tick = -1
	_last_rows = -1
	_skip_left = start_skip_frames
	_skip_waiting = start_skip_frames > 0
	_skipped = 0
	_match_build_usec = -1
	_alive = 0
	_last_hash = 0
	_checkpoint_ticks.clear()
	_checkpoint_hex.clear()
	late_ticks = 0
	held_ticks = 0
	latency_usec_max = 0
	worker_mode = false
	_finished = false
	_interval_usec = -1
	_last_top_usec = -1
	refresh_hz_start = float(refresh_source.call())
	refresh_hz_end = refresh_hz_start
	_max_fps = int(max_fps_source.call())
	var rules: RulesDef = null
	if runner != null and runner.scenario != null:
		rules = runner.scenario.rules
	flow_cells_per_tick = (rules if rules != null else RulesDef.new()).flow_cells_per_tick


## "Copy report": the summary, every key of it (the checkpoint hashes and the INVALID reasons
## among them), as one JSON text with its keys sorted, to `clipboard_sink`. The button says so.
func copy_report() -> void:
	clipboard_sink.call(JSON.stringify(summary(), "", true))
	_copy.text = COPIED_TEXT


## "Run again": the same seed, a new run. The runner's job ends first (a preflight refuses with one
## in flight), then the burst seam alone measures `ref_peak` again (the self-check does not repeat),
## then the match starts, `before_restart` puts the view back and the run restarts. So each run
## normalises against a peak measured right before it, with no job in flight and outside every
## timed window (ADR 0014 section 3), and starts at the framing the scene gives it (P50c).
func run_again() -> void:
	if runner != null:
		runner.wait_idle()
		preflight(runner, false)
		runner.start()
	if before_restart.is_valid():
		before_restart.call()
	restart()


## One frame, microseconds unless noted: the interval since the previous frame, the main thread's
## process and render CPU time (frame work is their sum), draw calls, rigs drawn, whether a tick
## published in it, its reference sample (0 without one) and the fog update (-1 when none ran), and
## `ref_end_usec`, the end sample after the draw (ADR 0068, report-only; 0 without one), which it
## takes and clears (a field, not an 11th argument: gdlint's cap of 10). It
## also reads `camera_source` and latches a view other than the run's start, and reads
## `view_size_source` and latches a portrait one.
func record_frame(
	interval_usec: int,
	process_usec: int,
	render_usec: int,
	draw_calls: int,
	drawn_rigs: int,
	published: bool,
	ref_usec: int,
	fog_usec: int,
	rows_changed: bool = false,
	tick_usec: Vector2i = Vector2i.ZERO
) -> void:
	var ref_end: int = ref_end_usec
	ref_end_usec = 0
	if _finished:
		return
	if camera_source.is_valid() and camera_source.call() != _camera_start:
		_camera_moved = true
	if view_size_source.is_valid() and UiScale.is_portrait_size(Vector2i(view_size_source.call())):
		_portrait_seen = true
	if interval_usec > _frame_max_usec:
		_frame_max_usec = interval_usec
		_frame_max_tick = _last_tick
	_col(&"interval").append(interval_usec / 1000.0)
	_col(&"process").append(process_usec / 1000.0)
	_col(&"render").append(render_usec / 1000.0)
	_col(&"work").append((process_usec + render_usec) / 1000.0)
	_col(&"calls").append(draw_calls)
	_col(&"rigs").append(drawn_rigs)
	_col(&"published").append(int(published))
	_col(&"ref").append(ref_usec)
	_col(&"ref_end").append(ref_end)
	_col(&"rowchg").append(int(rows_changed))
	_col(&"fogupd").append(int(fog_usec >= 0))
	_col(&"handlers").append(tick_usec.x / 1000.0)
	_col(&"runner").append(tick_usec.y / 1000.0)
	_x.note_frame(interval_usec, process_usec, render_usec, tick_usec.x, published)
	_x.end_frame(published and drawn_rigs >= _heavy_rigs())
	if fog_usec >= 0:
		_col(&"fog").append(fog_usec / 1000.0)
		_col(&"fog_ref").append(ref_usec)
		_col(&"fog_ref_end").append(ref_end)


## One published tick, from the runner's snapshot: the worker job, Sim.step, the per-phase split
## (a probe's), the FLOW slice, the alive count and, every CHECKPOINT_EVERY ticks, the checkpoint
## hash. The tick that reaches `run_ticks` ends the run.
func record_snapshot(snap: MatchSnapshot) -> void:
	if _finished:
		return
	_skip_waiting = false  # The run's first tick: START_SKIP_FRAMES more frames, then the gate.
	_rows_changed = _rows_changed or (_last_rows >= 0 and snap.rows_version != _last_rows)
	_last_rows = snap.rows_version
	if _phase_series.is_empty():
		for phase: int in SimProbe.Phase.COUNT:
			_phase_series.append(_col(_phase_cols()[phase]))
		for part: int in SimProbe.Part.COUNT:
			_part_series.append(_col(_part_cols()[part]))
	var job_ms: float = snap.job_usec / 1000.0
	_col(&"job").append(job_ms)
	_col(&"step").append(snap.step_usec / 1000.0)
	# ADR 0013 section 15: the ticks MatchLoop hashes (every CHECKPOINT_PERIOD) are kept apart.
	var plain: bool = snap.tick % Replay.CHECKPOINT_PERIOD != 0
	_col(&"diff_plain" if plain else &"diff_cp").append(job_ms - snap.step_usec / 1000.0)
	if plain:
		_col(&"job_plain").append(job_ms)
	var usec: PackedInt64Array = snap.phase_usec
	if usec.size() == SimProbe.Phase.COUNT:
		for phase: int in SimProbe.Phase.COUNT:
			_phase_sum[phase] += usec[phase]
			if plain:
				_phase_series[phase].append(usec[phase] / 1000.0)
		_phase_ticks += 1
		var cells: int = snap.stats[World.Stat.FLOW_CELLS] if not snap.stats.is_empty() else -1
		if cells == flow_cells_per_tick:
			_col(&"flow").append(usec[SimProbe.Phase.FLOW] / 1000.0)
	var parts: PackedInt64Array = snap.part_usec
	if plain and parts.size() == SimProbe.Part.COUNT:  # P893d, report-only.
		for part: int in SimProbe.Part.COUNT:
			_part_series[part].append(parts[part] / 1000.0)
	if snap.think_usec > 0:  # P185: a tick on which no computer player thought has no think.
		_col(&"think").append(snap.think_usec / 1000.0)
	_x.note_think(snap.tick, snap.think_usec / 1000.0)
	_x.note_wait(snap.tick, snap.ai_wait_usec / 1000.0)
	_col(&"ai_wait").append(snap.ai_wait_usec / 1000.0)  # P303: every tick, 0 when none waited.
	_alive = snap.unit_count()
	_last_tick = snap.tick
	_last_hash = snap.last_hash
	if snap.tick % CHECKPOINT_EVERY == 0:
		_checkpoint_ticks.append(snap.tick)
		_checkpoint_hex.append(World.hash_hex(snap.last_hash))
	if snap.tick >= run_ticks:
		_finished = true
		refresh_hz_end = float(refresh_source.call())
		_show_card()
		run_finished.emit()


## The preflight before a run (ADR 0013 section 3, ADR 0014 section 3), on the main thread with no
## World and no job: the implementation `target` asked for, the self-check and the burst that gives
## `ref_peak`. It reads the runner's job state once and hands it to run_preflight().
func preflight(target: MatchRunner, with_self_check: bool = true) -> void:
	_asked_impl = target.sim_impl
	run_preflight(target.job_in_flight(), with_self_check)


## The preflight on a job state. With a job in flight it is refused by the pure preflight_allowed():
## no seam is called and the run is INVALID with a reason, never an error. Otherwise the self-check
## seam runs (unless `with_self_check` is false, "Run again": its results then stay), then the burst
## seam, whose kept samples give `ref_peak_us` (their p25) and `ref_peak_p95_us`. Replaces the
## results of the last preflight.
func run_preflight(job_in_flight: bool, with_self_check: bool) -> void:
	_preflight_reason = ""
	_ref_peak_us = 0.0
	_ref_peak_p95_us = 0.0
	if not preflight_allowed(job_in_flight):
		_preflight_reason = REASON_JOB_IN_FLIGHT
		return
	if with_self_check:
		var kernels: Object = kernels_source.call()
		_sim_impl = MatchRunner.resolve_impl(_asked_impl, kernels != null, os_name)
		var native: bool = _sim_impl == MatchRunner.SimImpl.NATIVE
		_native_phases = PerfSamples.phase_names(kernels.phases()) if native else []
		_native_build = str(kernels.build_info()) if native else ""
		_self_check_result = SELF_CHECK_NOT_RUN
		if self_check_step.is_valid():
			_self_check_result = self_check_step.call()
	if burst_step.is_valid():
		var kept: PackedFloat64Array = burst_step.call()
		kept.sort()
		_ref_peak_us = PerfStats.percentile(kept, 25)
		_ref_peak_p95_us = PerfStats.percentile(kept, 95)


## A preflight may run only while no job is in flight.
static func preflight_allowed(job_in_flight: bool) -> bool:
	return not job_in_flight


## Why the run is INVALID, empty when it is not (a measurement fault, so no verdict can stand): a
## refused preflight, a pause, a refresh rate that changed or lies below the frame cap, a median
## interval below P (ADR 0014 section 2: one-sided, slow frames are judged), a heavy window
## whose draw calls or render CPU read 0 (ADR 0012 section 4) and a camera that moved while the run
## recorded (P50c), and a portrait viewport at a recorded frame (P63b). A rule needs samples to
## judge.
func invalid_reasons() -> PackedStringArray:
	var start: float = refresh_hz_start
	var tolerance: float = gate.refresh_tolerance_pct / 100.0
	var frames: PackedFloat64Array = _col(&"interval")
	var heavy: PackedInt32Array = _rows(true, -1)
	var floor_ms: float = period_ms() * (1.0 - gate.median_tolerance_pct / 100.0)
	var faults: Array = [
		[_preflight_reason, _preflight_reason != ""],
		[REASON_APP_PAUSED, _app_paused],
		[REASON_REFRESH_CHANGED, absf(refresh_hz_end - start) > absf(start) * tolerance],
		[REASON_REFRESH_BELOW_CAP, _max_fps > 0 and start < _max_fps * (1.0 - tolerance)],
		[REASON_MEDIAN_BELOW_PERIOD, not frames.is_empty() and _p(frames, 50) < floor_ms],
		[REASON_NO_DRAW_CALLS, not heavy.is_empty() and _p(_take(&"calls", heavy), 95) == 0.0],
		[REASON_NO_RENDER_CPU, not heavy.is_empty() and _p(_take(&"render", heavy), 95) == 0.0],
		[REASON_CAMERA_MOVED, _camera_moved],
		[REASON_PORTRAIT, _portrait_seen],
	]
	var out: PackedStringArray = PackedStringArray()
	for fault: Array in faults:
		if fault[1]:
			out.append(fault[0])
	return out


## The checkpoints against the gate's golden values (ADR 0011 section 5; the base arena's pair for
## `ARENA_BASES`), see `PerfBases.compare`. The AI arena has none: it reports no match with
## nothing checked (a report must not claim a pass), and the card's row says n/a.
func golden_result() -> Dictionary:
	if not PerfBases.has_golden(arena_kind):
		return {"match": false, "checked": 0, "tick": -1, "got": "", "want": ""}
	var ticks: PackedInt32Array = PerfBases.ticks(gate, arena_kind)
	var hexes: PackedStringArray = PerfBases.hexes(gate, arena_kind)
	return PerfBases.compare(ticks, hexes, _checkpoint_ticks, _checkpoint_hex, run_ticks, _finished)


## The period P of ADR 0014 section 1, ms: 1000 / min(refresh, max_fps), a `max_fps` of 0 counting
## as the refresh rate. 0.0 when the refresh rate is unknown (headless): every pacing verdict fails.
func period_ms() -> float:
	var rate: float = refresh_hz_start
	if _max_fps > 0 and float(_max_fps) < rate:
		rate = float(_max_fps)
	return 1000.0 / rate if rate > 0.0 else 0.0


## The dropped-frame limit, ms: P + drop_slots x V, with the slot V = 1000 / refresh rate.
func drop_ms() -> float:
	return period_ms() + gate.drop_slots * _slot_ms()


## Everything the card shows, one entry per key (the copy report of P50a3 writes them all). Raw and
## normalised main-thread values sit side by side. `verdicts` are the lines of the card and
## `gate_pass` is its GATE: never true before the run has `finished` (a partial run is no pass).
func summary() -> Dictionary:
	var period: float = period_ms()
	var drop: float = drop_ms()
	var everything: PackedFloat64Array = _col(&"interval")
	var heavy: PackedInt32Array = _rows(true, -1)
	var publish: PackedInt32Array = _rows(true, 1)
	var other: PackedInt32Array = _rows(true, 0)
	var rows_only: PackedInt32Array = _split(publish, 1)  # P211: merge frames and the rest.
	var plain_only: PackedInt32Array = _split(publish, 0)
	var fog_only: PackedInt32Array = _split(publish, 1, &"fogupd")  # Row 211: fog update or none.
	var nofog_only: PackedInt32Array = _split(publish, 0, &"fogupd")
	# ADR 0067: locals passed to every _norm, so no earlier summary's or run's peak can be read.
	var run_us: float = PerfSamples.run_peak(_col(&"ref"))
	var used_us: float = PerfSamples.used_peak(_ref_peak_us, run_us)
	var end_us: float = PerfSamples.run_peak(_col(&"ref_end"))  # ADR 0068, report-only.
	var used_end_us: float = PerfSamples.used_peak(_ref_peak_us, end_us)
	var heavy_ms: PackedFloat64Array = _take(&"interval", heavy)
	var tick_ms: float = MatchRunner.TICK_USEC / 1000.0
	var mean_ms: float = PerfStats.mean(everything)
	var heavy_mean_ms: float = PerfStats.mean(heavy_ms)
	var screen: Vector2i = DisplayServer.screen_get_size()
	var checkpoints: Array = []
	for i: int in _checkpoint_ticks.size():
		checkpoints.append({"tick": _checkpoint_ticks[i], "hash_hex": _checkpoint_hex[i]})
	var phases: Array = []
	var phases_plain: Array = []
	var parts_mean: Array = []
	var parts_plain: Array = []
	for part: int in SimProbe.Part.COUNT:
		parts_mean.append(PerfStats.mean(_col(_part_cols()[part])))
		parts_plain.append(_p(_col(_part_cols()[part]), 95))
	for phase: int in SimProbe.Phase.COUNT:
		phases.append(_phase_sum[phase] / 1000.0 / maxi(_phase_ticks, 1))
		phases_plain.append(_p(_col(_phase_cols()[phase]), 95))
	var golden: Dictionary = golden_result()
	var reasons: PackedStringArray = invalid_reasons()
	var out: Dictionary = {
		"runs": _runs,
		"frames": everything.size(),
		"fps_avg": 1000.0 / mean_ms if mean_ms > 0.0 else 0.0,
		"frame_p50_ms": _p(everything, 50),
		"frame_p95_ms": _p(everything, 95),
		"frame_p99_ms": _p(everything, 99),
		"frame_max_ms": _p(everything, 100),
		# P893d, report-only: the last published tick when the longest frame came (-1: none yet).
		"frame_max_tick": _frame_max_tick,
		"fx_warm": FxWarmup.started > 0,  # P893d: the FX shader was compiled before the run.
		# P893e, report-only: the start frames left out of every interval (the match's view build)
		# and the longest of their intervals (-1 when none was left out).
		"skipped_start_frames": _skipped,
		"match_build_ms": _match_build_usec / 1000.0 if _match_build_usec >= 0 else -1.0,
		"period_ms": period,
		"drop_ms": drop,
		"dropped": PerfSamples.count(everything, drop, 1),
		"dropped_pct": PerfSamples.pct(PerfSamples.count(everything, drop, 1), everything.size()),
		"heavy_frames": heavy.size(),
		"heavy_publish_frames": publish.size(),
		"heavy_dropped": PerfSamples.count(heavy_ms, drop, 1),
		"heavy_dropped_pct": PerfSamples.pct(PerfSamples.count(heavy_ms, drop, 1), heavy.size()),
		"cadence_pct": 100.0 * period / mean_ms if mean_ms > 0.0 else 0.0,
		"heavy_cadence_pct": 100.0 * period / heavy_mean_ms if heavy_mean_ms > 0.0 else 0.0,
		"hitches": PerfSamples.count(everything, tick_ms, 0),
		"heavy_hitches": PerfSamples.count(heavy_ms, tick_ms, 0),
		"extra_slots": PerfSamples.extra_slots(everything, period, _slot_ms(), gate.drop_slots),
		"jitter_pct":
		PerfSamples.pct(PerfSamples.count(everything, gate.jitter_ms, -1), everything.size()),
		"heavy_jitter_pct":
		PerfSamples.pct(PerfSamples.count(heavy_ms, gate.jitter_ms, -1), heavy.size()),
		"refresh_hz_start": refresh_hz_start,
		"refresh_hz_end": refresh_hz_end,
		"work_p95_ms": _p(_take(&"work", heavy), 95),
		"work_p95_norm_ms": _norm(&"work", &"ref", heavy, used_us),
		"work_tick_p95_ms": _p(_take(&"work", publish), 95),
		"work_tick_p95_norm_ms": _norm(&"work", &"ref", publish, used_us),
		"work_tick_rows_p95_ms": _p(_take(&"work", rows_only), 95),
		"work_tick_rows_p95_norm_ms": _norm(&"work", &"ref", rows_only, used_us),
		"work_tick_rows_frames": rows_only.size(),
		"work_tick_plain_p95_ms": _p(_take(&"work", plain_only), 95),
		"work_tick_plain_p95_norm_ms": _norm(&"work", &"ref", plain_only, used_us),
		"work_tick_plain_frames": plain_only.size(),
		"work_tick_fog_p95_ms": _p(_take(&"work", fog_only), 95),
		"work_tick_fog_p95_norm_ms": _norm(&"work", &"ref", fog_only, used_us),
		"work_tick_fog_frames": fog_only.size(),
		"work_tick_nofog_p95_ms": _p(_take(&"work", nofog_only), 95),
		"work_tick_nofog_p95_norm_ms": _norm(&"work", &"ref", nofog_only, used_us),
		"work_tick_nofog_frames": nofog_only.size(),
		"tick_handlers_p95_ms": _p(_take(&"handlers", publish), 95),
		"tick_rest_p95_ms": _p(_rest_of(publish), 95),
		"tick_runner_p95_ms": _p(_take(&"runner", publish), 95),
		"work_other_p95_ms": _p(_take(&"work", other), 95),
		"work_other_p95_norm_ms": _norm(&"work", &"ref", other, used_us),
		"fog_update_p95_ms": _p(_col(&"fog"), 95),
		"fog_update_p95_norm_ms": _norm_fog(used_us),
		# ADR 0068 (row 216d): the same with the sample after the draw; no verdict reads them yet.
		"work_p95_norm_end_ms": _norm(&"work", &"ref_end", heavy, used_end_us),
		"work_tick_p95_norm_end_ms": _norm(&"work", &"ref_end", publish, used_end_us),
		"work_other_p95_norm_end_ms": _norm(&"work", &"ref_end", other, used_end_us),
		"fog_update_p95_norm_end_ms": _norm_fog(used_end_us, &"fog_ref_end"),
		"fog_updates": _col(&"fog").size(),
		"job_ticks": _col(&"job").size(),
		# The main thread's whole process time, not the layers' own _process time that ADR 0011
		# section 5 means: a layer-time seam can narrow it (P50b).
		"view_p95_ms": _p(_take(&"process", heavy), 95),
		"render_cpu_p95_ms": _p(_take(&"render", heavy), 95),
		"draw_calls_p95": roundi(_p(_take(&"calls", heavy), 95)),
		"drawn_rigs_p50": roundi(_p(_col(&"rigs"), 50)),
		"drawn_rigs_max": roundi(_p(_col(&"rigs"), 100)),
		"ref_peak_us": _ref_peak_us,
		# ADR 0067: the run's own peak, the one the *_norm_ms verdicts use, and where it came from.
		"ref_peak_run_us": run_us,
		"ref_peak_used_us": used_us,
		"ref_peak_from": PerfSamples.peak_from(_ref_peak_us, run_us),
		"norm_method": NORM_METHOD,
		"ref_peak_p95_us": _ref_peak_p95_us,
		"speed_main_pct": _speed(_take(&"ref", heavy)),
		"speed_tick_pct": _speed(_take(&"ref", publish)),
		"speed_fog_pct": _speed(_col(&"fog_ref")),
		"ref_peak_run_end_us": end_us,
		"speed_main_end_pct": _speed(_take(&"ref_end", heavy)),
		"speed_tick_end_pct": _speed(_take(&"ref_end", publish)),
		"speed_fog_end_pct": _speed(_col(&"fog_ref_end")),
		"tick_p50_ms": _p(_col(&"step"), 50),
		"tick_p95_ms": _p(_col(&"step"), 95),
		"tick_max_ms": _p(_col(&"step"), 100),
		"job_mean_ms": PerfStats.mean(_col(&"job")),
		"job_p50_ms": _p(_col(&"job"), 50),
		"job_p95_ms": _p(_col(&"job"), 95),
		"job_p99_ms": _p(_col(&"job"), 99),
		"job_max_ms": _p(_col(&"job"), 100),
		"late_ticks": late_ticks,
		"held_ticks": held_ticks,
		"latency_usec_max": latency_usec_max,
		"flow_slice_p95_ms": _p(_col(&"flow"), 95),
		# P185, report-only: the computer players' time over the ticks on which one thought.
		"ai_think_p95_ms": _p(_col(&"think"), 95),
		"ai_think_max_ms": _p(_col(&"think"), 100),
		"ai_thinks": _col(&"think").size(),
		# P303, report-only (ADR 0038 section 7): the job's wait on the AI thread's batch.
		"ai_wait_p95_ms": _p(_col(&"ai_wait"), 95),
		"ai_wait_max_ms": _p(_col(&"ai_wait"), 100),
		"ai_waits": PerfSamples.count_above_zero(_col(&"ai_wait")),
		"phases_ms": phases,
		# ADR 0013 section 15 (printed, no verdict): the ticks that are not checkpoint ticks, and
		# the job time beyond Sim.step on both kinds.
		"phases_p95_noncp_ms": phases_plain,
		# P893d, report-only: inside ECONOMY its sub-steps, inside INTENTS the line checks
		# (`SimProbe.PART_NAMES`), mean and p95 over the ticks that are not checkpoint ticks.
		"parts_noncp_ms": parts_mean,
		"parts_p95_noncp_ms": parts_plain,
		"job_p95_noncp_ms": _p(_col(&"job_plain"), 95),
		"job_minus_step_p95_cp_ms": _p(_col(&"diff_cp"), 95),
		"job_minus_step_p95_noncp_ms": _p(_col(&"diff_plain"), 95),
		"tick_mode": WORKER if worker_mode else SYNC,
		"sim_impl": MatchRunner.SimImpl.keys()[_sim_impl],
		"native_phases": _native_phases,
		"native_build": _native_build,
		"self_check": _self_check_result,
		"alive": _alive,
		"hash_hex": World.hash_hex(_last_hash) if _last_hash != 0 else "",
		"checkpoints": checkpoints,
		"golden_match": golden["match"],
		"golden_checked": golden["checked"],
		"golden_mismatch_tick": golden["tick"],
		"invalid": not reasons.is_empty(),
		"invalid_reasons": Array(reasons),
		"layer_mode": layer_mode,
		"arena": arena_kind,
		"atlas_bake_ms": atlas_bake_ms,
		"atlas_page": atlas_page,
		"atlas_page2": atlas_page2,
		# P692, report-only: over every recorded frame, not the heavy window, so a relief arena
		# with few rigs (the showcase's match start) still reports its draw calls and CPU.
		"draw_calls_all_p95": roundi(_p(_col(&"calls"), 95)),
		"view_all_p95_ms": _p(_col(&"process"), 95),
		"render_cpu_all_p95_ms": _p(_col(&"render"), 95),
		"relief_sprites": relief_sprites,
		"relief_props": relief_props,
		"mapgen_ms": mapgen_ms,
		"mapgen_attempts": mapgen_attempts,
		"screen": "%dx%d" % [screen.x, screen.y],
		"zoom": zoom,
		"model": OS.get_model_name(),
		"os": os_name,
		"engine": Engine.get_version_info()["string"],
		"debug": debug_build,
		"finished": _finished,
	}
	out.merge(_x.summary())
	if not _x.probes.is_empty():
		out["tick_handlers_unprobed"] = HandlerProbe.unprobed(runner.ticked) if runner else 0
	var lines: Array[String] = _card.verdicts(out)
	out["verdicts"] = lines
	out["gate_pass"] = _finished and not out["invalid"] and not lines.any(PerfCard.failed)
	return out


## The card's lines (see PerfCard).
func card_lines() -> PackedStringArray:
	return _card.card_lines()


## The run is over: the verdict (with the rows that failed, so a small screen need not scroll for
## them) and the run line on top, the rest below it, and the runner pauses.
func _show_card() -> void:
	var lines: PackedStringArray = card_lines()
	var why: PackedStringArray = PackedStringArray()
	for line: String in lines:
		if line.begins_with("INVALID"):
			why.append(line)
		elif PerfCard.failed(line):
			why.append(line.get_slice(":", 0))
	var verdict: String = lines[lines.size() - 1]
	_header.text = (
		"%s%s | %s" % [verdict, " (%s)" % ", ".join(why) if not why.is_empty() else "", lines[0]]
	)
	_body.text = "\n".join(lines.slice(1, lines.size() - 1))
	visible = true
	if runner != null:
		runner.paused = true


## A button of the row under the text: at least 48 dp, sharing the width, its text the theme's.
func _add_button(button: Button, node_name: String, label: String, on_press: Callable) -> void:
	button.add_child(DpMinSize.new())
	button.name = node_name
	button.text = label
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE  # No focus ring left behind after a tap.
	button.pressed.connect(on_press)
	_buttons.add_child(button)


## Sizes are dp, so they follow a resize like DpMinSize does.
func _apply_dp() -> void:
	var gap: int = roundi(UiScale.dp(GAP_DP))
	_column.add_theme_constant_override("separation", gap)
	_buttons.add_theme_constant_override("separation", gap)


func _on_ticked(_tick_number: int) -> void:
	if _finished:
		return
	_published = true
	late_ticks = runner.late_ticks
	held_ticks = runner.held_ticks
	latency_usec_max = runner.latency_usec_max
	worker_mode = runner.worker_active()
	record_snapshot(runner.snapshot)


## The frame's `ticked` time (a publish frame's) and the runner's own time outside it, us.
func _tick_usec() -> Vector2i:
	if runner == null:
		return Vector2i.ZERO
	var handlers: int = runner.ticked_usec_total - _handlers_base if _published else 0
	return Vector2i(handlers, runner.process_usec_total - _runner_base)


func _on_pre_draw() -> void:
	_pre_draw_usec = int(clock.call())


## The frame is drawn: files its samples, with the end sample (ADR 0068: a discarded warm-up run,
## then the sample, after the draw, so outside the work window). The four seams run after it.
func _on_post_draw() -> void:
	if not _active or _finished or _interval_usec < 0:
		return
	if _skip_waiting or _skip_left > 0:  # P893e: the match's view build, outside every interval.
		if not _skip_waiting:
			_skip_left -= 1
		_skipped += 1
		_match_build_usec = maxi(_match_build_usec, _interval_usec)
		_interval_usec = -1
		return
	ref_step.call(gate.ref_iterations)
	var began: int = int(clock.call())
	ref_step.call(gate.ref_iterations)
	ref_end_usec = int(clock.call()) - began
	record_frame(
		_interval_usec,
		_pre_draw_usec - _work_start_usec,
		roundi(float(render_source.call()) * 1000.0),
		int(calls_source.call()),
		int(rigs_source.call()),
		_published,
		_ref_usec,
		int(fog_source.call()),
		_rows_changed,
		_tick_usec()
	)
	_interval_usec = -1


## The default of `view_size_source`: the viewport's visible rect, (0, 0) while outside the tree (a
## size that is not portrait, so a HUD a test builds has no such fault).
func _visible_size() -> Vector2i:
	return Vector2i(get_viewport().get_visible_rect().size) if is_inside_tree() else Vector2i.ZERO


func _render_ms() -> float:
	return RenderingServer.viewport_get_measured_render_time_cpu(_viewport)


func _draw_calls() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


## The default of `self_check_step` (ADR 0013 section 3): the 60-tick lockstep of the seed-42 arena
## on every phase the library reports, when the implementation that runs is NATIVE.
func _run_self_check() -> String:
	var kernels: Object = kernels_source.call()
	if _sim_impl != MatchRunner.SimImpl.NATIVE or kernels == null:
		return SELF_CHECK_NOT_RUN
	var arena: ScenarioDef = load(ARENA)
	var same: bool = NativeKernels.self_check(
		arena, SELF_CHECK_SEED, SELF_CHECK_TICKS, kernels, kernels.phases()
	)
	return SELF_CHECK_MATCH if same else SELF_CHECK_MISMATCH


## The default of `burst_step`.
func _burst() -> PackedFloat64Array:
	return PerfSamples.burst(clock, ref_step, gate.ref_burst_ms, gate.ref_iterations)


func _slot_ms() -> float:
	return 1000.0 / refresh_hz_start if refresh_hz_start > 0.0 else 0.0


## The column names of the per-tick phases and parts, made once (P211: not a format and an intern
## per column in every publish frame's work).
static func _phase_cols() -> Array[StringName]:
	if _phase_col_names.is_empty():
		for phase: int in SimProbe.Phase.COUNT:
			_phase_col_names.append(StringName("phase%d" % phase))
	return _phase_col_names


static func _part_cols() -> Array[StringName]:
	if _part_col_names.is_empty():
		for part: int in SimProbe.Part.COUNT:
			_part_col_names.append(StringName("part%d" % part))
	return _part_col_names


func _col(name: StringName) -> PackedFloat64Array:
	if not _series.has(name):
		_series[name] = PackedFloat64Array()
	return _series[name]


## The frames to judge, as rows of the frame columns: those of the heavy window (at least
## `heavy_rigs` rigs, `air_heavy_rigs` there) or all, and those that published (1), did not (0) or
## either.
## The rigs a frame needs to be in the heavy window.
func _heavy_rigs() -> int:
	return gate.air_heavy_rigs if arena_kind == ARENA_AIR else gate.heavy_rigs


func _rows(heavy: bool, published: int) -> PackedInt32Array:
	var rows: PackedInt32Array = PackedInt32Array()
	var rigs: PackedFloat64Array = _col(&"rigs")
	var flags: PackedFloat64Array = _col(&"published")
	var heavy_rigs: int = _heavy_rigs()
	for i: int in rigs.size():
		if (not heavy or rigs[i] >= heavy_rigs) and (published < 0 or flags[i] == published):
			rows.append(i)
	return rows


## Of `rows`, those whose frame moved `rows_version` (1) or did not (0), or by another 0/1
## `column` (the frames with a fog update).
func _split(
	rows: PackedInt32Array, changed: int, column: StringName = &"rowchg"
) -> PackedInt32Array:
	var flags: PackedFloat64Array = _col(column)
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in rows:
		if int(flags[i]) == changed:
			out.append(i)
	return out


## The frame's work less its `ticked` handlers, over `rows`.
func _rest_of(rows: PackedInt32Array) -> PackedFloat64Array:
	var work: PackedFloat64Array = _take(&"work", rows)
	var handlers: PackedFloat64Array = _take(&"handlers", rows)
	for i: int in work.size():
		work[i] = maxf(work[i] - handlers[i], 0.0)
	return work


func _take(name: StringName, rows: PackedInt32Array) -> PackedFloat64Array:
	var column: PackedFloat64Array = _col(name)
	var out: PackedFloat64Array = PackedFloat64Array()
	for i: int in rows:
		out.append(column[i])
	return out


func _p(values: PackedFloat64Array, p: int) -> float:
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	return PerfStats.percentile(sorted, p)


## The p95 of a work column over `rows`, each value scaled by its frame's own reference sample
## against `peak_us`, the peak the verdicts use (`ref_peak_used_us`: ADR 0014 section 3's
## per-frame method, with ADR 0067's peak).
func _norm(work: StringName, ref: StringName, rows: PackedInt32Array, peak_us: float) -> float:
	return RefLoop.normalised_p95(_take(work, rows), _take(ref, rows), peak_us)


## The fog patch the same way, on its own samples (`ref`: the top's or the end's), against
## `peak_us`.
func _norm_fog(peak_us: float, ref: StringName = &"fog_ref") -> float:
	return RefLoop.normalised_p95(_col(&"fog"), _col(ref), peak_us)


## 100 x ref_peak / ref_span, the span being the p25 of a class's reference samples: the class
## clock factor, a diagnostic. 0 without samples.
func _speed(refs: PackedFloat64Array) -> float:
	var span: float = _p(refs, 25)
	return 100.0 * _ref_peak_us / span if span > 0.0 else 0.0
