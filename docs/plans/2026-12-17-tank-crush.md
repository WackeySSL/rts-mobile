# Plan: tanks run over enemy infantry (tread contact)

Status: **Michael answered section 10 on 2026-12-17**: option A, the four tanks and both
harvesters crush, the AI dodge waits, CRUSH3 after AI-H1. Row 255. Base: `main` at e20c330a6. Rows:
CRUSH0 (this plan and the ADR) to CRUSH4 (optional). Decision record:
`docs/adr/0070-tread-contact.md` (0070 was free on `main` with no open PR naming an ADR, checked
2026-12-17).

## 1. Goal

Michael, 2026-12-17: "Lav en undersøgelse så man kan køre modstanderens folk over med tanks".
A tank or a harvester that drives into enemy infantry hurts and can kill it (Michael: "høster kan
også køre dem ned"). Friendly infantry never dies to it.
The design is our own: damage per tick of contact, no instant kill, no new order.

## 2. What exists today (read on `main` e20c330a6)

- **Classes:** `World.MoveClass` FOOT 0 / WHEELED 1 / TRACKED 2 / AIR 3 (`game/sim/World.gd:14`),
  `Armour` INFANTRY 0 (`:12`), `Layer` GROUND 1 / AIR 2 / LOW_AIR 4 (`:17`); def fields in
  `game/sim/defs/UnitDef.gd:25-26`. Tracked: both tanks of each side, artillery, tankers, Bunk
  Wagon, Spudder. Foot: rifle and rocket squads, Patchers, Menders. Drone squads are AIR
  `low_flying` (`data/units/*.tres`).
- **Tick order** (`game/sim/Sim.gd:41-143`): COMMANDS, FLOW (`:66`), GRIDS (`:69-72`, grids from
  start-of-tick positions), TARGETING (`:73`), INTENTS (`:76`), SEPARATION (`:79`), INTEGRATE
  (`:82`), PROJECTILES (`:85`), FIRE = `Combat.fire`, `Strike.run`, `Mines.run` (`:88-92`),
  REMOVE (`:93-103`), FOG, ECONOMY, PRODUCTION, MEMORY.
- **Movement** (`game/sim/Movement.gd`): `run` (`:138-263`) writes one intent step, at most the
  speed, with no C++ twin (`:178`). `integrate` (`:474`) adds intent and push and tests terrain
  only (`:422-432`): units never block units; buildings block via `move_cost`. Only Movement
  writes `intent_x/y` (fill `:170-171`; stall-out zero `:608`, kernel
  `native/sim_kernels/src/core/integrate.cpp:281-282`). They are unhashed SCRATCH arrays
  (`game/sim/WorldShape.gd:277`) and still hold this tick's intent in FIRE.
- **Separation is the only give-way rule** (`game/sim/Separation.gd`, twin `core/separation.cpp`,
  `bind/kernel_list.h:12-17`): a Jacobi push between overlapping rows of one layer (`:128`,
  touch = `d < r1 + r2`, `:134-137`), split 50/50 or 75 % to the idle one (`:163-168`,
  `data/rules.tres:14`), clamped to 60 per axis (`:170-171`, `rules.tres:15`), scan 16 / hits 8
  (`rules.tres:12-13`). No class rule: a squad shoves a tank as hard as the tank shoves it. The
  field yield (`Movement.gd:241-251`, P697f) is about crowds at a goal, not classes.
- **Damage and death:** `Combat.damage` (`game/sim/Combat.gd:115-118`), `Combat.fire` (`:278`), a
  unit fires in the tick it dies (`:77-80`). `Mines.run` (`game/sim/Mines.gd:18-25`) is the
  GDScript-only contact precedent in FIRE. `Removal.run` writes DIED and compacts
  (`game/sim/Removal.gd:49-91`); `Outcome.count_losses` counts every death
  (`game/sim/Outcome.gd:122-147`). No kill stat.
- **Randomness and teams:** the tick draws no random number (only `WorldLoad.gd:577-578`, at
  load; rng state is in the hash header, `WorldHash.gd:120`). No ally or team concept in
  `game/sim`: an enemy is another player >= 1; owner 0 (neutral, captives) never is.
- **Hand calculation (not run),** radii 450 + 300, push 60, idle share 75: a Bullhead (73/tick)
  pushes an idle squad ahead at about `d = 660` and keeps touching; a Flarejack (120/tick)
  outruns the push (it peaks near 144). A "centre under the hull" test (`d < 450`) would never
  fire for slow tanks; contact (`d < r1 + r2`) does.

## 3. Options

All three options share the data gate and the driving test:
- **Data gate:** `crush_damage` (int, 0 = none) on the vehicle's UnitDef and `crushable` (bool) on
  the infantry's.
- **Targets:** enemy GROUND rows only.
- **Driving:** only while the crusher's intent this tick is at least `crush_min_step_milli`
  (squared compare), so a pushed tank never crushes.

**A. Tread contact damage (recommended).** A new GDScript-only `Crush.run` in FIRE, after
`Mines.run`: each driving crusher deals `crush_damage` per tick to each crushable enemy it touches
(`d < r_c + r_i`, post-INTEGRATE). No dodge rule: separation pushes the squad, and a squad that
walks away takes a 50 % share instead of 75 %. Crushes are incidental; a deliberate crush is a
plain MOVE through the squad. No Command, no kernel change, no RNG.

**B. Instant kill under the hull, with a chance to dodge from `world.rng`.** Rejected: the first
per-tick rng draw (every crush moves the hash header), the hull test fails for slow tanks
(section 2), and all-or-nothing is hard to tune.

**C. A ram order plus step-aside.** A plus a new Command (types 19 and 22-29 are free,
`Sim.gd:148`), a command-bar aim, vehicles that steer at infantry (TARGETING, a kernel twin) and
an INTENTS sidestep for warned idle squads. Rejected for now: about 3x A's size, a native port, a
new touch control, and scope creep this late in the roadmap. It can follow A.

## 4. Recommended design (Option A)

### 4.1 Rule (`game/sim/Crush.gd`, new, about 140 lines with docs)

1. **Dormant check:** return when no type has `crush_damage > 0` (a flag set at prepare).
2. **Crushers**, rows in ascending order: a crusher is a type with `crush_damage > 0`, layer
   GROUND, `build_left == 0`, speed > 0, and intent at least the step.
3. **Scan:** the `sep_grid` 3x3 block around the crusher's cell, as in `Separation.gd:116-123`:
   - rows of other layers are skipped and not counted;
   - stop after `crush_scan` looks, counted in a new `Stat.CRUSH_CHECKS`;
   - a hit is `crushable`, owner >= 1, owner != the crusher's owner, and `d2 < (r_c + r_i)^2` in
     int64.
4. **Damage:** each hit takes `crush_damage` hp, flat, with no armour table or upgrade modifiers
   in v1. Hits add up, so the order of crushers does not matter.
5. **Event:** when a hit takes hp from above 0 to 0 or below, append one CRUSHED record (layout
   below). A row already at 0 hp or below (shot this tick by `Combat.fire`) is not hit and gives no
   record, so a squad shot dead and run over dies as shot. Two crushers on one squad give one
   record: the crusher whose hit crossed 0. Events are not state.
6. **Death:** REMOVE then writes DIED and counts the loss as usual.

**CRUSHED event layout** (`World.Event.CRUSHED = 13`, `EVENT_STRIDE` 8), the first six ints as
`WorldRows.write_unit_event` writes them for the victim, so the view reads it like DIED:

| Int | Field |
| --- | --- |
| 0 | `World.Event.CRUSHED` (13) |
| 1 | victim unit id |
| 2 | victim `pos_x` (milli, post-INTEGRATE) |
| 3 | victim `pos_y` |
| 4 | victim `type_index` |
| 5 | victim owner |
| 6 | crusher unit id |
| 7 | crusher owner |

The same tick's REMOVE then writes the victim's DIED record after it (FIRE runs before REMOVE), so a
CRUSHED and a DIED with the same victim id arrive in one tick's `events`, CRUSHED first. The view
(CRUSH2) plays the crush instead of the plain infantry death for that id and stays silent on the
DIED; every other DIED is unchanged.

**Grid cover:** the grid holds start-of-tick cells (1 000 milli, `World.gd:140`); the 3x3 block
still holds every post-INTEGRATE contact while `max r_c + max r_i + max crushable speed +
push_max <= 1000` (shipped: 450 + 300 + 80 + 60 = 890). A data test pins it; a world past the
bound misses contacts but stays deterministic.

### 4.2 Hook, twins, native checklist, determinism

- **Hook: FIRE**, not SEPARATION or INTEGRATE. Both are kernels: a hook there means two C++
  twins, lockstep tests, the sanitizer harness, and damage mixed into a pure push. In FIRE, Crush
  runs under the existing mark like Strike and Mines: no new `SimProbe.Phase`, no mask change.
- **Twins: none.** FIRE has no kernel (`rts-sim-conventions`, "Native kernels"). If FIRE is ever
  ported (ADR 0013 §1), Crush joins that twin.
- **One native line:** `STAT_COUNT` 14 -> 15 (`native/sim_kernels/src/bind/world_access.h:52`),
  or every kernel that reads `stats` refuses the World (splash precedent, ADR 0064 §10).
  Checklist: `build-native.sh`, pinned clang-format, the comment naming the stat, the suite
  under both `SimImpls`. Dropping the stat avoids this but loses the headless bound proof: keep it.
- **Determinism:** integer milli-tiles, int64 products, typed aliases before the loop, no
  allocation but one event resize, ascending rows; no RNG, Node or time.

### 4.3 Data (rule 5) and the Command path

- **Unit fields:** `UnitDef.crush_damage: int = 0` and `UnitDef.crushable: bool = false`, copied
  into the type tables `type_crush_damage` and `type_crushable`. Both go in `NOT_COPIED`
  (`game/core/MatchSnapshot.gd:180`); the view reads the event.
- **Rules:** `RulesDef.crush_min_step_milli` and `crush_scan`, both default 0, both in
  RULE_SCALARS. `WorldLoad.gd` is at 973 lines, so the wiring must stay small.
- **No new Command.** "Run over" is a plain MOVE (tap the ground behind the squad). ATTACK holds
  at weapon range and does not crush.
- **Unchanged:** CommandQueue, `Replay.FORMAT` 4 and `STATE_FORMAT` 13. No row column is added:
  crush writes only `hp`.

### 4.4 Hashes and replays

- **CRUSH1 (dormant): no state golden moves.**
  - Unchanged: `golden_hex`, `bases_golden_hex` and `air_golden_hex`
    (`data/dev/perf_gate.tres:85,146,183`, `tests/perf/test_golden_hashes.gd`), the guide's
    `GOLDEN_HASH` (`tests/ui/tutorial/test_guide_view_only.gd:125-127`), the smoke, FactionRig and
    mission pins.
  - `defs_hash` changes value (2 type tables, 2 rule ints). No literal is pinned, per ADR 0064 §11
    (not re-checked for newer tests).
  - Counts that move: `test_world_hash.gd:108`; `test_world_v1.gd:153, 258, 437, 439, 465`
    (stats 14 -> 15); `test_world_scenario.gd:113`; `test_deploy_state.gd:33` (`slice(-6)`, if
    the tables are appended last); `test_frozen_*_defs.gd` if they list keys (unverified).
  - Old resume files and replays are refused by `defs_hash` (`game/core/ResumeStore.gd:6`,
    `game/sim/Replay.gd:61`).
- **CRUSH3 (data on).**
  - Moves: every scenario that loads the shipped units and brings a tank into enemy infantry, i.e.
    the FactionRig pins in `tests/ai/`, the smoke hashes, and mission pins with that contact.
  - Frozen arenas (`data/dev/arena/`) never move.
  - Covered by new exception 37 (the highest in `docs/` is 36; verify against open PRs).
  - If the guide's `GOLDEN_HASH` or a resume fixture moves, the row stops and asks the lead.

## 5. Balance

- **Starting values** (data only, "no source yet", for the GitHub Actions balance run):

  | Field | Value | Effect |
  | --- | --- | --- |
  | `crush_min_step_milli` | 50 | 0.75 tiles/s: every tank qualifies at cruise, none while crawling |
  | `crush_scan` | 16 | |
  | `crush_damage` | 20 | Kills a 100-hp squad in 5 contact ticks (0.33 s) |

  - `crush_damage` 20 goes on light_tank, heavy_tank, renew_scout and renew_tank.
  - `crush_damage` 10 goes on the two harvesters, harvester (Tanker, 73/tick) and renew_tanker
    (Brine Runner, 93/tick), both TRACKED, radius 450 (Michael, Q2). Half the tanks' value: a
    harvester drives all match on its route, so its crushes are frequent and never aimed; 10 per
    contact tick still kills a 100-hp squad in 10 ticks (0.67 s) of contact, which a squad standing
    in an ore field gets. Tuned in data after the balance run.
  - `crushable` goes on the six foot types.
  - Not crushers in v1: artillery, the Bunk Wagon, HQ vehicles and wheeled vehicles.
- **Expected shift:**
  - Rocket squads lose the most. The GDD has tanks "weak against massed rocket squads"
    (`docs/GDD.md:92`), and a tank driven into a blob can now wipe it.
  - Scouts (Flarejack 120, Swift 147) become the best crushers; they are already strong against
    infantry (`GDD.md:91`).
  - Facet's faster tanks crush more often: a likely faction skew.
  - Infantry and medics (70-110 hp) lose value.
  - Every lever is in data: damage per tick, the step, the type list, and later a per-infantry
    percent.
- **AI and difficulty:**
  - The sim rule is the same for every player. A per-difficulty sim switch would break rule 4.
  - No AI code steers at infantry: ATTACK and ATTACK_MOVE units hold at range. So "Easy never
    steers at infantry" holds by construction, and AI crushes stay incidental at every level.
  - **Harvesters change that balance a little:** the AI's harvesters drive all match, so the AI
    now crushes human infantry that stands on its ore routes or fields, at every level, Easy
    included. The human's harvesters do the same to AI squads. Both sides get it equally; the
    effect falls on infantry parked on fields (raids, guards). The tankers' lower value (10) keeps
    it a hazard, not a weapon. The smoke's per-player `crushes` counter splits crusher kinds
    (tank, harvester) so the balance run shows it.
  - The deliberate crush is a human skill. Expected: humans gain against every level, Easy
    included. Unverified; the smoke gets a per-player `crushes` counter (CRUSH1, in tests/), and
    AI-H1 notes check it.
  - "Easy is already too hard (row 253)": no row 253 exists in `docs/ROADMAP.md`, so unverified.
    ADR 0069's cap counts army value and is unaffected.
- **Optional per-difficulty field (CRUSH4, after AI-H1):** `crush_dodge` on `AiDifficultyDef`.
  - 0 by default, so the frozen `perf_ai` files are unchanged.
  - Normal and Hard pull their own squads aside from a driving enemy crusher; Easy stays 0.
  - The code goes in a new `game/ai/AiDodge.gd`.
  - `crush_steer` is not proposed: it is Option C, and it would make the AI stronger.

## 6. Player side

- **Feedback (CRUSH2, view only, own or already-credited assets):**
  - CRUSHED replaces the infantry FADE in `EffectsLayer._add_death`
    (`game/view/EffectsLayer.gd:707-745`) with a squashed fade plus the `dust` flipbook puff
    (`assets/art/fx/dust.png`, prerendered by us, `assets/CREDITS.md:37`).
  - Sound: `sfx/impact/heavy_*` over `sfx/death/foot_*`, both already credited
    (CC0, `CREDITS.md:96-97`; CC-BY 3.0, `:98-100`). The cue goes in `BattleSounds` (`:180-182`) and
    `data/audio_cues.tres`.
  - Fog and hearing rules are the same as for DIED. Reduced effects drop the puff.
  - `EffectsLayer.gd` is at 987 lines (gdlint cap 1000), so the logic goes in a new
    `game/view/CrushFx.gd` with only the dispatch line in the layer.
  - A unique crunch or a track decal is a later art row, never third-party.
- **HOW_TO_PLAY** (CRUSH3, which makes the feature visible): row `combat-run-over` under Combat.
  - Action: "Drive a tank (Flarejack, Bullhead, Swift, Torque) through enemy infantry: tap the
    ground behind them". Harvesters (Tanker, Brine Runner) run over enemy infantry on their route
    too.
  - Result: each squad it touches is hurt every moment it drives (`crush_damage`). Own squads are
    never hurt. A tank on an attack stops at weapon range and runs no one over. Squads that walk
    away take less.
  - Teach: yes.
- **Touch:** no new control.

## 7. Test plan (proven headless)

- **`tests/sim/test_crush.gd`** (hand-built Worlds; every case under both `SimImpls`, because
  SEPARATION and INTEGRATE feed the positions):
  - a MOVE through an idle enemy squad: -20 per contact tick, then one CRUSHED (the layout of
    section 4.1, int by int), then DIED and a loss;
  - a harvester on its route crushes an enemy squad in its way; a squad shot dead the same tick
    gives no CRUSHED;
  - own, neutral, LOW_AIR and building rows are untouched;
  - an idle, crawling or push-only tank does nothing;
  - two crushers deal double damage and give one record;
  - `crush_scan` 1 caps the looks, and air rows are not counted;
  - `CRUSH_CHECKS <= crushers x crush_scan` on every tick of a 900-tick, 150-unit fixture;
  - all defaults 0 gives the same hash with Crush wired as unwired, and GDSCRIPT = NATIVE.
- **`tests/sim/test_crush_data.gd`:**
  - crushers are TRACKED GROUND (the four tanks and the two harvesters), crushables are FOOT
    GROUND INFANTRY;
  - the grid-cover inequality holds;
  - no crush key appears in `data/dev/arena/**`;
  - `defs_hash` coverage includes the new fields.
- **View:** `tests/view/test_crush_fx.gd` (fixed ring, no new nodes, fog-hidden crushes stay
  silent, reduced effects) and a BattleSounds cue case.
- **Unchanged:** every perf golden and the smoke step in `verify.sh`, in CRUSH1 and CRUSH3.
- **Mutation:** about 10 mutants in `Crush.gd`.
- **Balance:** one GitHub Actions run after CRUSH3.

## 8. Work split (one row = one PR, under ~400 production lines)

| Row | What | Who | Size (prod) | Depends on |
| --- | --- | --- | --- | --- |
| CRUSH0 | This plan + ADR 0070 (docs, 1 lens) | architect | docs | - |
| CRUSH1 | `Crush.gd`, def fields, type tables, rules, Event 13, Stat 14, `STAT_COUNT`, count pins, smoke counter (tests) | gameplay-dev | ~200 + 1 C++ line | ADR accepted |
| CRUSH2 | `CrushFx.gd`, EffectsLayer dispatch, BattleSounds cue, `audio_cues.tres`, LifeSettings lifetime | touch-ux-dev | ~130 | ADR (event layout) |
| CRUSH3 | Data on (4 tanks at 20, 2 harvesters at 10, 6 crushables, 2 rules), HOW_TO_PLAY row, exception-37 pins | gameplay-dev | ~20 data | CRUSH1, CRUSH2 |
| CRUSH4 | Optional: `crush_dodge` + `AiDodge.gd` | ai-dev | ~150 | CRUSH3, AI-H1 |

CRUSH1 and CRUSH2 run in parallel. CRUSH3 waits for both, so no crush is ever silent.

## 9. Risks

- **Rocket squads lose their role.** Watch tank/rocket trades in the balance run and tune in data.
- **Playtest confound.** ADR 0069 plans an AI-H1 baseline round, then an adaptive round. CRUSH3
  must not land between them (Michael, Q4). On `main` e20c330a6 AI-H1 is open
  (`docs/ROADMAP.md:214`, unticked) and no result is in `docs/balance/`, so whether the baseline
  round has been played is not on record: the lead asks Michael before CRUSH3 merges. If AI-H1 is
  not running, there is no constraint.
- **Grid cover.** A faster or bigger future infantry breaks the cover; the data test fails first.
- **A tank pressing on rock** keeps its intent and can crush a squad beside it while standing
  still. This is rare and documented. Fixing it needs pre-INTEGRATE positions; not in v1.
- **Factory exit.** A tank rolling out of its factory crushes enemy infantry at the gate. This is
  accepted.
- **Scope.** A new mechanic in Phases 5 to 7, kept to Option A: no Command, kernel or UI.

## 10. Michael's answers (2026-12-17)

1. **Option A**, damage per tick of contact, not an instant kill: **yes**.
2. **Who crushes: the four tanks and the harvesters** ("høster kan også køre dem ned"): Tanker
   and Brine Runner get `crush_damage` too, at 10 against the tanks' 20 (section 5).
3. **The computer's squads stepping aside (CRUSH4):** decided later, after AI-H1.
4. **CRUSH3 timing:** after the adaptive AI-H1 round, never between ADR 0069's two rounds; no
   constraint if AI-H1 is not running (section 9).

## 11. Acceptance criteria (ROADMAP candidates)

- [ ] CRUSH-A: in `test_crush.gd`, a driving crusher kills an enemy squad by contact under both
  implementations; own, neutral and air rows are never hurt.
- [ ] CRUSH-B: with crush off (frozen arenas), every perf golden is unchanged.
- [ ] CRUSH-C: the balance run after CRUSH3 keeps every win rate inside 40-60 % and no unit type
  under 5 % of production (the `balance-report` flags), rocket squads included.
