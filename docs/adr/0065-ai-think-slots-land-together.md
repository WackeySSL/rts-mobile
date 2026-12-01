# ADR 0065: The seats of one think slot read one view and land together

**In short, for Michael:** when two or more computer players are in one match, they now take their
turn on the same picture of the battlefield, and their orders take effect in the same tick. Today
the second computer looks one tick (67 ms) later than the first, and its orders arrive one tick
later. That small difference is enough to make one seat win almost every computer-vs-computer
match in our balance runs, so those runs cannot tell us which faction is stronger. After this
change each computer still thinks on its own tick (so the phone never does two computer turns in
one tick), but both read the picture taken at the first one's tick and their orders arrive
together, one tick after the last of them. A computer then reacts 133 ms after what it saw instead
of 67 ms (200-267 ms with three or four computers). **A match against one computer, which is
every mode in the game today, the tutorial included, does not change at all.** One question at
the end: yes or no.

Status: **accepted, 2026-12-01.** Accepted by Michael 2026-12-01 (yes to the question at the end).
Proposed the same day. Written by the architect in row SEAT2-0 on branch
`claude/seat2-docs` (base `main` at 5cb9977). Plan: `docs/plans/2026-12-01-seat2-slot-view.md`
(rows SEAT2-0 to SEAT2-3). The lead's decisions (2026-12-01): variant A′ (§4, one shared view per
slot), with variant A (§13) as the fallback if A′'s stale drops pass half of ADR 0038 §6's bound;
dummy-vs-dummy matches follow the same rule, with no flag. SEAT2-0 and SEAT2-1 (hash-neutral)
start now; SEAT2-2, which changes the rule, merges only after Michael's yes.

**Amends, once accepted** (dated notes; no accepted line is rewritten). SEAT2-0 places the two
pointer notes marked "now"; the row that accepts this ADR places the rest.
- **ADR 0038 §1** (now): supersedes, for a slot of more than one seat, "So the AI's Commands made
  from the state at tick T enter **step T+1** ... At most one batch is in flight at any time"
  and step 1's "A batch is collected exactly once, in the job of the tick after its views" (§2
  below). A lone seat keeps both.
- **ADR 0038 §4:** "A view or a column is dropped at the end of its think" stands; a view of a
  slot is now held from the slot's first tick until its own think, at most the slot's length
  (§4 below).
- **ADR 0038 §6, the P580 note:** `AiEconomy._place` reads `view.lag_ticks` where it read
  `PlayerView.COMMAND_LAG_TICKS` (§7).
- **ADR 0038 §7:** `think_usec` is stamped in the tick after each think, not "the tick that
  collects the batch" (§6).
- **ADR 0030 §2** (now): the cadence is unchanged; "no two players think on the same tick" becomes
  load-bearing (§1).
