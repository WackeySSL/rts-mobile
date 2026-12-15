# ADR 0067: `ref_peak` bounded by the run's own reference samples

Status: **Accepted** (Michael, 2026-12-15: option (c) alone, with p5 fixed in the method; the
reading rule (d) stays in reserve and follows only if row 216b's card spread is above 5 %). Plan row
216, `docs/plans/2026-12-16-ref-peak.md`.

Amends ADR 0014 §3 (the reference loop and the per-frame normalisation). ADR 0014's text stays as
accepted, and a dated note points here once this is accepted.

## In short
The main-thread CPU verdicts normalise each frame's work against `ref_peak`, today the p25 of one
400 ms burst before the run. That one burst varies by 18 % between cards from the same Pixel 9a
(26 and 22 µs, #1218). It does so because it runs in a different CPU state than the heavy window
it normalises.

Proposed: the verdicts use the lower of two values:
- the burst's p25, as today;
- the p5 of the reference samples that every frame of the run already takes.

No new measurement and no new frame time. Every card key is kept. Old cards keep their meaning.

## Context
- **The verdict.** ADR 0014 §3 with its acceptance note: for the main-thread classes, the p95 over
  frames of `work_i × min(1, ref_peak / sample_i)`. `sample_i` is the frame's own `RefLoop` sample,
  taken after a discarded warm-up run.
- **The peak.** `ref_peak` is the p25 of the second half of the `ref_burst_ms` (400 ms) burst that
  `PerfHud.preflight()` runs before each run (`PerfHud._burst`).
- **Linear sensitivity.** In the heavy frames, `sample_i > ref_peak`, so the verdict is close to
  linear in `ref_peak`. An 18 % spread in the peak is up to an 18 % spread in the verdict.
- **Not sampling noise.** The kept half is about 8,000 samples. What varies is the state the burst
  meets: the schedutil frequency, the core, the heat. The heavy window, 10-60 s later, may run in
  another state.
- **CI is not involved.** CI does not normalise: `tests/perf/*` report raw times and estimates, and
  the Mesa draw-call report only counts.
- **Options weighed in the plan.**
  - (a) The median of N bursts: costs seconds per run and samples the wrong moment.
  - (b) Bursts during the match: hitches that break the pacing verdicts, and it reduces to the
    per-frame samples anyway.
  - (c) This decision.
  - (d) A MARGINAL reading rule, held in reserve.

## Decision
1. **`ref_peak_run_us`** is the p5 of the `ref` samples of every recorded frame of the run (all
   frames, not only heavy ones; frames skipped at the start, P893e, are not recorded). It is
   computed in `PerfHud.summary()`, after the run, outside every timed window. It is 0 when no
   frame was recorded.
2. **`ref_peak_used_us`** is `min(ref_peak_us, ref_peak_run_us)`, ignoring a 0. It is the peak of
   every main-thread verdict: `work_p95_norm_ms`, `work_tick_p95_norm_ms`,
   `work_other_p95_norm_ms` and `fog_update_p95_norm_ms`. Their names do not change.
3. **The card JSON keeps every key and adds:**
   - `ref_peak_run_us`;
   - `ref_peak_used_us`;
   - `ref_peak_from` (`"burst"` or `"run"`);
   - `norm_method` (`"min_burst_run_p5"`).

   `ref_peak_us` and `ref_peak_p95_us` stay the burst's p25 and p95. `speed_*_pct` keep the burst
   as their reference, so a figure above 100 shows that the run's frames outran the burst. A card
   without `norm_method` normalised with the burst alone.
4. **p5 is part of the method, not a tuned threshold** (Michael, 2026-12-15: fixed, no data value).
   - It ignores single timer outliers (1 µs steps on about 22 µs) and still picks the frames that
     ran at the top state.
   - The `ref` samples are spread on purpose (slow frames are what normalisation cancels), so
     their p25 would be slower than the peak.
   - Below about 20 kept samples, p5 is the minimum sample (`PerfStats.percentile` ranks by
     `(p × n + 99) / 100`), so one fast outlier would set the peak; a gate run records thousands of
     frames (at least `heavy_frames_min` 600 heavy ones), so that never happens there.
5. **ADR 0014 §3's guarantees hold.**
   - Normalised ≤ raw, so a raw pass stays a pass.
   - A hot run gets a slower peak, because its own frames are slower.
   - The peak never comes from another run.
   - The worker stays raw.
6. **No limit changes.** `perf_gate.tres` keeps 5.6 / 5.6 / 0.4 ms and every other value. No
   golden hash, no CI job and no sim or view code outside `PerfHud` change.

## Consequences
- The verdicts can only get more lenient than today, and only where the run's own frames prove
  the main thread ran faster than the burst said.
- Two cards from one phone should differ by the in-run p5's own spread instead of the burst's.
  This is expected to be at most about 5 %, but it is not measured. Row 216b measures it on
  Michael's phone. If it is still more than 5 %, the reading rule (d) follows, through Michael.
- Tests that feed fake samples faster than their fake burst change their normalised values. They
  are re-derived, and a new case pins that a run whose samples are all slower than the burst keeps
  today's numbers exactly.
- Comparing an old card with a new one: use the old card's `ref_peak_us` and the new card's
  `ref_peak_used_us`.

## Michael's answers (2026-12-15)
1. (c) alone; (d) stays in reserve, for row 216b's cards only if their spread is above 5 %.
2. p5 is fixed in the method; there is no `ref_run_percentile` in `perf_gate.tres`.
