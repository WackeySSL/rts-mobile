# ADR 0069: Easy and Normal hold back to the player's level; Hard plays to win

**In short, for Michael:** on Easy and Normal the computer keeps its army at a share of yours
(Easy about 25 % since 2026-12-22 and Normal about 70 % since 2026-12-23; 70 % and 105 % at first). It never gets stronger than it is today, so playing better
always pays. Hard does not change: no cap, no cheats. To know your strength the computer reads
three totals of yours (army value, armed buildings, harvesters), even under fog, but only to hold
itself back. The player is not told. Michael answered the six questions on 2026-12-16 (end).

Status: **accepted (Michael, 2026-12-16)**; proposed the same day. Written by the architect in row ADAPT0 on branch
`claude/adaptive-difficulty-plan` (base `main` at de0eda4b1), from Michael's idea of 2026-12-16.
Plan: `docs/plans/2026-12-16-adaptive-ai-difficulty.md` (rows ADAPT0 to ADAPT7).

**Amends, once accepted** (dated notes; no accepted line is rewritten):
- **ADR 0030 §8** ("Vision: never. Every level reads only `PlayerView`"): one exception, the
  cap-only strength read of §2 below.
- **ADR 0020 §1** (`PlayerView`): unchanged; the read is a separate object beside it (§2).
- **GDD "AI difficulty"** and its subsection "How difficulty is judged" (PR #1242, pending): one
  line each for the cap and the fairness rule.

## Context

- Michael, 2026-12-16: whether Easy, Normal or Hard feels easy depends on the player. On Easy and
  Normal the AI should follow the level the player is at. On Hard it should do its best to wipe the
  opponent out.
- Levels are data (`AiDifficultyDef`; `data/ai/difficulty/{easy,normal,hard}.tres`, ADR 0030 §6).
  One code path reads them.
- GDD "How difficulty is judged" (pending, PR #1242): AI-vs-AI runs measure stability, order and
  balance, not felt difficulty. Human playtests decide (ROADMAP row AI-H1).
- Waves are sized in `AiArmy._launch` (`_strength`, `_cap_wave`, `wave_max_value`). From
  `all_in_tick` every unit joins and the wave cap is off. So a wave cap alone cannot cap the army.
- `PlayerView` exposes no enemy totals, credits or queues. Easy sends no scout
  (`scout_interval_ticks = 0`).
- `AiArmy.gd` has 995 lines and `PlayerView.gd` 1000 (gdlint cap 1000).
- Missions `c1m6` and `c2m6` load `easy.tres`.

## Decision (proposed)

### 1. In-match cap, never a boost
- New `AiDifficultyDef` fields, all 0 = off (plan §4): `adapt_army_percent`,
  `adapt_defence_percent`, `adapt_floor`, `adapt_window_ticks`, `adapt_wave_percent`. Starting
  values: Easy 70/50/2000/900/80, Normal 105/50/3000/900/80, Hard all 0.
- Cap = `max(adapt_floor, (player army peak + player defence peak x adapt_defence_percent / 100) x
  adapt_army_percent / 100)`, peaks over `adapt_window_ticks`. Integers only.
- **`AiProduction` holds the army:** no QUEUE of a combat type while own army value + queued value
  + its cost would pass the cap. This also bounds the all-in.
- **`AiArmy` keeps attacking:** the launch value becomes `min(_strength(n), max(adapt_floor, cap x
  adapt_wave_percent / 100))`. Never before `wave_first_tick`.
- The cap only removes actions. The AI never plays above its level as it is today.
- Hard: no cap. Today's behaviour, no cheats.
- The frozen copies under `data/dev/arena/` name no new field, so `perf_ai` and the perf goldens
  hold.

### 2. Fairness: read only to hold back
- **Rule:** the AI may read the player's strength only to hold itself back, never to gain an
  advantage. It stands next to the GDD's "No extra vision".
- **What is read:** `army_value` (combat units, cost scaled by hp), `defence_value` (complete armed
  buildings, same formula), `harvesters` (for the optional economy pace). Totals only: no row, no
  cell, no type.
- **How (variant A, recommended):** a new pure `game/sim/SideStrength.gd`, filled by
  `game/core/AiDriver` from the World at the same tick as the seat's view, into holders on the
  controller. `PlayerView` stays "what the player knows".
- **Guards:** only `OpponentAi` and `AiAdapt` name `SideStrength` in `game/ai` (a project scan
  test pins it). `AiAdapt` writes only the cap and the launch value into `AiMemory`. A new reader
  needs a new ADR.
- **Why fair:** the read can only lower the AI's output. It never targets, scouts or counters. A
  hidden army raises the cap, but never above what today's AI builds anyway.

### 3. Who is adapted to
- `MatchRunner` gives each `OpponentAi` an `adapt_target`: the human seat in a Skirmish, 0
  elsewhere (missions, tutorial lessons, AI-vs-AI smoke and balance runs).
- It comes from the recorded setup, so no new replay field. Balance runs and row AI1 are
  unaffected.

### 4. Determinism and cost
- Read at the view's tick: no clock, no RNG, no float, no Node, no World write. No hash,
  `STATE_FORMAT` or golden changes.
- Peak ring and cap: ints in `AiMemory`, sized at create. No new RNG draw.
- Cost: one pass over the rows per think of an adapting seat (every 5 ticks). Nothing runs when the
  level or the target is 0.

### 5. Order of work
- `AiArmy` is split first, with no behaviour change (row ADAPT1). Row 227 (s13) is already
  splitting it, so ADAPT1 is that split, not a second one; candidate home for wave sizing:
  `game/ai/AiWaveSize.gd`.
- Economy pace (`adapt_harvester_percent`) and the between-match notch (phase 2) are separate
  rows. No UI copy (Question 4: no).

## Consequences

- Easy and Normal follow a weak player down. A strong player meets today's level.
- Hard keeps today's code. Its strength stays a tuning question for AI-H1 (and ADR 0030 answer
  1 C).
- ADR 0030 §8's vision rule gets one narrow, guarded exception.
- AI-vs-AI runs do not exercise the cap. Only the scripted-player suites do. Felt difficulty is
  judged in AI-H1.
- Risks (plan §7): visible sandbagging, a too-passive Easy, turtling players stalling matches
  (floor and armed buildings counted), and creep of the fog-free read (scan test).

## Alternatives considered

- **Follow both ways (rubber band):** the AI also rises above its level against a strong player.
  Rejected: it punishes good play and makes a win feel taken away.
- **Cap the waves only:** the home army still grows and the all-in sends it all. Rejected as the
  main lever; kept as the launch value.
- **Fog-bound read only (variant B):** keeps the vision rule fully. But Easy sends no scout, so it
  would read almost nothing, and a hidden army would not count. Kept as Question 6's other option.
- **Strength as a field of `PlayerView`:** blurs "what the player knows", and the file is at the
  line cap. Rejected.
- **Between matches only:** simpler in-match code, but cannot react to a player who changes pace
  within a match. Kept as phase 2.
- **Income bonus or penalty:** changes the rules, not the play. Rejected; ADR 0030 §8 stays.
  (Row 276 takes the penalty for Easy after all: note of 2026-12-22 at the end.)

## Questions for Michael

Answered by Michael on 2026-12-16: yes to 1, 2, 3, 5 and 6; no to 4.

1. **Cap only, or follow both ways?** Recommended: **cap only.** The level as it is today is the
   ceiling, so better play always pays. A strong player picks the next level.
   **Answer: yes, cap only, never a boost.**
2. **The shares.** Recommended: **Easy 70 %, Normal 105 %** of your strength, with a floor so the
   computer still attacks. These are starting values; your AI-H1 games tune them.
   **Answer: yes, Easy 70 % and Normal 105 % with the floor, as starting values for AI-H1.**
3. **In-match only, or also between matches?** Recommended: **in-match first.** The between-match
   notch (and "Try Normal") only if AI-H1 on the adaptive build shows the need. It needs save data
   and a rule for "an easy win".
   **Answer: yes, in-match first; the between-match notch is phase 2, only if AI-H1 shows the
   need.**
4. **Tell the player?** Recommended: **yes.** For example Easy "Holds back to your level.", Normal
   "Matches your level." A hidden adjustment that a player finds feels like cheating.
   `docs/HOW_TO_PLAY.md` changes in the same PR.
   **Answer: no. The player is not told: no picker text and no HOW_TO_PLAY entry.**
5. **Does Hard stay exactly as today?** Recommended: **yes.** No cap and no cheats. Making Hard
   stronger is data tuning from AI-H1, and ADR 0030's income trigger stays as answered (1 C).
   **Answer: yes, Hard stays exactly as today.**
6. **May the computer read your strength through fog, only to hold back?** Recommended: **A,
   yes,** with the guards in §2. B (fog-bound only) keeps the vision rule fully, but Easy would be
   blind (no scout) and a hidden army would not count, so the cap would often be wrong.
   **Answer: A, yes. The fog-free read is used only to hold back, with the guards in §2.**

Note (2026-12-22, row 268): **Easy's shares go from 70/50 to 40/0**, and its wave cap
(`wave_max_value`) from 5,000 to 2,500. Data only; Normal and Hard do not change, and the campaign
finales keep their own file.
- **Why:** Michael won an Easy match (19:23) but called it Normal's level: "Easy er stadig for
  svært". Michael approved the three numbers the same day ("Ja"). They lost 60 units to the
  computer's 51 with four times its income. The share made Easy answer every unit the player built,
  and the player's own defences raised it too.
- **Measured:** 80 matches of a scripted player who builds up and attacks (run 51005712649, seeds
  3-6, both factions, native). Against the player at full income, 8 matches a row: Easy's army at
  12:00 falls from 16,500 to 9,600, the player's losses from 107 to 33 units, the player's wins
  within 30 minutes rise from 5 to 8. The army share does most of it. The wave cap alone does not
  help: Easy's army stays home and the match drags on.
- **Still attacks:** the first wave comes from 12:00 as before, but a strong player meets about one
  wave a match instead of three.
- **Numbers:** `docs/balance/2026-12-22-gentler-easy.md`.
- **Limit:** a scripted player, one map, few seeds. Felt difficulty is Michael's playtest.

Note (2026-12-22, row 276): **Easy earns 25 % of what its tankers unload** (`income_percent`, 100
before), and its army share goes from 40 to 25 %. Data only. The wave cap (2,500) of row 268 stays. Normal, Hard, the
campaign finales and the frozen perf files do not change.
- **Why:** Michael won on row 268's Easy at 24:18 and said "Easy er stadig alt for svært". The
  computer built 153 units and lost 141. The cap limits the army Easy holds at one moment, not how
  fast it replaces losses: under the cap it saved its income, and every kill came back.
- **Changes an alternative rejected above** (an income penalty), because a cap cannot limit the
  total. It is a handicap, never a bonus, so "the AI gets nothing a player cannot" (ADR 0030 §8)
  still holds. The player is still not told.
- **Measured:** against scripted players that attack head-on and lose many units, today's Easy was
  beaten in 0 of 64 matches within 30 minutes and had built about 205 units. At 25 % it is beaten in
  64 of 64, in about 15 minutes, with about 34 units. The income does almost all of it. A weak player wins 32 of 32 (before: 21, and
  5 of 16 as the Lumen Accord).
- **Why not 40 % income:** Michael first approved 40/25. The bank is gone there, but the income still
  replaces most losses: one scripted Derrick League player won 0 of 8. Michael then approved 25/25 the
  same day.
- **The price:** Easy's base of seven buildings stands at about 7:00 instead of 2:30, and a player
  who attacks from about 8:00 on is not attacked back. One who builds up first still meets a wave.
- **Known gap:** without its bank, an Easy that loses its only tanker cannot buy a new one and stops.
- **Numbers and limits:** `docs/balance/2026-12-22-easy-income.md`. Felt difficulty is Michael's
  playtest.

Note (2026-12-23, row 278): **Normal's army share goes from 85 to 60 %**, and two new fields keep it
from getting easier. Easy, Hard, the campaign and the frozen perf files do not change.
- **Why 60:** Michael, 2026-12-23: "Normal kun 60% af min styrke 85 er for meget". A computer steers
  every unit by itself; a person selects a group and half of it cannot reach the target. So the
  difficulty may not come from a bigger army or better handling of single units.
- **`adapt_counter_percent` (60 on Normal, 0 elsewhere):** while the cap is above `adapt_floor`, it
  replaces `counter_percent` (30) in the unit draw: a smaller army of a better mix. At the floor,
  against a weak player, Normal keeps its 30.
- **`raid_recovery` (1 on Normal, 0 elsewhere), `AiRecover`:** with its last harvester dead and too few
  credits for a new one, Normal cancels queued items, then sells its radar and defences, until it can
  pay for a harvester, or a refinery if that is gone too. It never cancels or sells a producer, a
  refinery or a power plant, nor, with no Headquarters, the radar its rebuild needs. It does nothing
  when all of it would not reach the price. It gets no credits a player would not get.
- **Fairness (§2):** the strength read still gives totals and nothing else. It decides the cap, and
  now whether the cap is above its floor. That stretches "only to hold back": Normal's mix is 60 and
  is held back to 30 for a weak player, but against a stronger one it is more than the 30 before this
  row. The read still never says what the player has or where. What the mix counters is only what the side has seen itself
  (`AiMemory.seen_count`), as `counter_percent` always did; a test pins that. The recovery reads its
  own side alone.
- **Scope:** both need an `adapt_target`, so computer against computer plays as before (40 matches,
  identical state hashes).
- **Measured:** without a raid Normal is about as hard as at 85 %; after one it is back in business.
  The price: a weak player's complete raid no longer decides the match.
- **Numbers and limits:** `docs/balance/2026-12-23-normal-recovery.md`. Felt difficulty is Michael's
  playtest.

Note (2026-12-23, row 280): **Normal's army share goes from 60 to 70 %** (`adapt_army_percent`), data
only, approved by Michael on 2026-12-23. They won at 60 % in 7:59 with 43 units built on each side.
Measured, it is a small step: until about 5:00 the cap binds for nobody. Numbers: the row 280 section
of `docs/balance/2026-12-23-normal-recovery.md`.
