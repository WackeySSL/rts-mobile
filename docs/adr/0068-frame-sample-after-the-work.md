# ADR 0068: The frame's reference sample after the work

Status: **Accepted, then closed by row 216e** (Michael, 2026-12-16). He answered the four
questions (the recommended answer where there was one; question 2 had none; see "Michael's
answers"). His cards then failed the accept rule for the end keys, so (i) is rejected, row 216f is
not built and the end keys are removed; Michael chose ADR 0067's reading rule (d) instead (see
"Row 216e result"). Proposed 2026-12-15. Plan rows 216d-216f below.

Amends ADR 0014 §3 (where each frame's reference sample is taken, the `ref_span` bullet) and §4
(card keys; at the switch, the keys the main-thread verdicts read). It extends ADR 0067 §1 and §3
to the new samples. ADR 0014's and ADR 0067's texts stay as accepted; dated notes were to point
here at the switch (216f), which row 216e cancelled.

## In short
The main-thread CPU verdicts scale each frame's work by a reference sample taken at the top of the
frame, right after the vsync wait. Row 216b's six cards show that this sample follows a
per-process state that the frame's work does not share:
- the burst peak is the same on all six cards (21.0 µs);
- the raw work is the same within about ±3 %;
- the normalised `work_tick_p95` spreads about ±10 % and splits 3 FAIL / 3 PASS by process.

Decided: take a second sample, the same warm-up and timed run, at the end of the frame's work (the
top of `_on_post_draw`). First it is report-only, next to today's keys. Six fresh cards decide.
If they pass a fixed accept rule, the verdicts switch to it. No limit changes, no new data value.
Outcome (row 216e): they did not pass it, so there is no switch (see "Row 216e result").

## Context
- **The verdict.** ADR 0014 §3, per-frame method (calibration 2026-10-13): per main-thread class,
  the p95 over frames of `work_i × min(1, peak / sample_i)`. `peak` is ADR 0067's
  `ref_peak_used_us`. `sample_i` is frame i's sample.
- **Where the sample is taken.** `PerfHud._process`, priority −1000, the first code of the frame.
  It runs one discarded `RefLoop.run(1000)`, then one timed run, both before `_work_start_usec`.
  The frame's work is the process window (`_work_start_usec` to `_pre_draw_usec`) plus the
  viewport's measured render CPU time. The frame is filed in `_on_post_draw`, after the draw and
  before the `max_fps` limiter's sleep (ADR 0014 Context).
- **What the 2026-10-13 calibration proved.** In one session (one process), the per-frame method
  held C3 and C4 within 3 % across four load modes, where raw moved by up to 26 %. It did not test
  two processes.

### Row 216b's cards
Pixel 9a, ai_4b arena, build `c0d5a5b4c` (ADR 0067's code). Cards 1-3 are process 1 (warm runs
1-3); the app was restarted before cards 4-6 (process 2). `ref_peak_from` is `"burst"` and
`ref_peak_used_us` is 21.0 on all six.

| Card | Process | Burst p25 / p95 µs | `ref_peak_run_us` | `speed_main_pct` | `speed_tick_pct` | `work_tick_p95` raw ms | norm ms (limit 5.6) | norm / raw |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1 | 21.0 / 22.0 | 42.0 | 39.6 | 38.9 | 15.37 | 6.02 FAIL | 0.392 |
| 2 | 1 | 21.0 / 23.0 | 37.0 | 39.6 | 39.6 | 15.44 | 5.84 FAIL | 0.378 |
| 3 | 1 | 21.0 / 22.0 | 42.0 | 39.6 | 38.9 | 15.77 | 5.88 FAIL | 0.373 |
| 4 | 2 | 21.0 / 27.0 | 46.0 | 34.4 | 34.4 | 15.07 | 5.11 PASS | 0.339 |
| 5 | 2 | 21.0 / 22.0 | 49.0 | 34.4 | 34.4 | 14.82 | 4.96 PASS | 0.335 |
| 6 | 2 | 21.0 / 27.0 | 49.0 | 34.4 | 34.4 | 14.99 | 5.25 PASS | 0.350 |

Process 2 only (cards 4 / 5 / 6), raw / norm ms: plain publish frames 14.86 / 5.02, 14.54 / 4.89,
14.81 / 5.20; `work_p95` 13.72 / 4.56, 14.01 / 4.61, 13.99 / 4.76; `work_other_p95` 10.73 / 3.95,
10.84 / 3.89, 11.06 / 4.00.

