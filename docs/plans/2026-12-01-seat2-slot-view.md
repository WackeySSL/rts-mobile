# Plan: SEAT2, the seats of one think slot read one view and land together

Date: 2026-12-01. Author: architect, row SEAT2-0, on branch `claude/seat2-docs` (base `main` at
5cb9977). Decision: `docs/adr/0065-ai-think-slots-land-together.md`, **accepted 2026-12-01**
(accepted by Michael 2026-12-01; proposed the same day). SEAT2-0 and SEAT2-1 start now; SEAT2-2 merges only after his yes.

The lead's decisions (2026-12-01): variant A′ (one shared slot view; ADR 0065 §4), with variant A
(hold the Commands only; ADR 0065 §13) as the fallback if A′'s stale drops pass half of ADR 0038
§6's 1 % bound; dummy-vs-dummy follows the same rule, with no flag. Exception 35 is claimed here
(34 is the hq-vehicle plan's). Owners: ai-dev for the code rows (`game/core`, `game/ai`), with a
gameplay-dev review of the `game/sim/PlayerView.gd` lines; the lead for the Actions runs.

## Goal
Remove the seat bias that SEAT1 (#906) left. Balance run 46555591324 (cross, Normal-Normal, seeds
1-20, after SEAT1): the bottom seat (player 2) won 16 of the 17 decisive matches. A local same-tick
probe (seeds 1-12) split about evenly, player 1 5 and player 2 7, but thinking on one tick breaks
ADR 0030 §2-§4's one think a tick. A′ keeps the stagger and one think a tick, and gives every seat
of a slot the probe's condition: one view, one landing step. No shipped mode changes (they seat one
computer).

## Facts the plan rests on (read on `main` 5cb9977)
- The AI reads a `PlayerView`, never a `MatchSnapshot`. `AiDriver.build_views`
  (`game/core/AiDriver.gd:64-78`) builds it with `PlayerView.of` (`game/sim/PlayerView.gd:322`) from
  the World before the step. A view is `duplicate()` copies, its own lists and a copying placement
  input (ADR 0038 §4). So A′'s waiting views live in `AiBatch`/`AiDriver`/`TickJob`; `MatchSnapshot`,
  `MatchRunner` and `CommandQueue` are not touched.
- Today's pipeline: `AiDriver.lagged_tick` (`AiDriver.gd:96-102`) = `batch.collect(out, ended)`,
  then `think_all`. `TickJob.run` (`game/core/TickJob.gd:100-125`): `SYNC` calls `lagged_tick`
  (:108), `WORKER` calls `_threaded_ai` (:132-140: wait `ai_done`, `collect`, `build_views`, post).
  The human's Commands are drained into the job's list before the job
  (`game/core/MatchRunner.gd:726`); the AI batch is appended after them (`AiBatch.collect`,
  `game/core/AiBatch.gd:46-58`). `MatchRunner.start()` waits for the batch and calls `batch.clear()`
  (`MatchRunner.gd:299-302`, `:720`).
- Other callers of `lagged_tick`: `tests/smoke/smoke_run.gd:297` (also used by
  `tests/ai/support/mine_rig.gd` and `tests/missions/support/mission_harness.gd`) and
  `tests/perf/support/ai_perf_run.gd:159`. Keeping the name and signature of `lagged_tick` keeps
  them all on the shipped path without edits.
- Offsets: player p thinks on `tick % 5 == (p + 4) % 5` (`game/ai/OpponentAi.gd:64`); the dummy
  (`data/ai/dummy_*.tres`, period 15, `think_tick` 7) on 6 (player 1) and 7 (player 2).
  `OpponentAi.slot_of` (`:86-89`, SEAT1) works the slot out from the tick; `think` takes
  `slot_of(view.tick)` (`:97`).
- `PlayerView.COMMAND_LAG_TICKS` (`PlayerView.gd:116`) is read by `AiEconomy._place`
  (`game/ai/AiEconomy.gd:332`); stamp comments at `PlayerView.gd:407-414`, `:499-502` and
  `game/ai/AiStrikes.gd:142-147`.
- Every shipped mode seats one computer (`game/ui/menu/MapSelect.gd:173`,
  `game/ui/menu/TutorialStart.gd:31`; `MissionDef.opponents`, no mission data with opponents yet).
  Resume re-runs the AI from tick 0 (`game/core/Restorer.gd:7-9`).

