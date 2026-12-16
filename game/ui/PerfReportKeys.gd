class_name PerfReportKeys
extends RefCounted
## The work-window, pacing, job, tick, flow, AI think and wait, phase and part keys of
## `PerfHud.summary()` (split out of it, row 211 PR 4, no change in what they hold): percentiles
## over the run's recorded columns. Only `PerfHud` calls it; the keys are merged into the report.


## The per-node `_process` p95 (ms) on the heavy window's publish frames and on its other frames,
## by node name, and how many nodes run a `_process` the probe did not stamp (row 211 PR A,
## report-only; `ProcessProbe`). Built after the draw, when the card is read.
static func process_nodes(probe: ProcessProbe) -> Dictionary:
	var tick: Dictionary = {}
	var other: Dictionary = {}
	for slot: int in probe.labels.size():
		if not probe.alive(slot):
			continue
		tick[probe.labels[slot]] = _p(probe.tick_ms[slot], 95)
		other[probe.labels[slot]] = _p(probe.other_ms[slot], 95)
	return {
		"tick_process_p95_ms": tick,
		"other_process_p95_ms": other,
		"tick_process_unprobed": probe.unprobed(),
	}


## The frame pacing keys over every frame's intervals `everything` and the heavy window's
## `heavy_ms` (ms), with the period, the dropped-frame limit and the slot, ms, and the gate.
static func pacing(
	everything: PackedFloat64Array,
	heavy_ms: PackedFloat64Array,
	period: float,
	drop: float,
	slot_ms: float,
	gate: PerfGateDef
) -> Dictionary:
	var tick_ms: float = MatchRunner.TICK_USEC / 1000.0
	var mean_ms: float = PerfStats.mean(everything)
	var heavy_mean_ms: float = PerfStats.mean(heavy_ms)
	var dropped: int = PerfSamples.count(everything, drop, 1)
	var heavy_dropped: int = PerfSamples.count(heavy_ms, drop, 1)
	return {
		"fps_avg": 1000.0 / mean_ms if mean_ms > 0.0 else 0.0,
		"frame_p50_ms": _p(everything, 50),
		"frame_p95_ms": _p(everything, 95),
		"frame_p99_ms": _p(everything, 99),
		"frame_max_ms": _p(everything, 100),
		"period_ms": period,
		"drop_ms": drop,
		"dropped": dropped,
		"dropped_pct": PerfSamples.pct(dropped, everything.size()),
		"heavy_dropped": heavy_dropped,
		"heavy_dropped_pct": PerfSamples.pct(heavy_dropped, heavy_ms.size()),
		"cadence_pct": 100.0 * period / mean_ms if mean_ms > 0.0 else 0.0,
		"heavy_cadence_pct": 100.0 * period / heavy_mean_ms if heavy_mean_ms > 0.0 else 0.0,
		"hitches": PerfSamples.count(everything, tick_ms, 0),
		"heavy_hitches": PerfSamples.count(heavy_ms, tick_ms, 0),
		"extra_slots": PerfSamples.extra_slots(everything, period, slot_ms, gate.drop_slots),
		"jitter_pct":
		PerfSamples.pct(PerfSamples.count(everything, gate.jitter_ms, -1), everything.size()),
		"heavy_jitter_pct":
		PerfSamples.pct(PerfSamples.count(heavy_ms, gate.jitter_ms, -1), heavy_ms.size()),
	}


## The work-window keys of `PerfHud.summary()`: the heavy window and the publish, rows, plain, fog,
## nofog and other frames, raw and normalised against `used_us` (and, report-only, the sample after
## the draw against `used_end_us`, ADR 0068), the tick's handlers and the fog patch. The peaks are
## passed in (ADR 0067), so no earlier summary's or run's peak can be read.
static func window(hud: PerfHud, used_us: float, used_end_us: float) -> Dictionary:
	var heavy: PackedInt32Array = hud._rows(true, -1)
	var publish: PackedInt32Array = hud._rows(true, 1)
	var other: PackedInt32Array = hud._rows(true, 0)
	var rows_only: PackedInt32Array = hud._split(publish, 1)  # P211: merge frames and the rest.
	var plain_only: PackedInt32Array = hud._split(publish, 0)
	var fog_only: PackedInt32Array = hud._split(publish, 1, &"fogupd")  # Row 211: fog update or none.
	var nofog_only: PackedInt32Array = hud._split(publish, 0, &"fogupd")
	return {
		"work_p95_ms": hud._p(hud._take(&"work", heavy), 95),
		"work_p95_norm_ms": hud._norm(&"work", &"ref", heavy, used_us),
		"work_tick_p95_ms": hud._p(hud._take(&"work", publish), 95),
		"work_tick_p95_norm_ms": hud._norm(&"work", &"ref", publish, used_us),
		"work_tick_rows_p95_ms": hud._p(hud._take(&"work", rows_only), 95),
		"work_tick_rows_p95_norm_ms": hud._norm(&"work", &"ref", rows_only, used_us),
		"work_tick_rows_frames": rows_only.size(),
		"work_tick_plain_p95_ms": hud._p(hud._take(&"work", plain_only), 95),
		"work_tick_plain_p95_norm_ms": hud._norm(&"work", &"ref", plain_only, used_us),
		"work_tick_plain_frames": plain_only.size(),
		"work_tick_fog_p95_ms": hud._p(hud._take(&"work", fog_only), 95),
		"work_tick_fog_p95_norm_ms": hud._norm(&"work", &"ref", fog_only, used_us),
		"work_tick_fog_frames": fog_only.size(),
		"work_tick_nofog_p95_ms": hud._p(hud._take(&"work", nofog_only), 95),
		"work_tick_nofog_p95_norm_ms": hud._norm(&"work", &"ref", nofog_only, used_us),
		"work_tick_nofog_frames": nofog_only.size(),
		"tick_handlers_p95_ms": hud._p(hud._take(&"handlers", publish), 95),
		"tick_rest_p95_ms": hud._p(hud._rest_of(publish), 95),
		"tick_runner_p95_ms": hud._p(hud._take(&"runner", publish), 95),
		"work_other_p95_ms": hud._p(hud._take(&"work", other), 95),
		"work_other_p95_norm_ms": hud._norm(&"work", &"ref", other, used_us),
		"fog_update_p95_ms": hud._p(hud._col(&"fog"), 95),
		"fog_update_p95_norm_ms": hud._norm_fog(used_us),
		# ADR 0068 (row 216d): the same with the sample after the draw; no verdict reads them yet.
		"work_p95_norm_end_ms": hud._norm(&"work", &"ref_end", heavy, used_end_us),
		"work_tick_p95_norm_end_ms": hud._norm(&"work", &"ref_end", publish, used_end_us),
		"work_other_p95_norm_end_ms": hud._norm(&"work", &"ref_end", other, used_end_us),
		"fog_update_p95_norm_end_ms": hud._norm_fog(used_end_us, &"fog_ref_end"),
		"fog_updates": hud._col(&"fog").size(),
	}


