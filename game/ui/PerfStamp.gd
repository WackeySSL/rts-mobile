class_name PerfStamp
extends Node
## A time stamp node of `ProcessProbe` (row 211, the perf arena only): it sits in the tree next to a
## probed node, with that node's `process_priority`, right before it (`begin`) or right after it,
## and writes `Time.get_ticks_usec()` into the probe's preallocated array when its own `_process`
## runs. Nothing else: no aggregation, no allocation, and a bool check when no run is on.

## The probe that files this stamp. Not named `probe`: the snapshot scan reserves that name for the
## runner's worker-owned probe (test_view_reads_snapshot.gd).
var sink: ProcessProbe
var index: int = 0  ## The slot in the probe's stamps: 2 x node for the begin stamp, +1 for the end.


func _process(_delta: float) -> void:
	if sink.on:  # Off outside a run's frame; the one bool check.
		sink.stamps[index] = Time.get_ticks_usec()