## Affected modules
- `game/core/AiBatch.gd`: the held Commands (`held: Array[Command]`, reused), the slot mask (an
  int), the waiting views (`queued_controllers: Array[AiController]`, `queued_views:
  Array[PlayerView]`, `queued_tick: PackedInt32Array`, `queued_usec: PackedInt32Array`; job thread
  only), `collect` with a `lands` argument, `clear()` drops all of it.
- `game/core/AiDriver.gd`: pure `lands_at(controllers, tick, mask) -> bool` and
  `lag_of(controllers, tick, mask) -> int`; `build_views` builds every view of a slot at its start
  and dequeues later; `lagged_tick` keeps its name and signature (collect or hold, views at a slot
  start, think only the due ones, OR the thinkers into the mask; returns the thinks of this tick);
  `think_all` stays the lag-0 rig.
- `game/core/TickJob.gd`: `_threaded_ai` builds or dequeues, then posts as today; `SYNC` unchanged.
- `game/sim/PlayerView.gd`: `var lag_ticks: int = COMMAND_LAG_TICKS`; comment fixes.
- `game/ai/AiEconomy.gd`: reads `view.lag_ticks`. `game/ai/OpponentAi.gd`: the slot from its own
  think count, seeded at the first think. `game/ai/AiStrikes.gd`: comment fix.
- Test support: `tests/smoke/smoke_run.gd`'s `gone_at_view` (`:295-299`) counts a waiting seat's
  gone-at-view Commands at its think tick.

## Command and data changes
None. No `Command` type or field, no `data/*.tres` change, no `STATE_FORMAT` bump, no `Replay`
format change, no save format change, no kernel. No player-facing control: no `HOW_TO_PLAY` entry.

## Test plan (what is proven headless)
- **Slot table** (`tests/core/test_ai_driver.gd`): `lands_at` and `lag_of` for 1, 2 and 4 seats on
  residues 0-3, human + 3 computers (residues 1-3), same-tick controllers, period-1 controllers,
  the dummy pair (6, 7 of 15); the lag per seat as ADR 0065 §9.
- **One view, one landing** (new, `tests/core/test_seat_slot.gd`): two probe controllers (test-only
  `AiController` in `tests/core/support/`) on residues 0 and 1 log (player, `view.tick`, think tick)
  and tag each Command; after 300 ticks on a `MatchLoop`, every seat of a slot has the same
  `view.tick`, thinks on its own tick, and every Command of the slot is stamped with the slot's
  landing tick, in think order after the human's. Run in `SYNC` and `WORKER`.
- **The human is not held:** a human MOVE submitted on a hold tick is stamped that tick and recorded
  before the AI's; the slot lands the next tick after that tick's human Commands.
- **A lone seat is unchanged:** human + one `OpponentAi`, every AI Command stamped `view.tick + 1`
  and `view.lag_ticks == 1` (pins the shipped path).
- **End and restart:** a match that ends with a held part drops it unsent; `start()` with held
  Commands and waiting views plays the second match to the first one's checkpoint hashes.