## The job keys, from the run's `series` (the card's columns by name), the per-phase sums in us and
## the ticks they were summed over.
static func job(series: Dictionary, phase_sum: PackedFloat64Array, phase_ticks: int) -> Dictionary:
	var phases: Array = []
	var phases_plain: Array = []
	var parts_mean: Array = []
	var parts_plain: Array = []
	for part: int in SimProbe.Part.COUNT:
		var column: PackedFloat64Array = _col(series, PerfHud.part_cols()[part])
		parts_mean.append(PerfStats.mean(column))
		parts_plain.append(_p(column, 95))
	for phase: int in SimProbe.Phase.COUNT:
		phases.append(phase_sum[phase] / 1000.0 / maxi(phase_ticks, 1))
		phases_plain.append(_p(_col(series, PerfHud.phase_cols()[phase]), 95))
	return {
		"tick_p50_ms": _p(_col(series, &"step"), 50),
		"tick_p95_ms": _p(_col(series, &"step"), 95),
		"tick_max_ms": _p(_col(series, &"step"), 100),
		"job_mean_ms": PerfStats.mean(_col(series, &"job")),
		"job_p50_ms": _p(_col(series, &"job"), 50),
		"job_p95_ms": _p(_col(series, &"job"), 95),
		"job_p99_ms": _p(_col(series, &"job"), 99),
		"job_max_ms": _p(_col(series, &"job"), 100),
		# Row 211 PR 4, report-only: the worker's free of the retired snapshot at the start of its
		# job, outside `job_ms` but inside the post-to-done latency (so inside late and held ticks).
		"job_discard_p95_ms": _p(_col(series, &"discard"), 95),
		"job_discard_max_ms": _p(_col(series, &"discard"), 100),
		"job_discards": _col(series, &"discard").size(),
		"flow_slice_p95_ms": _p(_col(series, &"flow"), 95),
		# P185, report-only: the computer players' time over the ticks on which one thought.
		"ai_think_p95_ms": _p(_col(series, &"think"), 95),
		"ai_think_max_ms": _p(_col(series, &"think"), 100),
		"ai_thinks": _col(series, &"think").size(),
		# P303, report-only (ADR 0038 section 7): the job's wait on the AI thread's batch.
		"ai_wait_p95_ms": _p(_col(series, &"ai_wait"), 95),
		"ai_wait_max_ms": _p(_col(series, &"ai_wait"), 100),
		"ai_waits": PerfSamples.count_above_zero(_col(series, &"ai_wait")),
		"phases_ms": phases,
		# ADR 0013 section 15 (printed, no verdict): the ticks that are not checkpoint ticks, and
		# the job time beyond Sim.step on both kinds.
		"phases_p95_noncp_ms": phases_plain,
		# P893d, report-only: inside ECONOMY its sub-steps, inside INTENTS the line checks
		# (`SimProbe.PART_NAMES`), mean and p95 over the ticks that are not checkpoint ticks.
		"parts_noncp_ms": parts_mean,
		"parts_p95_noncp_ms": parts_plain,
		"job_p95_noncp_ms": _p(_col(series, &"job_plain"), 95),
		"job_minus_step_p95_cp_ms": _p(_col(series, &"diff_cp"), 95),
		"job_minus_step_p95_noncp_ms": _p(_col(series, &"diff_plain"), 95),
	}


static func _col(series: Dictionary, name: StringName) -> PackedFloat64Array:
	return series.get(name, PackedFloat64Array())


static func _p(values: PackedFloat64Array, p: int) -> float:
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	return PerfStats.percentile(sorted, p)
