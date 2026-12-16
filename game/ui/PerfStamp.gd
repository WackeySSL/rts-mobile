class_name PerfStamp
extends Node
## A time stamp node of `ProcessProbe` (row 211, the perf arena only): it sits in the tree next to a
## probed node, with that node's `process_priority`, right before it (`begin`) or right after it,
## and writes `Time.get_ticks_usec()` into the probe's preallocated array when its own `_process`
## runs. Nothing else: no aggregation, no allocation, and a bool check when no run is on.

var probe: ProcessProbe
var index: int = 0  ## The slot in the probe's stamps: 2 x node for the begin stamp, +1 for the end.


func _process(_delta: float) -> void:
	if probe.on:  # Off outside a run's frame; the one bool check.
		probe.stamps[index] = Time.get_ticks_usec()