**What they show:**
- **The burst is stable.** p25 21.0 µs on all six, in both processes (ADR 0067's row 216b result).
- **The raw work is stable.** `work_tick_p95` raw: mean 15.24 ms, range −2.8 % to +3.5 %. The
  process means are 15.53 and 14.96 ms: process 1 is 3.7 % higher.
- **The frame-top samples are not.** `speed_main_pct` 39.6 against 34.4: process 2's frame-top
  samples are about 13-15 % slower (implied class p25 21.0 / 0.396 = 53.0 µs against
  21.0 / 0.344 = 61.0 µs; run p5 37-42 against 46-49 µs).
- **They disagree in direction.** If the work had run 13-15 % slower in process 2, its raw time
  would be about 15 % higher there. It is 3.7 % lower.
- **So the factor adds process noise.** The normalised value has mean 5.51 ms, range −10.0 % to
  +9.3 %, and process means 5.91 and 5.11 ms (a 14.6 % gap). The per-card factor norm / raw
  follows `speed_tick_pct` (about 0.38 against 0.34), not the work.
- **The loop itself is not the cause.** The same loop in the same two processes gave the same
  burst. At full speed it runs alike in both, so layout or code differences between processes do
  not explain the split.

**What they cannot show:**
- Which state the frame-top sample follows. Candidates: the core the thread wakes on, the idle
  exit after the vsync wait, contention with the worker's job. A 1000-step loop of 37-61 µs is far
  shorter than the millisecond scale of governor and scheduler decisions; the 15 ms of work after
  it is not.
- Whether a sample at the end of the work would share the work's state. No such sample was
  recorded.
- Which process is the usual one. One restart gives two processes.
- Whether the work is fully CPU-clock-bound. Render CPU time can include driver waits (ADR 0014,
  Risks).

## Options

### (i) A sample after the work (recommended)
- **What it is.** At the top of `_on_post_draw`, after the existing guard and the P893e skip, run
  the same pair as at the top: one discarded `RefLoop.run(ref_iterations)`, then one timed run.
  The pair runs before the four seams are read and the frame is filed. It is the last main-thread
  code before the limiter's sleep, so it runs in the state the work left: core, clock, caches.
- **Why `_on_post_draw` and not `_on_pre_draw`.** At post-draw, the process window has ended
  (`_pre_draw_usec`) and the render CPU time was measured inside the draw, so the pair lies in no
  timed part by construction. A pre-draw pair would sit between the process window and the
  render; that its time stays out of the measured render time would have to be proven first.
- **Why not the mean of a top and an end sample.** It keeps half of the top's per-process bias.
  If the end sample tracks the work, the mean is worse than the end alone. If it does not, the
  mean does not either. It is dominated.
- **Why the warm-up stays.** 15 ms of view work evicts the loop's code and data much as the
  sleep does. ADR 0014 §3 found a cold sample 19-31 % slow on the VM.
- **Frame-time cost.** One more pair per recorded frame, perf runs only (ADR 0014 §3, "Only on
  perf runs"). From 216b's samples (class p25 about 54-61 µs, the warm-up 7-10 % slower by the
  2026-10-13 calibration): about 0.11-0.13 ms per frame, about 0.8 % of the 16.7 ms period. It is
  outside `work` and inside the interval, where the top pair already is. It shortens the
  limiter's sleep; it can cost a vsync only in a frame already within about 0.13 ms of the
  period. If the top pair is dropped later (question 3), the net cost is 0.
- **Card keys.** Additive in row 216d; every existing key keeps its value and meaning (Decision).
- **ADR 0014 §3's guarantees.** All hold:
  - normalised ≤ raw, since every factor is ≤ 1;
  - a hot run gets a slower burst peak;
  - the peak never comes from another run;
  - the worker stays raw.
- **ADR 0067's guarantees.** They hold for the end keys: their peak is the lower of the burst and
  the p5 of the run's end samples.
- **One honest change.** Today's verdicts can move either way at the switch. If the work runs
  faster than the frame-top sample says, the end sample is faster, its factor larger, and the
  normalised value higher. That is a stricter verdict, not a looser limit.
- **Old cards.** Their `*_norm_ms` keys keep the top method on every card, old and new, so they
  compare directly. Only the verdict moves to the `_norm_end_` keys.
- **Proof.** None yet. Only fresh cards can show whether the end sample tracks the work.

### (iii) Raw work against a burst-scaled device bound
- **What it is.** Drop the per-frame factor for the verdicts. Judge
  `raw × (frame_speed_pct / 100) × (ref_device_peak_us / ref_peak_us)` against the same limits,
  where `ref_device_peak_us` (21.0 on the Pixel 9a) and `frame_speed_pct` (the gate phone's
  calibrated in-frame speed) are two new `perf_gate.tres` keys (rule 5).
- **Frame-time cost.** None; it is computed in `summary()`.
- **Spread.** On these six cards it would be raw's ±3 % at once, because the burst is constant.
- **Why it is not recommended.**
  - **It drops what the calibration proved.** C3 and C4 (2026-10-13) showed raw moving by up to
    26 % with load at equal work, and the per-frame factor cancelling it. (iii) brings back ADR 0014's
    rejected option 1 (raw ms) with one scale factor. Its false failures return whenever a view
    PR changes the load and the governor answers.
  - **The cards cannot test that.** All six hold the load fixed. (iii) looks perfect on them for
    that reason alone.
  - **The calibration sets the verdict.** Calibrated on cards whose raw is 14.8-15.8 ms, the
    bound lands near 15 ms, and the choice of `frame_speed_pct` decides pass or fail.
  - **k loses its definition.** ADR 0014 §3 defines "2021 limit / k" against peak-clock time. (iii)
    defines it against one calibrated frame state.
  - **Normalised ≤ raw is not structural.** It holds only while `ref_peak_us` ≥
    `ref_device_peak_us` and `frame_speed_pct` ≤ 100.
- **What speaks for it.** Every old card can be re-judged offline (raw and `ref_peak_us` are on
  every card). It needs no new measurement.
- **Fresh cards needed.** At least the 216b format to calibrate `frame_speed_pct`, and then a
  load change to show it holds. That is a second calibration, not a check.

### Others, briefly
- **(ii) One factor per run** (burst / p50 of the run's samples). It removes per-frame noise and
  keeps the per-process bias, because it uses the same frame-top samples. It is close to ADR
  0014's class method, which failed C3 and C4 (−10.6 %, +12.4 %).
- **A longer warm-up at the top.** It addresses cold caches only. The 2026-10-13 warm-up was
  already only 7-10 % slower than the sample, and the 216b split is 13-15 %.
- **ADR 0067's reading rule (d), MARGINAL near the limit.** It hides the split near the limit and
  does not remove it. It stays in reserve.

## Decision
Take (i), in three rows, with no verdict change before the cards (accepted 2026-12-16; closed by
row 216e's outcome 3, see "Row 216e result").

1. **Row 216d, report-only.** Each recorded frame also gets an end sample (column `ref_end`, and
   `fog_ref_end` for fog frames), taken as in (i). `record_frame()` gains a last parameter
   `ref_end_usec: int = 0`, so every existing call keeps working. A 0 keeps the raw value, as
   `RefLoop.normalised_p95` already does.
2. **New card keys** (JSON and PerfCard's key list, one card line):
   - `ref_peak_run_end_us`: the p5 of the end samples (ADR 0067 §1's rule on the new column);
   - `work_p95_norm_end_ms`, `work_tick_p95_norm_end_ms`, `work_other_p95_norm_end_ms`,
     `fog_update_p95_norm_end_ms`: ADR 0014 §3's per-frame formula with the end sample, against
     the lower of `ref_peak_us` and `ref_peak_run_end_us` (a 0 ignored, as `used_peak`);
   - `speed_main_end_pct`, `speed_tick_end_pct`, `speed_fog_end_pct`: 100 × `ref_peak_us` / the
     p25 of the class's end samples, as `speed_*_pct`.

   Every existing key keeps its value for the same frames (the tests prove it for fed frames). On
   a phone the end pair (about 0.12 ms) lies in the next frame's top-to-top interval, so the
   interval keys (`frame_p95/p99/max_ms`, `dropped`, `heavy_dropped`, the cadence, the hitches,
   `extra_slots`) can still move; (i)'s frame-time cost and A4 accept that. `norm_method` stays
   `"min_burst_run_p5"`.
3. **Row 216e, the cards.** Their accept rule is fixed here, with no data value, like ADR 0067's p5:
   - **A1:** `ref_peak_us` within ±5 % of its 6-card mean on every card. Otherwise the cards are
     invalid for this question and are repeated once.
   - **A2:** `work_p95_norm_end_ms`, `work_tick_p95_norm_end_ms` and `work_other_p95_norm_end_ms`
     each within ±5 % of their own 6-card mean on every card.
   - **A3:** the gap between the two process means of `work_tick_p95_norm_end_ms` is at most the
     gap of raw `work_tick_p95_ms` on the same cards plus 2 percentage points (both as % of the
     6-card mean).
   - **A4:** the pacing verdicts (ADR 0014 §1) pass on every card, or fail only as on the
     corresponding 216b card.

   On 216b's own numbers, today's method fails A2 (−10.0 %, +9.3 %) and A3 (14.6 % against
   3.7 + 2).
4. **Outcomes of 216e:**
   - **A1-A4 hold and today's method splits again** (fails A2 or A3 on the same cards): (i) is
     proven; row 216f follows after Michael accepts this ADR.
   - **A1-A4 hold, but today's method does not split this time:** the end method is stable, but
     the cards do not show that it cures the split. The lead brings the numbers to Michael
     before 216f.
   - **A2 or A3 fails for the end keys:** the per-process state is not about the sample's moment.
     (i) is rejected and 216f is not done. Michael chooses between (iii), calibrated from 216b's
     and 216e's 12 cards, and ADR 0067's (d). A small row then removes the `_end_` keys or keeps
     them as diagnostics.
   - **A4 fails:** the extra pair costs pacing. Stop, and the lead brings it back.
5. **Row 216f, the switch** (only after outcome 1 and Michael's acceptance):
   - PerfCard's verdict rows for `work_p95_ms` and `work_tick_p95_ms`, and the fog line, read the
     `_norm_end_` keys;
   - `norm_method` becomes `"end_min_burst_run_p5"`, so a card says which sample judged it;
   - the `*_norm_ms` keys stay, still the top method, report-only from then on; the P211 split
     keys (`work_tick_rows_p95_norm_ms`, `work_tick_plain_p95_norm_ms`) stay top-based and
     report-only;
   - ADR 0014 §3 and §4 and ADR 0067 get dated notes (lead).
6. **Unchanged:**
   - every `perf_gate.tres` value, including 5.6 / 5.6 / 0.4 ms;
   - the burst and its seam;
   - the worker verdicts (raw);
   - the pacing and `INVALID` rules;
   - golden hashes, CI jobs, `tests/perf/`;
   - everything in `game/sim`, `native/` and the view.

   Player builds take no samples.

### Code row note: PerfHud.gd is at 999 of 1000 lines
gdlint's file cap leaves no room. Row 216d first moves code out, then adds:
- **Move first** (its own commit, no behaviour change): `run_peak`, `used_peak` and `peak_from`
  with their doc comments (about 30 lines) into `RefLoop.gd`, which already holds
  `normalised_p95`. `tests/ui/test_perf_hud_ref_peak.gd` calls them on `RefLoop`. `REF_FROM_*` may
  stay on PerfHud.
- **Optional:** one `RefLoop` helper that runs the warm-up and the timed run and returns the µs,
  used at the top and the end. It must keep `test_perf_hud_live`'s and `test_perf_hud`'s pinned
  clock/ref order at the top, or re-derive it in the same PR with a comment.
- **Then add** (about +25 lines): the end pair in `_on_post_draw`, the `record_frame` parameter
  and two column appends, and the summary keys.

### Test plan (headless, gdUnit4)
- **Order pin:** in a live frame with the scripted clock and a logging `ref_step`,
  `_on_post_draw` runs warm-up, clock, sample, clock before any seam is read. The end pair lies
  after `_pre_draw_usec`, so `process_usec` is unchanged.
- **Skipped frames:** a frame skipped by P893e takes no end pair.
- **Unchanged keys:** fed frames with end samples that differ from the top samples. Every
  existing key, `*_norm_ms` included, equals today's value exactly; the `_norm_end_` keys follow
  the end column.
- **Formula:** `_norm_end_` ≤ raw; an end sample of 0 keeps the raw value; `ref_peak_run_end_us`
  is the p5 of the non-zero end samples and lowers the end keys' peak only when it is below the
  burst.
- **Key list:** PerfCard's key list and `test_perf_hud_keys` gain the new keys.
- **216f:** a verdict test where the top and end methods disagree shows that the verdict follows
  the end keys, and that `norm_method` is the new value.
- **Not provable headless:** whether the end sample tracks the work. That is row 216e's job.

## Plan rows
| Row | What | Owner | Size | Gate |
| --- | --- | --- | --- | --- |
| 216d | Move `run_peak` / `used_peak` / `peak_from` into `RefLoop` first; then the end pair at the top of `_on_post_draw`, the `ref_end` / `fog_ref_end` columns, `record_frame(..., ref_end_usec := 0)`, the keys of Decision 2, one card line; tests as above. Report-only. | qa-engineer | about 30 moved + 25 new + tests | CI; no look |
| 216e | Michael's cards on a build with 216d: Pixel 9a, ai_4b arena, 3 warm runs ("Run again" twice), app restart, 3 more: 6 cards, conditions as 216b. Paste each card's copy-report JSON. Read: `ref_peak_us`, `ref_peak_run_us`, `ref_peak_run_end_us`, `speed_main_pct` / `_end_pct`, `speed_tick_pct` / `_end_pct`, `work_tick_p95_ms` / `_norm_ms` / `_norm_end_ms`, the same three for `work_p95` and `work_other_p95`, `fog_update_p95_norm_ms` / `_end_ms` (recorded, no rule), `heavy_dropped_pct`, `heavy_cadence_pct`, `heavy_hitches` | Michael, lead | phone | A1-A4 (Decision 3) |
| 216f | Only after outcome 1 and Michael's acceptance: verdicts read the `_norm_end_` keys, `norm_method` `"end_min_burst_run_p5"`, dated notes in ADR 0014 and 0067 | qa-engineer, lead (notes) | about 10 + tests | CI; then one card from Michael showing the new `norm_method` |

## Consequences
- **The verdict follows the work's state, if 216e confirms it.** Two cards of one phone should
  then differ by about raw's noise (about ±3 % on 216b) instead of raw's plus the frame-top
  sample's (about ±10 %).
- **Verdicts may get stricter.** If the end sample runs faster than the frame-top sample, the
  normalised `work_tick_p95` rises, possibly well above 5.6 ms on every card. That would be a
  finding for the view work, not for the method, as ADR 0014's Consequences say of a remaining
  miss. No limit moves with it.
- **Perf frames cost about 0.11-0.13 ms more** until the top pair is dropped (question 3). This is
  outside every timed part.
- **Cross-load tracking is not re-proven.** The 216b format holds the load fixed. C3 and C4 were
  proven for the top sample only. The end sample shares the work's state more closely, so it
  should do at least as well; that is reasoning, not a measurement (question 4).
- **Worker contention.** The end pair may overlap the worker's tick job more often than the top
  pair. The cards include it; they cannot separate it.
- **Comparisons.** A new card's `*_norm_ms` compares with any old card's. After 216f, a new
  card's verdict keys are `*_norm_end_ms`, and `norm_method` says so.

## Questions for Michael
1. Take (i), the end-of-frame sample: report-only first (216d), your 6 cards (216e), then the
   switch (216f)? Or (iii) instead? (Recommended: (i).)
2. Do you accept that the switch may make the main-thread verdicts stricter than today, with no
   limit change? (yes / no)
3. After the switch, keep the frame-top sample as a diagnostic (about 0.12 ms per perf frame,
   direct comparison with old cards), or drop it? (Recommended: keep it for now.)
4. Are two processes with a fixed load enough to accept, or do you also want a load-change check
   (C3/C4-style, a second arena, 3 more cards) before 216f? (Recommended: enough.)

## Michael's answers (2026-12-16)
1. (i), the end-of-frame sample: report-only first (216d), his 6 cards (216e), then the switch
   (216f).
2. Yes: the switch may make the main-thread verdicts stricter, with no limit change.
3. Keep the frame-top sample as a diagnostic for now.
4. Two processes at a fixed load are enough; no load-change check.

## Row 216d note (2026-12-16)
Built as Decision 1 and 2 say, with two differences in form, none in what is measured:
- **No move first.** P211 had already moved `run_peak`, `used_peak` and `peak_from` into
  `PerfSamples` (with the burst), so `PerfHud.gd` had room (971 lines on main before, 996 on
  the PR's head).
- **The end sample is a field, not a parameter.** `record_frame()` already has 10 parameters,
  gdlint's cap. `_on_post_draw` sets `ref_end_usec` before it calls `record_frame()`, which takes
  the value for the frame and clears it. Every existing call works unchanged and files 0 (no end
  sample).

## Row 216e result (2026-12-16)
Michael's six cards: Pixel 9a, ai_4b arena, layer mode all, release build from main e9d12a203;
cards 1-3 are runs 1-3 of one app start, cards 4-6 runs 1-3 after an app restart. Kept verbatim,
not for merge, on branch `claude/dreamy-keller-70kz1e` (60682146e),
`perf-cards/2026-12-16-216e/`. Spread is per card against the 6-card mean; the gap is between the
two process means, as % of the 6-card mean.

| Rule | Measured | Verdict |
| --- | --- | --- |
| A1: `ref_peak_us` within ±5 % | 21 µs on all six (0 %) | holds |
| A2: the three `*_norm_end_ms` within ±5 % | `work_other` −10.5 to +11.4 %; `work` −6.4 to +5.0 %; `work_tick` −4.2 to +5.1 % | fails |
| A3: `work_tick` end gap ≤ raw gap + 2 points | 3.3 % against 1.2 + 2 = 3.2 % | fails, narrowly |
| A4: pacing verdicts | dropped, cadence and hitches pass on all six (`heavy_dropped_pct` at most 0.24 %) | holds |

- **The end sample is bimodal per run, not per process.** `ref_peak_run_end_us` is 42-43 µs on
  cards 1, 4 and 5 and 31-33 µs on cards 2, 3 and 6. `work_other_p95_norm_end_ms` and
  `speed_main_end_pct` follow it (r = −0.98). The moment right after the draw meets a CPU state
  that changes from run to run, so it is noisier than the frame's top, not steadier.
- **Its level is higher.** `work_tick_p95_norm_end_ms` / `work_tick_p95_norm_ms` is 1.16-1.34
  (median 7.37 against 5.87 ms) and `work_p95` 1.05-1.14. The switch would have moved the tick
  verdict to 7.1-7.7 ms against 5.6, by a factor that does not hold still.
- **Today's method did not split this time.** `ref_peak_us` 21 and `speed_main_pct` 39.6 on all
  six; the process gap of `work_tick_p95_norm_ms` is 0.3 %. Spread: `work_tick` −3.2 to +6.3 %
  (only card 6 past ±5 %), `work` −4.5 to +5.4 %, `work_other` −2.1 to +2.5 %.
- **Its verdicts.** `work_tick_p95_ms` fails on all six (5.76-6.32 ms against 5.6) with either
  sample: a finding for row 211's view work, not for the method. `work_p95_ms` straddles its
  limit (5.16-5.70 ms against 5.6: 2 FAIL, 4 PASS), which is where a reading rule helps.

By Decision 4 this is outcome 3: **(i) is rejected and row 216f is not built.**

### Michael's choice (2026-12-16): ADR 0067's (d)
- **Taken: (d), MARGINAL near the limit,** as ADR 0067's plan defines it
  (`docs/plans/2026-12-16-ref-peak.md`, "(d)"). A main-thread verdict (`work_p95_ms`,
  `work_tick_p95_ms`, `fog_update_p95_ms`, all normalised) within `marginal_pct` (5 %) of its
  limit, both edges included, reads MARGINAL instead of PASS or FAIL; the median of the app
  start's last `marginal_runs` (3) valid runs in the same layer mode judges it against the
  unchanged limit. Both values are new `PerfGateDef` / `perf_gate.tres` fields (rule 5); `marginal_pct` 0 turns the rule off.
  Each card adds `marginal_pct` and, per verdict, `<name>_marginal`, `<name>_runs` and
  `<name>_median_ms` (−1 until enough runs). The GATE line reads MARGINAL while its only
  blockers are MARGINAL verdicts waiting for their median ("run again: k of 3 runs"), and PASS
  or FAIL once the median has judged them. No limit moves.
- **Not taken: (iii).** Its spread on these cards is raw's ±3 % only because they hold the load
  fixed; they cannot show what this ADR fears of it, raw moving with load (C3 and C4), and its
  calibration would set the verdict.
- **The `_end_` keys are removed** (row 216, with this result): the end pair, the `ref_end` and
  `fog_ref_end` columns, `ref_end_usec` and the eight keys. Their numbers stay on record in the
  six cards above.
