class_name PerfExtras
extends RefCounted
## The report-only extras of `PerfHud` (row 211): the longest frame split into the parts of the
## main thread's work window and what lies outside it, the tick of the longest AI think, and the
## per-handler time of the `ticked` handlers on publish frames when the perf arena put probes on
## them. No verdict reads anything here.

var probes: Array[HandlerProbe] = []  ## Set by the perf arena; empty elsewhere (no keys then).
## The per-node `_process` time (row 211 PR A), set by the perf arena; null elsewhere (no keys).
var nodes: ProcessProbe = null
var _frame_max_usec: int = -1
## The longest frame's process, render, handlers and think, us.
var _frame_max: PackedInt64Array = PackedInt64Array([0, 0, 0, -1])
var _think_ms: float = 0.0  ## The think collected with the last published tick, 0 for none.
var _think_max_ms: float = 0.0
var _think_max_tick: int = -1
var _wait_max_ms: float = 0.0
var _wait_max_tick: int = -1
var _base: PackedInt64Array = PackedInt64Array()  ## The probes' totals at the top of the frame.
var _flat: PackedFloat64Array = PackedFloat64Array()  ## Per publish frame, a row per probe: ms.


func reset() -> void:
	if nodes != null:
		nodes.reset()
	_frame_max_usec = -1
	_frame_max.fill(0)
	_frame_max[3] = -1
	_think_ms = 0.0
	_think_max_ms = 0.0
	_think_max_tick = -1
	_wait_max_ms = 0.0
	_wait_max_tick = -1
	_flat.clear()


## The run is not recording (finished, or no frame to record): the node stamps stop.
func idle() -> void:
	if nodes != null:
		nodes.stop()


## The probes' totals at the top of a frame.
func begin_frame() -> void:
	if nodes != null:
		nodes.begin_frame()
	if _base.size() != probes.size():
		_base.resize(probes.size())
	for index: int in probes.size():
		_base[index] = probes[index].usec


## A recorded frame: kept when it is the longest so far, with its parts and, when a tick published
## in it, that tick's think (-1 for no tick in the frame); `handlers_usec` is its `ticked` time.
func note_frame(
	interval: int, process: int, render: int, handlers_usec: int, published: bool
) -> void:
	if interval > _frame_max_usec:
		_frame_max_usec = interval
		_frame_max[0] = process
		_frame_max[1] = render
		_frame_max[2] = handlers_usec
		_frame_max[3] = roundi(_think_ms * 1000.0) if published else -1


## The end of a recorded frame: on a heavy publish frame (the window the gate judges) each probe's
## time in it.
func end_frame(heavy_publish: bool, heavy: bool = false) -> void:
	if nodes != null:
		if heavy:  # Only the stamps' differences are taken here, after the draw.
			nodes.collect(heavy_publish)
		else:
			nodes.stop()
	if not heavy_publish or _base.size() != probes.size():
		return
	for index: int in probes.size():
		_flat.append((probes[index].usec - _base[index]) / 1000.0)


## A published tick: its think (0 when none was collected) and the tick of the longest.
func note_think(tick: int, think_ms: float) -> void:
	_think_ms = think_ms
	if think_ms > _think_max_ms:
		_think_max_ms = think_ms
		_think_max_tick = tick


## A published tick's wait of the job on the AI thread's batch (0 for none), ms.
func note_wait(tick: int, wait_ms: float) -> void:
	if wait_ms > _wait_max_ms:
		_wait_max_ms = wait_ms
		_wait_max_tick = tick


## The extra keys of `PerfHud.summary()`. `tick_handler_p95_ms` (name to ms) only with probes.
func summary() -> Dictionary:
	var out: Dictionary = {
		"frame_max_process_ms": _frame_max[0] / 1000.0,
		"frame_max_render_ms": _frame_max[1] / 1000.0,
		# What the interval holds beyond the work window: the draw, the driver, the wait.
		"frame_max_outside_ms": maxf(_frame_max_usec - _frame_max[0] - _frame_max[1], 0) / 1000.0,
		"frame_max_handlers_ms": _frame_max[2] / 1000.0,
		"frame_max_think_ms": -1.0 if _frame_max[3] < 0 else _frame_max[3] / 1000.0,
		"ai_think_max_tick": _think_max_tick,
		"ai_wait_max_tick": _wait_max_tick,
	}
	if not probes.is_empty():
		var by_name: Dictionary = {}
		var width: int = probes.size()
		for index: int in width:
			var column: PackedFloat64Array = PackedFloat64Array()
			for at: int in range(index, _flat.size(), width):
				column.append(_flat[at])
			column.sort()
			by_name[probes[index].label] = PerfStats.percentile(column, 95)
		out["tick_handler_p95_ms"] = by_name
	if nodes != null:
		out.merge(PerfReportKeys.process_nodes(nodes))
	return out
