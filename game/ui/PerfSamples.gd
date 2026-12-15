class_name PerfSamples
extends RefCounted
## The pure sample arithmetic of `PerfHud` (split out of it, P211, no change in what it does): the
## run's reference peak (ADR 0067), counts and percentages over a column, the frame slots beyond
## the period, and the burst of the reference loop.


## ADR 0067, `ref_peak_from`: the run's peak decides when it is measured and lower (or no burst).
static func peak_from(burst_us: float, run_us: float) -> String:
	if run_us > 0.0 and (burst_us <= 0.0 or run_us < burst_us):
		return PerfHud.REF_FROM_RUN
	return PerfHud.REF_FROM_BURST


## ADR 0067: the p5 of a run's frame reference samples (frames without one, 0, left out), 0 for
## none. A sample is the wall time of a fixed loop, so the run's frames prove the main thread ran
## at least this fast; p5 leaves single timer outliers out.
static func run_peak(samples: PackedFloat64Array) -> float:
	var kept: PackedFloat64Array = PackedFloat64Array()
	for sample: float in samples:
		if sample > 0.0:
			kept.append(sample)
	if kept.is_empty():
		return 0.0
	kept.sort()
	return PerfStats.percentile(kept, PerfHud.RUN_PEAK_PERCENTILE)


## ADR 0067: the peak of the main-thread verdicts, the lower of the burst's and the run's, a 0
## (none measured) ignored; 0 when neither was.
static func used_peak(burst_us: float, run_us: float) -> float:
	if burst_us <= 0.0:
		return maxf(run_us, 0.0)
	if run_us <= 0.0:
		return burst_us
	return minf(burst_us, run_us)


## How many of `values` are above `limit` (`op` 1), at least it (0) or up to it (-1).
static func count(values: PackedFloat64Array, limit: float, op: int) -> int:
	var n: int = 0
	for value: float in values:
		n += int(value > limit if op > 0 else (value >= limit if op == 0 else value <= limit))
	return n


static func pct(part: int, total: int) -> float:
	return 100.0 * part / total if total > 0 else 0.0


## The intervals by slots beyond `period` (slot `slot_ms` long), rounded up from `drop_slots` of a
## slot (so a dropped frame has one extra slot at least): 0, 1, 2 and 3 or more.
static func extra_slots(
	intervals: PackedFloat64Array, period: float, slot_ms: float, drop_slots: float
) -> Array:
	var bins: Array = [0, 0, 0, 0]
	for interval: float in intervals:
		var extra: int = floori((interval - period) / slot_ms + drop_slots) if slot_ms > 0.0 else 0
		bins[clampi(extra, 0, 3)] += 1
	return bins


## How many entries of `values` are above 0.
static func count_above_zero(values: PackedFloat64Array) -> int:
	var n: int = 0
	for value: float in values:
		if value > 0.0:
			n += 1
	return n


## The back-to-back runs of one burst (`span_ms`, `iterations` each), keeping the second half: their
## times in us, by `clock` (usec) and `ref_step`.
static func burst(
	clock: Callable, ref_step: Callable, span_ms: int, iterations: int
) -> PackedFloat64Array:
	var kept: PackedFloat64Array = PackedFloat64Array()
	var start: int = int(clock.call())
	var span: int = span_ms * 1000
	var at: int = start
	while at < start + span:
		var began: int = at
		ref_step.call(iterations)
		at = int(clock.call())
		if began >= start + (span >> 1):
			kept.append(at - began)
	return kept


## The names of the phases whose bit is set in `mask` (a library's phases()), in id order.
static func phase_names(mask: int) -> Array:
	var names: Array = []
	for phase: int in SimProbe.Phase.COUNT:
		if (mask >> phase) & 1 == 1:
			names.append(SimProbe.PHASE_NAMES[phase])
	return names
