# Plan: ECO1, economy and unit roles from balance runs

Date: 2026-11-30. Author: architect, on branch `claude/eco1-plan` (base `main` at 1f4ea70e).
Spec: `docs/ROADMAP.md:185`, "ECO1, after P812: economy and unit roles from balance runs
(regrowth, splash, the dead-weight units)". Rows ECO1a-ECO1j, plus the conditional ECO1s1-s3 and
ECO1r1-r3. Michael answered the four questions on 2026-11-30 ("ja til anbefalingerne": A to
each); the splash ADR is ADR 0064 (ECO1s1). The regrowth rule (ECO1r1) stays conditional on
round 1's outcome and takes the next free ADR number when it is written.

**Status, 2026-12-03: closed as dropped.** Michael chose no economy changes (2026-12-01,
confirmed 2026-12-03). Done: ECO1a, ECO1s1, ECO1s2 (dormant). Parked: ECO1a2-ECO1j, ECO1s3,
ECO1r1-r3.

No session ran a match for this plan. Every number comes from a GitHub Actions balance run, a
report in `docs/balance/`, a file in `data/` or an ADR, cited where it is used.

## For Michael
- **What the runs say.** Rifle squads are half of all units. Tanks are about 4 %. Scout tanks and
  fighters kill almost nothing. The ground carriers are never built. Medics take about 11 % of
  the money; on Hard, mine layers take about 13.5 % (on Normal about 4 %). The report cannot yet
  say what either of them does. Fields never run dry: more
  than half of all income is regrowth. 99 of 100 Normal matches reach 15 minutes, so who wins
  tells us nothing yet.
- **What we do.** First we count heals and mine kills. Then we make small data changes, at most
  three a round, each round checked by one balance run in GitHub. Round 1 halves regrowth and
  cuts both main tanks from 1 000 to 850 credits.
- **What needs your yes.** Splash for artillery is a rule change, with its own ADR. So is a new
  regrowth rule, needed only if the number change is not enough. Four questions are at the end.
