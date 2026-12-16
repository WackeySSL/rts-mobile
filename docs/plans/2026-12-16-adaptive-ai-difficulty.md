# Plan: AI difficulty that adapts to the player

Status: approved. Michael answered ADR 0069's questions on 2026-12-16: yes to 1, 2, 3, 5 and 6,
no to 4 (the player is not told, so ADAPT5 is dropped).
Decision: `docs/adr/0069-adaptive-ai-difficulty.md` (Accepted, Michael, 2026-12-16). Base: `main` at de0eda4b1.
Rows: ADAPT0 (this docs PR) to ADAPT7.

## 1. Goal

Michael, 2026-12-16: whether Easy, Normal or Hard feels easy depends on the player. On Easy and
Normal the AI should follow the level the player is at. On Hard it should do its best to wipe the
opponent out.

So:
- **Easy and Normal hold themselves back** to a share of the player's strength. They never play
  above their own level as it is today.
- **Hard does not change.** No cap, no cheats, plays to win.
- Phase 2 (optional): a hidden notch inside Easy and Normal that moves between matches.

## 2. What exists today (checked on `main` de0eda4b1)

- Each level is one `AiDifficultyDef` file: `data/ai/difficulty/easy.tres`, `normal.tres`,
  `hard.tres`. New fields default to 0 = off, so the frozen copies in `data/dev/arena/ai/` and
  `data/dev/arena/ai_4b/` keep today's play (the pattern of `mend_below_percent` and others).
- **Waves are sized in `AiArmy`**: `_launch` waits until the ready value reaches `_strength(n)`
  (`wave_first_strength`, grown by `wave_growth_percent` per wave), and `_cap_wave` trims a wave to
  `wave_max_value` (Easy 5000 today, Normal and Hard 0). From `all_in_tick` every unit joins and
  the wave cap is not applied.
- **Production is decided in `AiProduction.run`**: it spends `view.credits - reserve_credits` on
  scout, medic, minelayer, drone, research, aircraft, then the weighted draw. It has no army cap.
- **Economy pace is in `AiEconomy`**: `harvesters_per_refinery`, `refineries_max`,
  `factories_max`, `defences_max`.
- **`AiMemory.army_value`**: own home and wave squad value (cost scaled by hp), set by `AiArmy`
  every ARMY think. It leaves out the scout and aircraft.
- **`PlayerView`** shows own state, seen rows and remembered buildings (ghosts). Its header says:
  "No enemy order, cargo, charge, credits or queue is exposed." It holds no enemy totals.
- **`World.stat_harvested`** (per player) exists for the result screen and missions.
- **File caps (gdlint, 1000 lines):** `game/ai/AiArmy.gd` has 995 lines. `game/sim/PlayerView.gd`
  has exactly 1000.
- **Missions `c1m6` and `c2m6`** load `data/ai/difficulty/easy.tres`.
- **Save data:** one `user://save.cfg` (`save_service.gd`, `VERSION` 1). `CareerStats` shows the
  pattern for a new section: own section, own `format` key, no `VERSION` bump.
- **The picker's level text** is in `game/ui/menu/MapSelectText.gd` (`INFO_EASY` "Slow, small
  waves.", at most two lines). `docs/HOW_TO_PLAY.md` row `the-computer-opponent-levels`. Both
  stay as they are (Question 4: no).

### Where the brief needed adjusting
1. A wave-only cap cannot cap the army. The home squad still grows, and the all-in sends every
   unit. So **the cap sits in production**; the wave only lowers its launch value to fit (§3.4).
2. `PlayerView` gives no enemy totals, and Easy sends no scout (`scout_interval_ticks = 0`). A
   fog-bound read would see almost nothing on Easy (§3.2).
3. `PlayerView.gd` is also at the line cap. The fog-free read goes **beside** it, not in it.
4. Missions load `easy.tres`. The cap must be switched on per match (Skirmish only), not only by
   the level file (§3.3).
5. In AI-vs-AI there is no "player". With no human seat the cap is off, so balance runs, row AI1
   and the perf goldens do not move (§3.3).

## 3. Design

### 3.1 In-match cap, never a boost
- On every ARMY think, `AiAdapt` computes a **cap**:
  `cap = max(adapt_floor, (rival_army_peak + rival_defence_peak * adapt_defence_percent / 100) *
  adapt_army_percent / 100)`. Integer maths only.
- "Peak" = the highest value over the last `adapt_window_ticks` (one sample per ARMY think, in a
  ring in `AiMemory`, sized once at create). The AI does not drop its cap the moment it wins a
  fight.