- **`think_usec` per think:** with two computers, the snapshots after each think read above 0,
  never on a checkpoint tick (`tests/ui/test_perf_ai.gd`'s 12 in 30 stays as it is).
- **Alias:** `tests/sim/test_player_view_copies.gd` gains "a view held across one step answers as
  built".
- **`SYNC` equals `WORKER`:** `tests/core/test_match_runner_ai_thread.gd` unchanged, and it and the
  new suite run 3 times in a row (thread tests).
- **SEAT2-1 is hash-neutral:** `lag_ticks` defaults to 1 everywhere, and the seeded think count
  equals `slot_of(view.tick)` on every path that thinks on each due tick: every pin and every
  `tests/ai` suite unchanged, asserted by the row's run (a suite that moves stops the row).
- **Mutation testing:** SEAT2-1 (touches `game/sim`): at most 3 mutants (the field default, the
  `AiEconomy` read, the seed). SEAT2-2: at most 10 chosen mutants (the mask OR, the landing
  compare, the lag walk, the collect branch, the dequeue).
- **Balance and perf (GitHub Actions only, SEAT2-3):** see Acceptance.

## Exceptions for re-pins
- **Exception 35 (this plan, ADR 0065).** SEAT2-2 only. Each re-pin lists its pins, old and new,
  in the PR body. Exactly these pins may move:
  - `golden_hash` in `tools/capture/demos/push_short.tres` (:61) and
    `tools/capture/demos/curlew_crags_overview.tres` (:41), checked by
    `tests/tools/test_demo_golden.gd` (both seat two computers, `first_opponent` 1);
  - `tests/smoke/test_smoke_run.gd`: the fixed seeds' stale-drop pins (`:682`, today `[3, 2, 612]`,
    `[0, 0, 599]`, `[0, 0, 491]`) and the smoke's printed hashes;
  - the `dropped_commands == 0` pins on the shipped path: `tests/ai/test_ai_determinism.gd:96`,
    `:119`, `:153`, `tests/perf/test_ai_perf.gd:82`, `tests/perf/test_ai_4b_perf.gd:73`. A moved
    pin becomes the exact measured count (ADR 0038 §6: fixed-seed suites pin exact counts), and
    its stale part must stay at or under half the bound, else the fallback below;
  - `tests/perf/test_ai_perf.gd`'s contact ticks: the `CONTACT` comment's first-move tick and
    margin (`:46-48`, `seen_site_id` at tick 785, 115 ticks). Every `CONTACT` counter must still
    move within the 900 ticks; none leaves the list under this exception.

  **Any other suite that moves stops the row**, and the row reports to the lead. Printed values that
  are not pins (the `perf_ai` and `perf_ai_4b` WATCH hashes) are listed old and new in the PR body.
- **Fallback.** If A′'s stale drops on the smoke's fixed seeds or in the SEAT2-3 sets pass half the
  bound (0.5 %), SEAT2-2 is redone as variant A under the same exception and the balance set is run
  again.

## Stays untouched (assert it in SEAT2-2)
- `tests/perf/test_golden_hashes.gd` (`golden_hex`, `bases_golden_hex`) and `TICK_0_SEED_1` in
  `tests/sim/test_world_hash.gd`: no AI.
- `most_in_a_tick == 1` in `tests/perf/test_ai_4b_perf.gd:94` and `tests/perf/test_ai_perf.gd:104`.
- `tests/ai/test_opponent_def_data.gd`'s residue test (`:400-412`) and the dummy residues in
  `tests/ai/test_ai_def_data.gd`.
- `tests/ui/test_perf_ai.gd`: 12 think ticks in 30, none on a checkpoint tick (`:247-258`).
- Every `tests/ai` lag-0 rig (`AiDriver.think_all` unchanged), `tests/ai/test_opponent_ai.gd`,
  `tests/ai/test_ai_lag_place.gd`, `tests/ai/test_ai_poisoned_view.gd`.
- `tests/ai/test_ai_mines.gd`'s match test (self-consistent, with the stale bound) and
  `tests/missions/test_mission_harness.gd` (one opponent).
- `tests/core/test_match_runner_ai.gd` (one dummy), `tests/core/test_match_runner_ai_thread.gd`
  (`SYNC` equals `WORKER`, comparative), `tests/perf/test_restore_perf.gd` (one computer).
- The tutorial suites, `tests/ui/test_skirmish_routes.gd` and `tests/ui/test_level_choice.gd` (one
  computer); the dummy-vs-dummy self-consistency in `tests/smoke/test_smoke_run.gd` (`:123-157`).
- `MatchSnapshot.gd`, `MatchRunner.gd`, `CommandQueue`, `Replay`, `Restorer.gd`, every kernel in
  `native/`, every `data/*.tres`.

## Rows