- **When.** Nothing is measured before P812 (PR #865) is on `main`.

## Goal
1. Name the dead-weight units per side and per level, with numbers.
2. Tune the economy and the unit roles with data only, in measured rounds.
3. Keep every rule change (splash, a new regrowth rule) separate: its own ADR, only with
   Michael's yes.

Hard rules kept: data-only rounds touch only `data/*.tres`. No sim code changes, so no golden,
kernel or frame-budget change. The conditional rule rows keep the integer 15 Hz sim, Commands
only, and data defaults of 0, so the frozen arena (`data/dev/arena/`) and every golden stay.

**Scope guard** (to the lead's follow-up list, not these rows):
- AI behaviour code: carriers, scouts that fight, air raids (P251/P252), the AI saving up for
  dear units;
- match length (P556 closed it: 12-15 min AI-vs-AI is accepted);
- `ore_mixed_percent` (ADR 0061 §3 fixes it at 200);
- new units, new economy buildings, the aircraft's numbers.

## Sources read
- Balance run **46355924626** (`main` 018eae4e, 2026-11-30, push; artifact
  `balance-2026-11-30-018eae4`): all six sets.
- Balance run **46008671836** (`main` e698cb84, 2026-11-27): its tuning set has the same totals,
  to the digit.
- Per-level numbers were summed from each run's JSON (`players[].level`, `produced`, `spent`,
  `kills`, `lost`, `harvested`, `credits`). The markdown merges both levels of a ladder.
- Reports:
  - `docs/balance/2026-11-09.md` (run 42639401142);
  - `docs/balance/2026-11-10-gate.md` (runs 42816894821, 42816840775);
  - `docs/balance/2026-11-23-p556-match-length.md`;
  - `docs/balance/2026-11-24-dusk-overload.md` (runs 45328608622, 45455461192).
- ADR 0018 §8 and question 4, ADR 0023 §11, ADR 0031 §4-§8, ADR 0037 §8, ADR 0061 §3-§4.
- PR #865 (P812, open at b454d403), the AI1 branch `claude/ai1-combined` and
  `.claude/skills/balance-report`.

Kills are an estimate. They go to the last shooter (ADR 0031 §4). Mine blasts and heals are not
counted at all today (`tests/smoke/smoke_count.gd`, `_died`; REPAIRED records are not read).

## Today, in numbers
### The economy (run 46355924626, tuning set: Normal vs Normal, Kestrel, 100 matches)
| Per side and match | Ironward | Facet |
| --- | --- | --- |
| Harvested | 46 787 | 48 664 |
| Credits left at the end | 383 | 430 |
| Tankers lost (survival) | 0.12 (970 ‰) | 0.40 (901 ‰) |

- Kestrel's 80 field cells hold 80 x 20 x 25 = 40 000 credits at the start (the field table in
  ADR 0061's Context; `data/rules.tres:23-26`). The two sides took 95 451 a match together. So at
  least 55 451 (58 %) came from regrowth.
- Regrowth today is +1 per cell every 150 ticks, up to 20 (`Harvest._regrow`). That is up to
  200 credits/s over the map, and 60 credits/s on one seat's two home fields (ADR 0061 §3). A side
  draws about 52 credits/s on average (46 787 / 900 s).
- The AI spends everything (about 400 credits left). Income is set by tanker trips, not by the
  fields. Home fields never run dry and tankers are almost never lost.
- **After P812** (cross matches): each side mines only its own half of every field, at 200 %:
  40 per cell, +2 per 150 ticks. Each side then has its own 40 000 credits and its own 200
  credits/s over the map. Supply doubles and a side can no longer take the other side's ore,
  while the draw stays bound by trips.
  Mirror matches keep 20/20/+1.

### Dead-weight units (run 46355924626)
Cells give production share (‰ of the side's units) / share of the side's unit spending (‰) /
kills per 1 000 credits / survival (per-mille; Normal only). Normal is the tuning set. Hard is
the Hard player of `ladder-hard` and Easy the Easy player of `ladder-easy` (10 player-matches per
side each, so they are small samples).

| Side | Unit (role) | Normal | Hard | Easy | Why it is dead weight |
| --- | --- | --- | --- | --- | --- |
| Ironward | Flarejack (`light_tank`, scout) | 17 / 29 / 0.03 / 241 | 24 / 40 / 0.10 | not built | 3 kills in 100 matches; the AI uses it only to scout |
| Ironward | Bullhead (`heavy_tank`) | 41 / 116 / 1.84 / 321 | 18 / 51 / 2.08 | 33 / 166 / 0.94 | under 5 % at every level; not weak per tank built |
| Ironward | Torchjet (`fossil_fighter`) | 18 / 46 / 0.00 / 844 | 22 / 56 / 0.00 | not built | 0 kills in 100 matches |
| Ironward | Drillhead (`fossil_bomber`) | 30 / 120 / 0.72 / 863 | 21 / 82 / 1.38 | not built | 12 % of the money; half of Sunfall's kills per credit on Normal |
| Ironward | Shot Truck (`fossil_shot_truck`, mines) | 29 / 41 / not counted / 367 | 96 / 135 / not counted | not built | Hard spends 13.5 % on it; mine kills are not counted |
| Ironward | Patchers (`fossil_patchers`, medic) | 132 / 112 / no weapon / 105 | 132 / 112 | not built | 9 in 10 die; heals are not counted |
| Ironward | Bunk Wagon (`fossil_bunk_wagon`, carrier) | 0 | 0 | 0 | never built: the AI has no carrier role |
| Facet | Swift (`renew_scout`, scout) | 14 / 24 / 0.01 / 258 | 26 / 47 / 0.15 | not built | as the Flarejack |
| Facet | Torque (`renew_tank`) | 45 / 128 / 1.51 / 141 | 18 / 53 / 1.07 | 40 / 199 / 1.19 | under 5 %; 86 % die (Bullhead 68 %) |
| Facet | Glint (`renew_fighter`) | 16 / 40 / 0.00 / 676 | 13 / 35 / 0.00 | not built | 0 kills in 100 matches |
| Facet | Sunfall (`renew_bomber`) | 32 / 125 / 1.38 / 622 | 19 / 79 / 1.38 | not built | 12.5 % of the money for mid kills |
| Facet | Seeder (`renew_seeder`, mines) | 29 / 37 / not counted / 305 | 103 / 136 / not counted | not built | as the Shot Truck |
| Facet | Menders (`renew_menders`, medic) | 133 / 113 / no weapon / 55 | 143 / 126 | not built | 19 in 20 die; heals are not counted |
| Facet | Linecar (`renew_linecar`, carrier) | 0 | 0 | 0 | never built |

There are only two sides (`data/factions/`). References on Normal:

| Unit | Production share (‰) | Credits share (‰) | Kills per 1 000 credits |
| --- | --- | --- | --- |
| Artillery (Ironward / Facet) | 80 | 203 / 204 | 2.71 / 2.89 |
| Rocket squads (Ironward / Facet) | 128 / 127 | 108 | 1.69 / 1.40 |
| Rifle squads (Ironward / Facet) | 500 | 142 | 11.44 / 7.59 |

Easy builds only rifles, rockets and tanks. Its tanks take 166 / 199 ‰ of its money for
0.94 / 1.19 kills per 1 000 credits, below its rockets' 1.33 / 1.87 (137 kills for 102 900
credits and 145 for 77 400). Hard's rockets, 1.33 / 1.53 in Round 2, are 33 kills for 24 900 and
46 for 30 000. Both pairs were re-read from the run's JSON.

What moved since Phase 4 (same seeds, same measure):

| Report | Run | Rifle squads | Tanks |
| --- | --- | --- | --- |
| First report | 42639401142 | 57 % | 6-7 % |
| Phase 4 gate | 42816894821 | 55 % | 6.8 % |
| Now | 46355924626 | 50 % | 4.1 / 4.5 % |

The medics, mines and aircraft of Phase 4b took the tanks' share.

### Who wins: no signal yet
- **Tuning set:** 99 of 100 matches end on the clock, with faction shares 505/495 in both runs
  above (1 victory in each). The Dusk report's Hard vs Hard `custom` set showed the same 99 of 100
  and 505/495 (`docs/balance/2026-11-24-dusk-overload.md` §3).
- **`ladder-hard`:** 20 of 20 matches end on the clock.
- **`ladder-easy`:** Easy beats Normal 725/275 (20 matches).

AI1 is the row that makes matches end. Until then a round is judged on income, production and
kills per credit, and win shares are only read.

## Regrowth and splash against ADR 0031 §8
ADR 0031 §8: "Rule changes are not tuning: artillery splash (ADR 0018 question 4) ... and a new
field regrowth model (ADR 0023 §11) each need their own ADR and a gameplay-dev row."

**Regrowth.**
- *Now:* the per-cell rule above. P812 adds `ore_regrow_units` (1) and `ore_mixed_percent` (200).
- *Data (tuning, ADR 0031 §8 allows it):* `ore_regrow_ticks`, `ore_regrow_units`, `ore_start`
  and `ore_cell_max` in `data/rules.tres`. Not `ore_mixed_percent`: ADR 0061 §3 sets it so that a
  side's income per field equals the mirror match's. Changing it needs an ADR 0061 amendment.
- *What a cut does:* `ore_regrow_ticks` 150 → 300 halves regrowth. A seat's home fields go from
  60 to 30 credits/s of own regrowth, under the ~52 credits/s a side draws today. After the start
  stock, tankers must reach the centre and enemy fields, where P812 leaves own-kind cells in every
  field. Expected effects:
  - less income;
  - exposed tankers, so raids pay;
  - a little less late replacement, which P556 found keeps every wave from breaking through.
- *Rule (conditional, ECO1r):* only if the number cannot do it. One example is a cell mined dry
  that rests before it regrows. The ADR picks the rule. `Harvest.run` is ECONOMY, GDScript only
  with no kernel (ADR 0061 Context), so no twin is needed.

**Splash.**
- *Now:* no shot has splash; artillery hits one target. Area damage exists only in:
  - mines: `blast_milli`, `Mines._blast`, enemy ground units, no buildings;
  - the Deep Bore's rupture;
  - the Dusk overload (buildings only).
- *No data stand-in:* `WeaponDef.blast_milli` is read by mines only. Setting it on
  `artillery_gun.tres` changes nothing, because `Combat.advance_projectiles` ignores it.
- *History:* ADR 0018 question 4 (ja) shipped artillery without splash and left it to the balance
  runs.
- *Why it matters:* the GDD says artillery is strong against "Buildings, groups". Rifle squads
  (100 credits) are half of all units in every Normal set since the first report. Splash is the
  rule that makes artillery the answer to massed squads.
- *What the ADR would settle* (a sketch, not decided):
  - on a shell's arrival, enemy ground units within `blast_milli` of the impact take a share of
    the hit;
  - no own, neutral or building rows, as mines;
  - rows in ascending order, integers only;
  - PROJECTILES has no C++ kernel (the kernels are FLOW, TARGETING, SEPARATION, INTEGRATE and
    FOG), so no twin;
  - new data defaults to 0, so the frozen arena and every golden stay;
  - the smoke counter credits a splash death to the shell's type;
  - the view draws the ring.
- *Cost:* one scan of at most `max_rows` (256) per artillery impact, as `Mines._blast` does. At
  150 units that is a few impacts a second, with no allocation.

## Affected modules
| Area | Files | Rows |
| --- | --- | --- |
| Counters | `tests/smoke/smoke_count.gd`, `balance_summary.gd`, their tests | ECO1a, ECO1a2 |
| Rules data | `data/rules.tres` (`ore_regrow_ticks`), pin in `tests/sim/test_defs_data.gd` | ECO1c (ECO1i) |
| Unit data | `data/units/heavy_tank.tres`, `renew_tank.tres` (`cost`), pins in `test_defs_data.gd` | ECO1d, ECO1e |
| AI data | `data/ai/difficulty/normal.tres` (`medic_per_squads`), `hard.tres` (`mine_layers`), pins in `tests/ai/` | ECO1g, ECO1h |
| Reports | `docs/balance/<date>-eco1-*.md`; `docs/GDD.md:38` if regrowth changes | ECO1b, f, j |
| Conditional sim | `game/sim/Combat.gd`, `defs/WeaponDef.gd`, `World.gd`, `WorldLoad.gd`, `WorldShape.gd` | ECO1s2 |
| Conditional sim | `game/sim/Harvest.gd`, `defs/RulesDef.gd` | ECO1r2 |

## Command and data changes
- No new Command. No new state column in the data rounds.
- Each data row is one number in one `.tres` file. The rounds are in the next section.
- Conditional:
  - a splash share on `WeaponDef` (or a rule int) next to `blast_milli`;
  - a regrowth rule int in `RulesDef`.
  - Both default to 0, and both move every `defs_hash` pin once (a new TYPE or RULE entry).

## The rounds
**How a round runs:**
- Each round has at most three changes, each one number in its own PR (ai-dev; the lead
  reviews; ADR 0031 acceptance answer 4).
- "Before" is a completed balance run on `main`. The lead pushes `claude/eco1-round-N`, which is
  that run's commit plus the round's PRs, and dispatches `balance.yml` (suite `balance`) on it.
  That run is "after": artifact only, same seeds.
- Only the round separates before and after, even when other PRs merge to `main` meanwhile.
- ai-dev writes `docs/balance/<date>-eco1-round-N.md`: before, after, and keep or revert per row,
  with run ids. Kept PRs merge to `main` together. Reverted ones close.
- No session runs a match or the smoke for balance.

**The changes in one round must not mask each other.** Regrowth moves every side's income. So a
unit row is judged as a ratio against an untouched unit of the same factory in the same run, and
income shifts cancel.

### Round 1 (before = B, the baseline of ECO1b)
| Row | Field | Now | Proposed | Reason | Keep if (tuning set, after vs B) | Revert if |
| --- | --- | --- | --- | --- | --- | --- |
| ECO1c | `data/rules.tres` `ore_regrow_ticks` | 150 | 300 | Home fields never run dry: 58 % of income is regrowth, and tankers are almost never lost (0.12 and 0.40 a match). Halving it makes tankers leave home, so raids pay. | All of: (1) harvested per side-match falls 10-30 %; (2) Ironward and Facet harvested stay within 5 % of their mean (today 3.9 %); (3) victories at least B's (1 of 100 today); (4) Easy's harvested in `ladder-easy` falls at most 35 % (24 250 / 19 935 a match today); (5) tankers lost per match rise over B's. If (1)-(4) hold and only (5) fails: **keep, then decide ECO1r1** (the number lowers income but does not get tankers out) | Any of (1)-(4) fails. Every outcome is then covered: all five hold, keep; only (5) fails, keep and decide ECO1r1; any other, revert |
| ECO1d | `data/units/heavy_tank.tres` `cost` | 1000 | 850 | Bullhead is 41 ‰ of units on Normal and 18 ‰ on Hard (Hard's tank weight is 35). The AI buys only what it can pay for now and ends with ~400 credits, so 1 000-credit tanks are skipped; per tank built it is fine. | Both: its count over Ironward artillery's count (900 cr, untouched) rises by at least a quarter over B's (today 346 / 672 = 0.51), and kills per Bullhead built stay at 90 % of B's or more (today 637 / 346 = 1.84). Kills per 1 000 credits are not used: a cost of 850 alone raises them by 1 000 / 850 | Either fails. A ratio that does not rise means price is not the cause (an AI question) |
| ECO1e | `data/units/renew_tank.tres` `cost` | 1000 | 850 | Torque is 45 ‰ on Normal and 18 ‰ on Hard, for the same reason. The cost stays equal to the Bullhead's; Facet's "fast and fragile" (GDD) is untouched. | The same test against Facet's Arcline: count ratio today 398 / 704 = 0.57 (0.565; the rounded per-mille 45 / 80 gives 0.56); kills per Torque built at 90 % of B's or more (today 601 / 398 = 1.51) | As ECO1d |

### Round 2 (before = the first completed run on `main` after round 1's kept PRs)
Each row starts only if its condition holds at round 2's before-run.

| Row | Field | Now | Proposed | Do it only if | Keep if | Revert if |
| --- | --- | --- | --- | --- | --- | --- |
| ECO1g | `data/ai/difficulty/normal.tres` `medic_per_squads` | 4 | 6 | Both medic squads heal less hp per 1 000 credits than the same credits buy as fresh rifle squads: 1 000 hp (Rig Hands, 100 hp) and 700 hp (Linemen, 70 hp). ECO1a gives the number. | Both: each side's medic share of credits falls under 90 ‰ (112 / 113 ‰ today), and rifle and rocket survival and kills per 1 000 credits fall at most 10 % | Either fails: a medic share that stays at 90 ‰ or more, or infantry survival or kills down more than 10 % |
| ECO1h | `data/ai/difficulty/hard.tres` `mine_layers` | 2 | 1 | Hard's mine kills per 1 000 credits spent on layers are under half of its rocket squads' (1.33 / 1.53 today). Hard spends 135 / 136 ‰ on layers. | Measured by a `custom` run (hard,hard, cross, 100 matches, seeds 1-100) before and after, as P577 did: the layers' credit share falls under 80 ‰ and Hard's kills per 1 000 credits over all its units fall at most 5 % | Otherwise |
| ECO1i | One follow-up of round 1, or none | - | - | ECO1c reverted for a fall over 30 %: `ore_regrow_ticks` 300 → 225. Any other outcome: none. A tank row that did not move the share gets no second cut (it is the AI's draw). | As ECO1c | As ECO1c |

## Rows
"~Lines" counts production code. Exception 20 (the Phase 4 plan) lets a tuning row update the
test literals that pin the number it changes, without a separate test PR. Those pins are the
`test_defs_data.gd` starting-stat tables, the FactionRig match pins in `tests/ai/` and the smoke
hashes. Each PR lists them. If a pin outside exception 20 moves (for example the Basics
guide golden or a mission pin), the row stops and asks the lead.

| Row | What | Owner | Depends | ~Lines | Tests / measure |
| --- | --- | --- | --- | --- | --- |
| ECO1a | **Counters for support units:** `healed` per repairer type from REPAIRED records (`Repair.announce`: repairer id, hp gained); a mine-blast death credited to the layer's type (order: a shot in the dying tick, a rupture, a mine blast within its `blast_milli`, the last shooter); summary columns "Healed per 1 000 credits" and "Mine kills"; keys only added, schema 2 (as P254) | qa-engineer | - (starts now) | 0 (~150 in `tests/smoke`) | Cases on crafted Worlds: a medic's heal sums, a mine death is credited, a shot wins over a blast in the same tick; state hash equal with and without the counter; an older report counts 0. `tests/smoke` is outside `balance.yml`'s paths, so it shows first in B |
| ECO1a2 | **Damage per type:** hp taken by enemy rows per shooter type from SHOT (hitscan) and IMPACT records, overkill counted and said so. IMPACT names projectile and weapon, not the shooter, so credit goes by weapon within the shooter's faction; the row asserts each weapon is one type per roster | qa-engineer | ECO1a | 0 (~120) | Cases as ECO1a. Not on the critical path; it shows how much rifle kills owe to last-shot credit, which the splash question needs |
| ECO1b | **Baseline B:** the first completed `balance.yml` run on `main` that has #865 and ECO1a (and AI1's data PR, see Order). `docs/balance/<date>-eco1-baseline.md` re-reads this plan's tables from B; one `maps` suite run on B's commit (Heron Fords, Curlew Crags) | lead (`balance-report`) | #865, ECO1a | 0 + docs | 1 docs lens |
| ECO1c | Round 1: regrowth (table above); if kept, `docs/GDD.md:38` ("1 unit ... per 10 seconds") follows | ai-dev (+ lead: GDD) | ECO1b | 1 + pins | Round 1 table |
| ECO1d | Round 1: Bullhead cost | ai-dev | ECO1b | 1 + pins | Round 1 table |
| ECO1e | Round 1: Torque cost | ai-dev | ECO1b | 1 + pins | Round 1 table |
| ECO1f | **Round 1 run and report:** branch at B's commit + ECO1c-e, dispatched `balance`; `docs/balance/<date>-eco1-round-1.md`; kept PRs merge together | lead + ai-dev | ECO1c, ECO1d, ECO1e | 0 + docs | The run; 1 docs lens |
| ECO1g | Round 2: medics (only if its condition holds) | ai-dev | ECO1f | 1 + pins | Round 2 table |
| ECO1h | Round 2: Hard's mine layers (only if its condition holds) | ai-dev | ECO1f | 1 + pins | Round 2 table; `custom` hard,hard before and after |
| ECO1i | Round 2: the round-1 follow-up, or none | ai-dev | ECO1f | 1 + pins | Round 2 table |
| ECO1j | **Round 2 run, report, close-out:** `docs/balance/<date>-eco1-round-2.md`, a `maps` run on the final commit, the ROADMAP box | lead | ECO1g-i (or ECO1f if round 2 is empty) | 0 + docs | 1 docs lens |
| ECO1s1 | **ADR 0064, artillery splash**: accepted 2026-11-30 (Michael: "ja til splash-anbefalingerne", all six answers as recommended); done when #869 merges | architect | ECO1 starting | 0 | 1 docs lens |
| ECO1s2 | *Conditional:* **splash in PROJECTILES, dormant** (all splash data 0); smoke credit for splash deaths | gameplay-dev | ECO1s1 accepted | ~150 | `tests/sim/` blast cases (radius edge, own, neutral and buildings skipped, ascending order, armour percent, upgrade modifiers); determinism twice; GDScript and native give the same final hash (no kernel touched); `defs_hash` re-pins listed; no golden moves; ~8 mutants |
| ECO1s3 | *Conditional:* **splash on**, a round of its own after ECO1j. Three numbers, one per PR, so the round sits at the cap of three: one shared rule int (the splash share, for example `splash_percent` in `data/rules.tres`) and `blast_milli` in `artillery_gun.tres` and in `arcline_gun.tres`. ECO1s1 asks the ADR for that shape. A share per weapon would be four numbers and two rounds, so it is not proposed | ai-dev | ECO1s2 | 3 + pins | Keep if rifle squads fall under 400 ‰ on Normal and artillery's kills per 1 000 credits rise, with the factions' harvested and production unchanged otherwise; else revert |
| ECO1r1 | *Conditional (question 2):* **ADR, regrowth rule** (for example an emptied cell rests `ore_rest_ticks` before it regrows) | architect | Michael's yes; only if ECO1c ends in "revert" or in "keep, then decide ECO1r1" (Round 1 table) | 0 | 1 docs lens |
| ECO1r2 | *Conditional:* the rule in `Harvest._regrow`, dormant by a rule int of 0 | gameplay-dev | ECO1r1 accepted | ~80 | `tests/sim/test_ore_yield.gd` (from #865) cases (mixed and mirror), determinism, `defs_hash` re-pins; a new hashed column only if the ADR needs per-cell state (then `STATE_FORMAT` + 1); ~6 mutants |
| ECO1r3 | *Conditional:* the regrowth rule on, a round of its own | ai-dev | ECO1r2 | 1 | As ECO1c's keep and revert |

All rows are far under 400 production lines.

## Order and lanes
- **Now:** ECO1a, then ECO1a2. They need nothing and can merge before #865.
- **B (ECO1b):**
  - It waits for #865 (P812). The kind filter and the 200 % yields change cross-match income
    (see "The economy").
  - It also waits for AI1's data PR if that is still open when #865 merges. AI1 takes the
    airfield out of the AI's orders, which today holds 166 / 165 ‰ of each side's spend (bombers
    and fighters), and it changes retreats. Every share would move under round 1.
  - If AI1 lands after B, B is taken again after it.
  - B is the first *completed* run. On 2026-11-30, 6 of the 7 completed push runs on `main` were
    cancelled by a newer merge (concurrency group, ADR 0031 §5).
- **Round 1:** ECO1c, ECO1d and ECO1e in parallel, then ECO1f.
- **Round 2:** ECO1g, ECO1h and ECO1i in parallel, then ECO1j.
- **Splash:** Michael said yes on 2026-11-30, so ECO1s1 (ADR 0064, PROPOSED) is written now and
  depends only on ECO1 starting. ECO1s3 is measured only after ECO1j, as its own round.
- **Regrowth rule:** ECO1r1 is decided at ECO1f's report.
- **Interactions:** ECO1g and ECO1h edit `normal.tres` and `hard.tres`, which AI1 also edits
  (other fields). The later PR rebases, and the combined tree is verified once.

## Test plan (what is proven headless)
- **Counters (ECO1a, ECO1a2):** crafted-World cases in `tests/smoke/`. The state hash is the same
  with and without counting (ADR 0031 §7). The summary merge counts a missing key as 0.
- **Data rows:**
  - the data tests and pins of exception 20;
  - the frozen arena does not change, so no golden moves;
  - `verify.sh` once per PR head.
- **Splash and the regrowth rule (conditional):**
  - GDScript cases with ~10 chosen mutants each;
  - two runs give the same hash;
  - native and GDScript give the same final hash;
  - frozen-arena goldens unchanged with the data at 0.
- **Balance effects:** GitHub Actions only (`balance` and `custom` runs). Never in a session.

## Risks
- **No win signal:** 99 of 100 Normal matches time out. Rounds are judged on income, production
  and kills per credit until AI1 ends matches.
- **Kills are estimates:** last-shooter credit flatters cheap, fast-firing rifles. ECO1a2 shows
  by how much.
- **The AI cannot reach some units.** A balance run cannot judge or tune a unit the AI never
  builds, or builds for one job only:
  - the carriers (never built);
  - the scouts (scouting only);
  - the aircraft once AI1 drops the airfield.

  No data row targets them (questions 3 and 4). The Phase 4b gate's check 4 still counts every
  roster type (ADR 0031 §6).
- **Cheaper tanks move AI values:** wave strength and the strike's `strike_min_value` are credit
  values, so waves hold more tanks for the same value. The round report reads waves and retreats.
- **A regrowth cut hits Easy hardest:** one refinery and one tanker give 20-24k a match
  (`ladder-easy`). ECO1c is gated on it (revert if Easy's harvested falls more than 35 %). The
  sample is small (10 player-matches a side). The round report also reads `baseline`. Lessons and
  mission bots play the shipped rules, so their CI runs re-check.
- **One map:** the tuning set is Kestrel only. ECO1b and ECO1j add one `maps` run each.
- **Every `data/**` merge starts `balance.yml`:** kept PRs merge together, once per round.

## Questions for Michael
1. **Artillery splash** (ADR 0018 question 4 left it to the balance runs). Rifle squads are half
   of all units in every set, and the GDD says artillery beats groups.
   - A: the architect writes the splash ADR now; it is tested after round 2 (ECO1s1-s3).
   - B: no splash; artillery stays a single-target gun and the GDD's "groups" is reworded.
   - Recommended: A.
   - **Michael, 2026-11-30: A.** The architect writes the splash ADR now (ADR 0064, ECO1s1); it is
     tested after round 2.
2. **A regrowth rule**, only if halving regrowth does not get tankers out of their home fields
   (decided at ECO1f).
   - A: yes, then an ADR (ECO1r1-r3).
   - B: numbers only.
   - Recommended: A, decided with round 1's numbers in hand.
   - **Michael, 2026-11-30: A**, decided with round 1's numbers in hand (ECO1f).
3. **Units the computer never uses:** the Bunk Wagon and the Linecar (never built), and the
   aircraft once AI1 removes the airfield from the AI's orders. Data cannot fix this.
   - A: later AI rows outside ECO1 (P251/P252 for aircraft; a new row for carriers).
   - B: an AI row for carriers inside ECO1.
   - Recommended: A. The Phase 4b gate's "every unit type used" check stays a known gap until
     then.
   - **Michael, 2026-11-30: A.** Later AI rows outside ECO1 (P251/P252 for aircraft, a new row for
     carriers); the Phase 4b gate's "every unit type used" stays a known gap.
4. **Scout tanks** (Flarejack, Swift) kill almost nothing, because the AI only scouts with them.
   - A: scouting is their job; no change.
   - B: an AI row lets them fight in waves.
   - Recommended: A.
   - **Michael, 2026-11-30: A.** No change.