- `AiProduction` sends no QUEUE of a combat type (`DummyDefence.is_combat`: moves, has a weapon,
  does not harvest; aircraft included) while `own army value + queued combat value + its cost >
  cap`. Harvesters, medics and buildings are not capped by this rule.
- The cap only **removes** QUEUEs. Everything else is today's code. So the AI never plays above its
  own level, and a better player always gains from playing better. No rubber band.
- `adapt_army_percent = 0` turns all of it off. Hard has 0.

### 3.2 Fairness: the read is only to hold back
Rule, next to the GDD's "No extra vision": **the AI may read the player's strength only to hold
itself back, never to gain an advantage.**

What it reads (`game/sim/SideStrength.gd`, a new pure class, ints only):
- `army_value`: the player's combat units, cost scaled by hp (the formula of `AiIntel.value_at`).
- `defence_value`: the player's complete armed buildings, same formula.
- `harvesters`: the player's live harvester units (only for §3.5).

Why it is fair:
- The read can only lower the AI's own output. It never sets a target, a scout goal, a counter mix
  or a position.
- They are totals: no row, no cell, no type. Nothing in them says where the player is.
- If the player hides a big army, the cap rises, but never above what today's AI would build
  anyway.

The honest problem: under today's fog the AI does not see these totals. Two ways:

| | A: separate fog-free summary (recommended) | B: only what `PlayerView` shows |
| --- | --- | --- |
| Source | `SideStrength.fill(world, player)` in `game/core/AiDriver`, at the same tick as the view | seen rows + ghosts, remembered in `AiMemory` |
| Easy | works | blind: Easy sends no scout, so it caps at the floor all match |
| Hidden army | counted | not counted: the AI stays weak, then meets a big army unready |
| Vision rule | bent, for a cap only, with guards | kept fully |
| Code | small: one pure class, one driver call | more: a memory of seen value with decay |

Guards for A:
- `PlayerView` stays "what the player knows". The summary is a separate object handed to the
  controller, not a view field.
- Only `OpponentAi` (holds it) and `AiAdapt` (reads it) may name `SideStrength` in `game/ai`. A
  project scan test pins that list.
- `AiAdapt` writes only `memory.adapt_cap` and `memory.adapt_wave_value`.

This is Question 6 in ADR 0069.