| Id | Owner | Depends | What | Test plan | ~Prod lines | Gate |
| --- | --- | --- | --- | --- | --- | --- |
| SEAT2-0 | architect | - | This plan, ADR 0065 (Proposed), dated notes on ADR 0038 §1 and ADR 0030 §2 | 1 docs lens | docs | - |
| SEAT2-1 | ai-dev (gameplay-dev reviews `PlayerView`) | SEAT2-0 | **Hash-neutral:** `PlayerView.lag_ticks` (default `COMMAND_LAG_TICKS`, 1 everywhere), `AiEconomy._place` reads it, stamp comments; `OpponentAi` takes its first think's slot from `slot_of(view.tick)` and each later one as the next (`last_slot` already starts at -1) | every pin unchanged (assert it); `tests/ai` whole; a case for the seeded count against `slot_of` on a rig that starts mid-match (strike suite, `READY` 1000); at most 3 mutants | ~15 | - |
| SEAT2-2 | ai-dev | SEAT2-1; **merges after Michael's yes** | **The slot rule and the waiting views:** `AiBatch` hold, mask and queue; `AiDriver.lands_at`, `lag_of`, `build_views` and `lagged_tick`; `TickJob._threaded_ai`; `lag_ticks` stamped; `think_usec` per think; `smoke_run.gd`'s gone-at-view | the test plan above; re-pins under exception 35; thread suites 3 times; at most 10 mutants; stale drops reported per fixed seed against half the bound | ~180-220 | Michael's yes on ADR 0065 |
| SEAT2-3 | lead | SEAT2-2 merged | **Proof in Actions:** balance runs (cross Normal-Normal seeds 1-20 and ADR 0033's 100-match cross set), stale drops per set against ADR 0038 §6; the Perf AI card on `perf_ai_4b` at the next wave; ROADMAP box if a row exists | CI reports | - | lead |

## Order and lanes
SEAT2-0 and SEAT2-1 in parallel now (docs and a hash-neutral code row; no shared file). SEAT2-2
after SEAT2-1, built and reviewed now, merged after Michael's yes. SEAT2-3 after the merge.
Interactions: any open row in `game/core/AiDriver.gd`, `AiBatch.gd`, `TickJob.gd` or
`game/ai/OpponentAi.gd`; and any row that re-pins the two demo goldens or the smoke's drop pins
(the later merge re-pins on top, the combined tree verified once).

## Acceptance
- The top seat's win share (draws half) is **400-600 ‰** in GitHub Actions on cross Normal-Normal
  seeds 1-20 and on ADR 0033's 100-match cross set.
- Stale drops per set at or under half of ADR 0038 §6's bound; above it, the fallback.
- **`job_p95_ms` under 11.5 ms** on the Perf AI card for `perf_ai_4b` (ADR 0038 §7's P26bz trigger).

*SEAT2-3, 2026-12-10 (sheet row 69):* met in Actions on `main` 462838a6f. The top seat's share is
500 on cross seeds 1-20 and 530 on the 100-match cross set (fossil-mirror 550, renew-mirror 475 on
the pooled 40 after ADR 0033 §8's rerun), and every set's stale drops are under half the bound
(at most 0.08 % a set, 0.42 % a match). The perf item stays open: `perf_ai_4b`'s `job_p95_ms` is
read from the next device Perf AI card. Numbers and runs: `docs/balance/2026-12-10-p822-seat2-3.md`.

## Budget
- Per tick: the mask test is O(n x k), n, k <= 4, no allocation; `held` and the queue arrays are
  reused (`clear()`, not new arrays).
- Memory: about 29 KB held for one tick on `perf_ai_4b`; under 200 KB for at most 3 ticks in the
  worst match (64 x 64, 256 rows, 4 computers). No extra copying (ADR 0065 §10).
- Job thread: a slot start builds every view of the slot (2 on `perf_ai_4b`, about 0.1-0.3 ms more
  on a residue-0 tick), the later ticks of the slot build none; never on a checkpoint tick.

## Risks
- **Lag 2 for both seats** raises expired drops (not counted) and a few stale ATTACKs for both
  seats; the PLACE margin follows `lag_ticks`. The fallback guards the bound.
- **A residual bias** may stay (another cause than the view and the landing); SEAT2-3 shows it.
  Then the lead brings it back to the architect; no tuning hides it.
- **Views held across a step:** safe only while every `PlayerView` field is a copy or an int (ADR
  0038 §4); the alias case pins it.
- **The thread hand-off** gets a queue; it stays on the job thread, and the AI thread still reads
  only the hand-off arrays.
- **A future mission with a human and several computers** inherits a lag of 2-3 for its computers.
- **A pre-SEAT2-2 dev save of a 2-computer match** fails its first checkpoint on resume (existing
  error, no migration); no shipped save is affected.
- **The seeded slot count** differs from `slot_of(view.tick)` only for a rig that skips due ticks
  between thinks of one controller; SEAT2-1 runs the whole `tests/ai` to show none does.