- **ADR 0030 §2 and SEAT1 (#906):** `OpponentAi`'s slot comes from its own think count, seeded at
  its first think (§8).

## Context

### What the balance run says
- **Run 46555591324** (GitHub Actions, cross, Normal against Normal, seeds 1-20, on `main` after
  SEAT1, #906): the bottom seat (player 2, `Smoke.SEATS`) won **16 of the 17 decisive matches**.
  ADR 0033 §8's band for a fair seat is a top-seat win share (draws half) of 400-600 ‰; this set
  is far outside it.
- SEAT1 had already removed one seat bias: `OpponentAi.slot_of` took the slot from the shifted
  phase, so player 2 ran its ARMY slot first and every slot four ticks ahead of player 1. Since
  SEAT1 every seat runs ECONOMY, ARMY, INTEL in the same order, one tick after the seat before
  (`game/ai/OpponentAi.gd:86-89`). The bias stayed.
- **A local same-tick probe** (a session, seeds 1-12; not committed) let both seats think on the
  same tick on views of that tick, landing in the same step: **player 1 won 5, player 2 won 7**,
  about even for 12 matches.

### Why the seats of a slot are not equal today (read on `main` 5cb9977)
- The AI reads a `PlayerView`, never a `MatchSnapshot`. `AiDriver.build_views`
  (`game/core/AiDriver.gd:64-78`) builds it with `PlayerView.of` (`game/sim/PlayerView.gd:322`)
  from the World as it stands before the step; a view is its own copies (ADR 0038 §4).
- Player p thinks on `tick % 5 == (p + 4) % 5` (`OpponentAi.gd:64`; ADR 0030 §2): with two
  computers, player 1 on t, player 2 on t+1. Each tick's job collects the batch of the tick before
  and appends it after the human's Commands (`AiBatch.collect`, `game/core/AiBatch.gd:46-58`;
  `AiDriver.lagged_tick`, `AiDriver.gd:96-102`; `TickJob._threaded_ai`,
  `game/core/TickJob.gd:132-140`; the human's drain, `game/core/MatchRunner.gd:726`).
- So inside one slot: player 1 decides on the World before step t and its orders enter step t+1;
  player 2 decides on the World before step t+1, one tick fresher, and its orders enter step
  t+2. Player 2's view does not contain player 1's orders of the slot (they are applied in the
  step after its view was built), but it is a tick newer, and the two seats' orders reach the
  battle a tick apart. Which of the two edges makes the bias is not known; the probe removed both
  and split evenly.

### Why not simply think on the same tick
The probe's condition is the fair one, but thinking on one tick breaks ADR 0030 §2-§4's "at most
one think a tick" (one think's cost on a tick, never on a checkpoint tick), which three suites pin:
- `tests/perf/test_ai_4b_perf.gd:94` and `tests/perf/test_ai_perf.gd:104`: `most_in_a_tick == 1`;
- `tests/ai/test_opponent_def_data.gd:400-412`: players 1-4 on residues 0-3, never on 4;
- `tests/ui/test_perf_ai.gd:247-258`: 12 think ticks in 30, none on a checkpoint tick.

Two thinks on one tick also double the AI thread's work for that tick, which ADR 0038 §3 sized for
one think. So the fix keeps one think a tick and gives every seat of a slot the probe's
information instead.

### Who is affected
Every shipped mode seats **one** computer: skirmish (`game/ui/menu/MapSelect.gd:173`), the
tutorial (`game/ui/menu/TutorialStart.gd:31`), and missions (`MissionDef.opponents`; no mission
data seats one yet). Matches with two or more computers exist only in the smoke and balance
harness (`tests/smoke/smoke_run.gd`), the `perf_ai` and `perf_ai_4b` arenas (`first_opponent` 1),
the capture demos and the dev routes. Resume (ADR 0042) re-runs the AI from tick 0
(`game/core/Restorer.gd:7-9`); no batch is saved.

## Decision

### 1. The slot
A **think slot** starts at a tick on which a controller is due (ADR 0020 §2's turn test,
unchanged) while no slot is open. It goes on to the next tick while that tick has a due
controller and none of its due controllers has thought in this slot yet. The batch keeps the
slot's thinkers as a mask (one bit per controller index, at most 4 controllers), so the test is
O(n x k) with n, k <= 4 and allocates nothing.
- The stagger stays: one think a tick, never on a checkpoint tick (ADR 0030 §2). Its side effect,
  "no two players think on the same tick", is now load-bearing: it is what makes a slot span
  several ticks.
- A slot is at most as long as the number of controllers, so at most 4 ticks.

### 2. The landing tick
The Commands of a slot **land** in one step: the step of the first tick after the slot's last
think (its **landing tick**), after the human's Commands of that tick, in think order (ascending
player, then list order; inside a think, the order the controller appended them). `MatchLoop`
stamps them with the landing tick and records them like a player's, as today. `Sim.step`'s sort
by (tick, player, sequence) is unchanged.
- 2 computers (players 1 and 2, residues 0 and 1): slot {t, t+1}, lands at t+2.
- Human player 1 and computers on players 2-4 (residues 1-3): slot {r1..r3}, lands at r4.
- 4 computers (residues 0-3): slot {r0..r3}, lands at r4, which is the checkpoint residue one time
  in three. ADR 0038 §1 already lets player 4's batch land there: it costs the Commands only, no
  view and no think.
- Dummy against dummy (period 15, player 1 on 6, player 2 on 7): slot {6, 7}, lands at 8. No flag.

### 3. A lone seat stays T+1
A slot with one seat is its own tick, so its Commands enter step T+1, stamped T+1, exactly as
ADR 0038 §1 says today. That covers every shipped mode, the tutorial AI, every single-controller
suite, and controllers due on the same tick (period-1 or period-2 test controllers: the next
tick's due controllers are already in the mask, so the slot closes and lands at T+1).

### 4. Every view of a slot is built before the slot's first step (variant A′)
At the slot's first tick the job builds the `PlayerView` of **every** controller due on any tick
of the slot (walking forward with §1's rule), from the World as it stands before that tick's step,
in think order. Each controller still thinks on its own tick, on that view: the views due now go to
the hand-off (`turn_controllers`, `turn_views`), the rest wait in the batch until their tick. On a
later tick of the slot the job builds no view; it moves the waiting entries due now to the
hand-off. The AI thread still reads only the hand-off.
- A view may be held from the slot's first tick until its think, at most the slot's length. ADR
  0038 §4's rule (every array a view holds is its own copy) is what makes that safe: the steps in
  between write the World, not the view.
- A think's result depends only on its view, its own controller and its own random stream, so A′
  is result-equal to "every seat thinks at t on the view of t, all land at the landing tick": the
  probe's condition, with the slot's length as the lag instead of 1.
- `SYNC` and `WORKER` run one path: one pure `AiDriver` function does collect or hold, the views
  at a slot start, and the thinks due now (inline in `SYNC`); `TickJob` in `WORKER` differs only in
  handing the thinks to the AI thread, as today. `AiDriver.think_all` stays the lag-0 rig of the
  `tests/ai` suites (ADR 0038 §6).

### 5. At most one slot is open
At any time there is one open slot: at most one think on the AI thread, the Commands held from the
slot's earlier thinks, and the views waiting for their tick. All of it lives in `AiBatch`
(`game/core`), outside the World; `MatchSnapshot`, `MatchRunner` and `CommandQueue` do not change.
- **The end of a match** drops the held Commands and the waiting views unsent, as ADR 0038 §1 drops
  a batch collected after `match_end_tick`.
- **A new match:** `MatchRunner.start()` already waits for the batch in flight and calls
  `batch.clear()` (`MatchRunner.gd:299-302`); `clear()` also drops the held Commands, the waiting
  views and the mask.
- **The human is never held:** the human's Commands never enter `AiBatch`; a tap on a tick inside a
  slot is stamped that tick, as today.

### 6. `think_usec` per think
`think_usec` (ADR 0038 §7) is stamped in the snapshot of the tick after **each** think, whether that
tick lands the slot or holds it: the think's own time plus the build time of its own view (a view
built ahead at the slot start is charged to the think it feeds). So the card's `ai_thinks`,
`ai_think_p95_ms` and `tests/ui/test_perf_ai.gd`'s 12 think ticks in 30, none on a checkpoint tick,
keep their meaning.

### 7. `PlayerView.lag_ticks`
`PlayerView` gets `var lag_ticks: int`, the ticks from the view to the step that applies its
Commands. Its default is `COMMAND_LAG_TICKS` (1), which stays as the name of the default; the
driver sets it on every view it builds (a lone seat 1, a slot of k ticks k). It is an int, as ADR
0038 §4 asks of a new field. `AiEconomy._place` (`game/ai/AiEconomy.gd:332`) passes `view.lag_ticks`
to `PlayerView.placement`, so ADR 0038 §6's PLACE margin covers the real lag. The stamp comments in
`PlayerView.gd:407-414` and `game/ai/AiStrikes.gd:142-147` read `view.tick + 1 + lag_ticks`; their
checks use `view.tick + 1` and stay safe, because the charge and offline tests are monotone.

### 8. `OpponentAi`'s slot from its own think count
With A′, `view.tick` is no longer the think tick for a later seat of a slot, so `slot_of(view.tick)`
would give player 2 the wrong slot. `OpponentAi` takes its first think's slot from
`slot_of(view.tick)` (today's formula) and each later think's as the next slot round the three.
On every path that thinks on each due tick (the shipped path, the smoke, the perf runs, the
`tests/ai` rigs that loop over the due ticks) that is today's slot, so the change is hash-neutral
and ships first (SEAT2-1). `slot_of` stays, and `tests/ai/test_opponent_ai.gd` stays valid.

### 9. The lag
Ticks from a view to the step that applies its Commands (think to effect in brackets where it
differs):

| Seats | Today | A′ |
| --- | --- | --- |
| Human + 1 computer (every shipped mode) | 1 | 1 |
| 2 computers (players 1, 2) | 1, 1 | 2, 2 (2, 1) |
| Human + 3 computers (players 2-4) | 1, 1, 1 | 3, 3, 3 (3, 2, 1) |
| 4 computers (players 1-4) | 1, 1, 1, 1 | 4, 4, 4, 4 (4, 3, 2, 1) |
| Dummy against dummy | 1, 1 | 2, 2 (2, 1) |

Every seat of a slot sees the same World and its orders reach it in the same step. A computer's
reaction to a sighting grows by at most 3 ticks (200 ms) in a 4-computer match; the managers'
reaction floor is a slot round (15 ticks, ADR 0030 §2), so the change is small against it.

### 10. The held view's cost (from the code; no timing)
- A view's arrays are `duplicate()`s that share the World's buffers until the World writes one,
  which then forks in the step (ADR 0038 §4). The worst case for a held view is that every buffer
  forks while it is held: the row columns (about 15 int32 per row), its own lists (about 13 B per
  row), the grids (terrain, buildable, move cost, height, terrain cost: 1 B per cell each;
  explored: 1 B per cell per player) and the type tables (about 45 x types x 4 B).
- **`perf_ai_4b`** (54 x 24 = 1,296 cells, about 175 rows, 2 players): about **29 KB** for the one
  view held for one tick.
- **The bound:** a 64 x 64 map (the largest `MapSpec` size), 256 rows (`max_rows`), 4 players:
  about 65 KB per view, at most 3 held: **under 200 KB**, for at most 3 ticks.
- **No extra copies.** The World forks a buffer once per write however many readers share it;
  during step t the snapshot and the first seat's view already share them. Step t+1 no longer has a
  fresh view of the later seat sharing the World's new buffers, so A′ forks fewer arrays than
  today, not more.
- **The job thread's work moves, it does not grow:** a slot start builds 2 views (`perf_ai_4b`)
  instead of 1 on each of two ticks, about 0.1-0.3 ms more on a residue-0 tick, never a
  checkpoint tick. The Perf AI card's `job_p95_ms` trigger (11.5 ms, ADR 0038 §7's P26bz note)
  reads it on the next wave.

### 11. Replay, resume and parity
- **Replay:** the Commands are recorded with their landing stamp by `MatchLoop`, as today. The
  `Replay` format and version do not change, there is no `STATE_FORMAT` bump, `Replay.play` needs no
  AI, and every recorded replay plays to its own hashes (stamps are data).
- **Checkpoints:** the held Commands and the waiting views live outside the World, like today's
  pending batch, so nothing is added to the hashed state.
- **Resume (ADR 0042):** the AI re-thinks from tick 0, so the slot rebuilds itself. Every shipped
  save (one computer) restores unchanged. A dev save of a match with two or more computers made
  before SEAT2-2 fails at its first checkpoint with the existing mismatch error; there is no
  migration.
- **Native and GDScript twins:** no kernel is touched; both implementations get the same Commands,
  so the twin cases (`tests/ai/test_ai_determinism.gd:122-134`) stay equal and move together.
- **`SYNC` equals `WORKER`:** one path (§4); `tests/core/test_match_runner_ai_thread.gd` stays as it
  is and runs 3 times in a row in SEAT2-2.

### 12. Stale drops
A lag of 2 to 4 ticks lets more Commands expire (their unit or target died in between; not
counted, ADR 0038 §6's P301 note) and a few more go stale. ADR 0038 §6's bound (1 %) and its rule
apply: **if A′'s stale drops on the smoke's fixed seeds or in the SEAT2-3 balance sets pass half
the bound (0.5 %), SEAT2-2 falls back to variant A (§13) and the balance set is run again.**
`smoke_run.gd` counts a waiting seat's gone-at-view Commands at its think tick, one tick after
its view: conservative (it may count a lag-expired drop as stale, never the other way).
- **Amendment (2026-12-01, SEAT2-4, lead's decision within this ADR):** the count is now exact.
  `smoke_run.gd` checks a waiting seat's Commands for "gone at view" against the ids and owners of
  the World of its view tick (the slot's first tick), not of its think tick: gone at the view is
  stale, alive at the view and gone at the landing is expired (excused, ADR 0038 §6). The bound,
  the limit and the 0.5 % trigger are unchanged. Cause: s18's read of balance run 46651364633
  (normal,hard ladder seeds 6, 8, 10, Hard in seat 2 over the smoke's limit; 5 of 6 drops on seed
  6 were lag, a focus-fire target alive at the view that died in the slot's first step), and main
  run 46622510628 (normal,hard seed 6 at 4 of 479, 0.84 %). Re-measured on the SEAT2-4 branch
  (balance run 46665076868, its ten AI-vs-AI shards): 13 stale of 76,809 Commands sent (0.017 %), the worst
  match 0.418 % (normal,hard ladder), no match over the limit. Under 0.5 %: A′ stays, no fallback
  to variant A.

### 13. Variant A, the fallback
Each seat thinks on its own tick on a view of its own tick, as today, and its Commands are held
until the landing tick (§1-§3, §5-§7 unchanged; no waiting views, no change to `OpponentAi`). Lags
for 2 computers 2, 1; for human + 3 computers 3, 2, 1; for 4 computers 4, 3, 2, 1. It removes the
landing gap but leaves the later seat a fresher view and a shorter lag. It is about 100 production
lines against A′'s 180-220.

### 14. What is proven headless
- The slot and landing table in `tests/core/test_ai_driver.gd` (1, 2 and 4 seats, same-tick and
  period-1 controllers, the dummy pair, the lag per seat as §9).
- A new suite: two probe controllers on residues 0 and 1 log their view and think ticks and tag
  their Commands; over 300 ticks on a `MatchLoop`, every seat of a slot has the same `view.tick`
  and every Command of the slot is stamped with the slot's landing tick, in `SYNC` and `WORKER`.
- The human is not held; a lone seat lands at `view.tick + 1`; the end and a restart drop a held
  slot; a view held across one step answers as built (`tests/sim/test_player_view_copies.gd`).
- Acceptance (GitHub Actions, the lead, SEAT2-3): the top seat's share 400-600 ‰ on cross
  Normal-Normal seeds 1-20 and on ADR 0033's 100-match set; the Perf AI card on `perf_ai_4b`
  keeps `job_p95_ms` under 11.5 ms.

## Consequences
- The balance runs judge factions again, not seats; ADR 0033's seat acceptance can be re-read.
- In matches with two or more computers each computer reacts 1-3 ticks later than today (§9). A
  future mission with a human and several computers inherits that; one computer stays at 1.
- About 180-220 production lines in `game/core` (`AiBatch`, `AiDriver`, `TickJob`), one int field
  in `PlayerView`, two lines in `game/ai`; no change in `game/sim`'s rules, no Command change, no
  data change, no save format change.
- AI-vs-AI trajectories move: the two capture demos' `golden_hash`, the smoke's fixed-seed drop
  pins, and the `dropped_commands == 0` pins of the suites that play the shipped path with two
  computers are re-pinned under the plan's exception 35, and only those.
- Up to 200 KB more held between ticks in a 4-computer match, about 29 KB on `perf_ai_4b`; no
  extra copying.

## Options considered
- **Think on the same tick** (the probe): fair, but breaks ADR 0030's one think a tick (three
  pinned suites, Context) and doubles a tick's AI work. Rejected.
- **Variant A** (hold the Commands only): smaller, but keeps the later seat's fresher view, the
  same direction as the bias we measure; with 20-seed runs a residue could not be told from noise.
  Kept as the fallback (§13).
- **Rotate which seat thinks first, slot round by slot round:** moves the residues that ADR 0030 §2
  and its data test pin, and only averages the edge over time instead of removing it inside a
  fight. Rejected.
- **An opt-in flag for dummy-vs-dummy:** more code (a landing per part) for no pin; the generic
  rule covers it. Rejected (the lead, 2026-12-01).

## Question for Michael
1. **Should computer players in the same match take their turn on the same picture and act
   together?** **Yes (rec.):** the seat bias in computer-vs-computer matches goes, so the balance
   runs measure the factions; a game against one computer does not change. No: the balance runs
   keep favouring one seat, and we look for another fix.