### 3.3 Who is "the player"
- `MatchRunner` passes `adapt_target` (a player id, 0 = none) to each `OpponentAi` at creation.
- Skirmish (the tutorial's "Play your first match (Easy)" included): the human seat (player 1).
- Missions, the tutorial lessons (`TutorialAi`), AI-vs-AI smoke and balance runs: 0, so the cap
  is off.
- The target comes from the recorded match setup, so it adds no replay field.
- Tests set the target directly.

### 3.4 Where the cap lives
- **Production holds the army** (§3.1). This also bounds the all-in, which sends every unit.
- **The wave lowers its launch value** so a capped AI still attacks:
  `launch at min(_strength(n), max(adapt_floor, cap * adapt_wave_percent / 100))`. It never
  launches before `wave_first_tick`. `wave_max_value` stays as it is.
- Recommended: both, with these roles. Production alone makes a capped Easy wait until
  `all_in_tick` whenever the cap is under `_strength(n)`.
- `AiArmy` is at 995 lines. It is split first (ADAPT1). Row 227 (s13, 2026-12-16) is already
  splitting `AiArmy.gd`, so ADAPT1 is that split: no second split of the same file. ADAPT3 builds
  on wherever row 227 puts wave sizing; if it does not move it, ADAPT1 adds only that move.
  Candidate: move wave sizing (`_strength`, `_cap_wave`, their four fields and the launch value
  test) into a new `game/ai/AiWaveSize.gd`. If that leaves too little room, s7 may also move
  `_tally` and `_refresh_value`.

### 3.5 Economy pace (optional, ADAPT4)
- `AiEconomy` wants no new harvester while its harvesters are at or over
  `max(own refineries, rival harvesters * adapt_harvester_percent / 100)`.
- Never above `harvesters_per_refinery` per refinery (today's rule). 0 = off.

### 3.6 Determinism (rules 1-4)
- `SideStrength.fill` reads the World at the view's tick (ADR 0065: the slot's view tick). No
  clock, no RNG, no float, no Node.
- It writes nothing to the World. No state hash, golden or `STATE_FORMAT` changes.
- The peak ring and the cap are ints in `AiMemory` (ADR 0030 §3).
- No new RNG draw, so the AI's stream order does not change.
- The AI still acts only through Commands. Replay and resume rebuild the same AI from the setup
  and the log.
- With `adapt_army_percent = 0` or `adapt_target = 0`, nothing new runs. The frozen arena defs,
  `perf_ai`, the perf goldens and balance runs stay as they are.

### 3.7 Cost per tick
- `SideStrength.fill` is one pass over the World's rows (two players), only for an adapting seat,
  once per think (every 5 ticks). Hundreds of rows, a few int operations each.
- It fills preallocated holders on the controller. No object per think.
- `AiAdapt` reads one sample into a fixed ring. No per-tick allocation.

### 3.8 Between matches (phase 2, ADAPT6-ADAPT7)
- A hidden notch inside Easy and Normal, saved per level in a new save section `adapt` (the
  `CareerStats` pattern: own `format` key, no `SaveService.VERSION` bump, unknown keys kept).
- After a loss: one notch softer. After an easy win: one notch harder. Always inside the level's
  band.
- A notch shifts `adapt_army_percent` by `adapt_step_percent`, between `adapt_steps_down` and
  `adapt_steps_up` notches.
- The notch goes into `MatchSetup` (a new key per opponent), so resume rebuilds the same AI.
- "Easy win": a win where the player lost under a set share of the AI's lost value, or a win under
  a set time. The numbers go in data. Michael's call.
- After N easy wins in a row at Easy's top notch, the result screen may suggest "Try Normal".
  Player-facing, so it goes in `docs/HOW_TO_PLAY.md` in the same PR. It needs a fresh yes from
  Michael first: Question 4 says the player is not told about the cap.

### 3.9 UI copy (ADAPT5): dropped
- Michael, 2026-12-16 (Question 4: no): the player is not told. No picker text and no
  `docs/HOW_TO_PLAY.md` entry for the cap.

## 4. Data fields (`AiDifficultyDef`)

All default 0 = off. The frozen files under `data/dev/arena/` name none. The values are starting
values with no source yet; AI-H1 tunes them.

| Field | Unit | Default | Easy | Normal | Hard |
| --- | --- | --- | --- | --- | --- |
| `adapt_army_percent` | percent of the player's strength | 0 (off) | 70 | 105 | 0 |
| `adapt_defence_percent` | percent of the player's armed-building value counted in | 0 | 50 | 50 | 0 |
| `adapt_floor` | army value (credits scaled by hp) | 0 | 2000 | 3000 | 0 |
| `adapt_window_ticks` | ticks (900 = 60 s) | 0 (current value only) | 900 | 900 | 0 |
| `adapt_wave_percent` | percent of the cap a wave needs | 0 (off) | 80 | 80 | 0 |
| `adapt_harvester_percent` (ADAPT4) | percent of the player's harvesters | 0 (off) | 100 | 125 | 0 |
| `adapt_step_percent` (phase 2) | percent per notch | 0 (off) | later | later | 0 |
| `adapt_steps_down`, `adapt_steps_up` (phase 2) | notches | 0 | later | later | 0 |

Notes:
- Easy's floor equals its `wave_first_strength` (2000), so Easy can always form its first wave.
- `tests/ai/test_opponent_def_data.gd` pins the script defaults to `normal.tres` except for the
  fields in `_OFF_BY_DEFAULT`. The new fields join that list (Normal turns them on).
- A change in `data/**` triggers the balance run (`balance.yml`). It runs AI-vs-AI with target 0,
  so its results should not move. That is a check, not a risk.

## 5. Test plan (what is proven headless)

AI-vs-AI cannot judge felt difficulty. The tests prove the mechanism. Michael's AI-H1 playtest
judges the feel.

- **`SideStrength` (tests/sim):** hand-built World. The values match `AiIntel.value_at` summed;
  fog does not change them; sites and harvesters are counted as defined; no World write (hash
  before = after).
- **`AiAdapt` (tests/ai):** cap formula, floor, window peak (a drop shows only after the window),
  off at 0.
- **Production (tests/ai):** with the same view and memory, the capped think's Commands are a
  prefix of the uncapped think's. No combat QUEUE is sent while own + queued value is at the cap.
- **Match suites (tests/ai), fixed seeds, target = player 1:**
  - a scripted weak player (harvests, a few units) and a scripted strong player (two factories,
    steady tanks) against Easy and Normal;
  - on every ARMY think: no combat QUEUE was sent while own value was at or over
    `max(adapt_floor, share x player strength)`;
  - Hard with the target set: same final state hash as with target 0.
- **Turtle (tests/ai):** a scripted player with no units and only defences. Easy and Normal still
  launch at least one wave before `all_in_tick`.
- **Guards:** the project scan for `SideStrength` readers; data test for the new fields and the
  frozen files.
- **Unchanged:** perf goldens and the sim smoke in `verify.sh`; the next balance run.
- **Mutation:** about 10 chosen mutants in `SideStrength` (it is in `game/sim/`).
- **Then:** Michael's AI-H1 playtest on the adaptive build.

## 6. Work split (one row = one PR, under ~400 production lines, in order)

| Row | What | Who | Depends on |
| --- | --- | --- | --- |
| ADAPT0 | This plan and ADR 0069 (docs) | architect | - |
| ADAPT1 | Split `AiArmy` = row 227 (s13, in progress); add the wave-sizing move only if 227 lacks it. No behaviour change, same hashes. | s13 (ai-dev) | - |
| ADAPT2 | `SideStrength` (game/sim) + `AiDriver` fill + `adapt_target` from `MatchRunner` + scan test | gameplay-dev | ADR yes |
| ADAPT3 | Data fields, `AiAdapt`, production cap, wave launch value, tests of §5 | ai-dev | 1, 2 |
| ADAPT4 | Economy pace (optional) | ai-dev | 3 |
| ADAPT5 | Dropped (Question 4: no, the player is not told) | - | - |
| ADAPT6 | Phase 2: save section `adapt`, the notch rules, `MatchSetup` key | gameplay-dev | 3, Michael |
| ADAPT7 | Phase 2: "Try Normal" line on the result screen + `HOW_TO_PLAY.md` | touch-ux-dev | 6 |

- ADAPT1 and ADAPT2 can run in parallel.
- If ADAPT3 goes over 400 lines, split it: 3a (fields, `AiAdapt`, production cap) and 3b (wave
  launch value, turtle test).
- Recommended order with AI-H1: play one AI-H1 round on today's build first, as a baseline. Then
  one round on the adaptive build after ADAPT3. Phase 2 starts only if that round asks for it.

## 7. Risks

- **Visible sandbagging.** The AI wins a fight, then sits still. Mitigation: the window peak; the
  cap never stops a wave in a fight (it gates only production and launch); saved credits are
  hidden by fog. AI-H1 notes ask for it.
- **Easy too passive to be fun.** Mitigation: `adapt_floor` and `adapt_wave_percent`, so waves still
  come. Tuned in data after AI-H1.
- **Hard still loses to good players.** Not solved here. Hard tuning is AI-H1 data work, and
  ADR 0030 answer 1 C still holds (the +20 % income only if Hard proves too weak).
- **A turtling player.** Low army means a low cap, so the match may stall into a timeout.
  Standoffs are already the main timeout class (ROADMAP row AI1). Mitigation: armed buildings
  count at `adapt_defence_percent`; the floor gives a minimum wave; `all_in_tick` stays.
- **Gaming the cap.** A player keeps a small army, then masses late. Mitigation: the cap follows
  within the window, and the AI's saved credits let it catch up to its share. It never exceeds its
  level.
- **Vision rule creep.** The fog-free summary is used for something else later. Mitigation: the
  scan test and ADR 0069's rule; any new reader needs a new ADR.
- **Missions change by accident.** Mitigation: target 0 outside Skirmish (§3.3), and a test that a
  mission's opponent has target 0.

## 8. Acceptance criteria (ROADMAP candidates)

- [ ] ADAPT-A: in the scripted-player suites, Easy and Normal send no combat QUEUE while their army
  value is at or over `max(adapt_floor, share x player strength)`; Hard gives the same state hash
  with and without a target.
- [ ] ADAPT-B: the frozen arena defs, the perf goldens and an AI-vs-AI balance run are unchanged
  by ADAPT1-ADAPT4.
- [ ] ADAPT-C: against a turtling scripted player, Easy and Normal launch at least one wave before
  `all_in_tick`.
- [ ] ADAPT-D: AI-H1 on the adaptive build: a new player wins Easy comfortably, Normal is a fair
  fight, Hard is hard, median match 8-10 minutes, and Michael notes no visible sandbagging.
- [ ] ADAPT-E (phase 2): the notch is saved, moves at most one step per match inside the band, and
  a resumed match rebuilds the same AI.
