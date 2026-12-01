# ADR 0064: Artillery splash

**In short, for Michael:** an artillery shell will also hurt enemy units standing close to where
it lands, not only the unit it was aimed at. Units near the impact take a share of the hit (we
start at half), and the area is a circle around the impact (we start at one tile). Your own units
and buildings are never hurt by your shells; buildings still take the direct hit, as today. You see
a burst as wide as the circle where a shell lands. The rule goes in first switched off (all numbers
0), so nothing changes in a match. It is switched on later, as its own balance round after round 2,
and kept only if the balance run shows that it works: fewer rifle squads, more artillery kills.
Six short questions are at the end, each with a recommendation.

Status: **accepted, 2026-11-30** (Michael: "ja til splash-anbefalingerne", every recommendation
below). Proposed the same day. Written by the architect in row ECO1s1 on branch
`claude/eco1-answers` (base `main` at ad0a21bd). Plan: `docs/plans/2026-11-30-eco1-economy-roles.md`
(rows ECO1s1-ECO1s3). Michael's yes to writing it: question 1 of that plan, answered "A" on
2026-11-30 (plan lines 321-328).

**Amends, once accepted** (dated notes placed by the row that accepts it; no accepted line is
rewritten):
- **ADR 0007 §10:** the `IMPACT` record gains two fields (§7 below).
- **ADR 0009 §4:** "Splash damage ... come with artillery in Phase 3/4" (line 260) is settled here.
- **ADR 0018 §8 and question 4:** "Artillery has no splash damage in Phase 3 ... Phase 4's balance
  runs decide whether it needs one" (lines 296-297, acceptance answer 4 at line 19). The runs have
  decided; this ADR is the rule.
- **ADR 0031 §8:** the splash item in "Rule changes are not tuning" (line 485) becomes this ADR
  and rows ECO1s2-ECO1s3.

## Context

### What the balance runs say (the plan, run 46355924626)
- Rifle squads (100 credits) are **500 ‰ of all units** on Normal, for 142 ‰ of the unit money,
  at 11.44 / 7.59 kills per 1 000 credits (Ironward / Facet). Artillery is 80 ‰ of units for
  203 / 204 ‰ of the money, at 2.71 / 2.89 (plan lines 110-114).
- Rifle squads have been half or more of all units in every Normal set since the first report:
  57 %, 55 %, 50 % (plan lines 121-127).
- The GDD gives artillery "Buildings, groups" as its strength (`docs/GDD.md:83`). Nothing in the
  sim makes it good against groups today: it is a single-target gun.
- Kills are estimates: credit goes to the last shooter (ADR 0031 §4; plan line 60), which flatters
  cheap fast-firing rifles. ECO1a2 (damage per type) measures by how much.

### What artillery does today (read on `main` ad0a21bd)
- **The guns.** `data/weapons/artillery_gun.tres:8-13`: range 9 000, `min_range` 3 000, damage 80,
  cooldown 60 ticks, `projectile_speed` 300, `vs_armour` 60 / 60 / 50 / 150 (infantry, light,
  heavy, building); no `targets` line, so the default 1 (ground only, `WeaponDef.gd:20`).
  `arcline_gun.tres` is the same but for range 10 000. Each is the weapon of one type only
  (`data/units/artillery.tres:4`, `data/units/renew_artillery.tres:4`).
- **The shell.** `Combat.advance_projectiles` (`game/sim/Combat.gd:119-209`) walks the slots in
  ascending order (`:149`). A shell homes: while the target has a row, the aim follows it
  (`:156-162`), and the last step lands exactly on the aim (`:60-62`, `:166-176`). On arrival the
  target alone takes `Combat.damage(base, percent, dealt, taken)` (`:177-185`), where `dealt` is
  the shell owner's weapon modifier and `taken` the target's type modifier, read at impact
  (`:63-65`, `:183-184`). Then one `IMPACT` record `[4, projectile id, x, y, target id or 0, weapon,
  0, 0]` (`:186-196`). A target that is gone leaves the shell to land on its last aim and hit
  nothing (`:67-69`).
- **The damage formula.** `Combat.damage` = `max(1, base * percent * dealt * taken / 1 000 000)`,
  0 when the percent is 0 (`Combat.gd:111-114`).
- **A full pool.** With no free slot, `fire` applies the hit at once as a hitscan, counts
  `projectile_overflow` and writes no `IMPACT` (`Combat.gd:320-329`, `:50-53`). The perf test holds
  that count at 0.
- **What `fire` treats as an enemy and a building.** An enemy is an owner that is neither the
  shooter's nor 0 (`Combat.gd:287`); a building is a type with `type_foot_w` above 0 (`:281`); a
  target on a layer the weapon cannot hit gets no shot (`:291`).
- **Targeting** picks the highest percent against the candidate's armour, then the nearest, then
  the lowest row (`game/sim/Targeting.gd:98-99`). Artillery therefore prefers a building (150) to a
  squad (60) when both are in range. This ADR does not change that.

### Area damage that exists today
- **Mines.** `Mines._blast` (`game/sim/Mines.gd:329-365`) hits every row within
  `weapon_blast_milli` of the cell centre that belongs to another player, is not neutral, is mobile
  (`type_speed` above 0, so no buildings) and is on the ground layer (`:351-356`), by squared
  integer distance with an inclusive edge (`:357-360`), with the armour percent and
  `Upgrades.taken` (`:362-364`). It scans every row once per blast, with typed aliases taken once
  per blast (`:339-350`).
- **The rupture.** `Strike._land` (`game/sim/Strike.gd:223-250`) hits every row of any owner in its
  radius, buildings included (by the footprint centre, the row's position), filtered by the strike
  weapon's layers (`:248`).
- **The overload** (ADR 0047) hits buildings only.

### `weapon_blast_milli` already exists
- `WeaponDef.blast_milli` (`game/sim/defs/WeaponDef.gd:21-23`, "A mine weapon's blast radius ... 0
  for every other weapon"), copied to `World.weapon_blast_milli` (`game/sim/World.gd:394-395`, "read
  only for mine weapons") by `WorldLoad.gd:402`, padded with 0 (`:687`).
- It is in `WEAPON_ARRAYS` (`game/sim/WorldShape.gd:126`), so in `defs_hash`
  (`game/sim/WorldHash.gd:67-77`), and in the snapshot (`game/core/MatchSnapshot.gd:71`, `:379`,
  `:697`).
- Every reader indexes it by a **mine** weapon: `Mines._blast`, `EffectsLayer._add_mine_blast`
  (`game/view/EffectsLayer.gd:407-411`), `MineLayer._add_scorch` (`game/view/MineLayer.gd:370`) and
  `CarryRules.blast_of` (`game/input/CarryRules.gd:116-122`). A data test keeps a mine weapon from
  being any type's gun (`tests/sim/test_defs_data_mine.gd:93-104`), so the two uses never meet.
- Today, setting it on `artillery_gun.tres` changes nothing in a match (plan line 166-167): it only
  moves `defs_hash`.

### Kernels
No C++ kernel touches projectiles or damage. The kernels are FLOW, SEPARATION, INTEGRATE,
TARGETING and FOG (`native/sim_kernels/src/bind/kernel_list.h:12-17`); PROJECTILES and FIRE are
GDScript, with a port that is conditional on their `PERF` line (`Combat.gd:80-81`, ADR 0013 §1). No
kernel reads `weapon_blast_milli` or any weapon table this ADR adds. The one native line this ADR
touches is a mirror constant: `STAT_COUNT` in `native/sim_kernels/src/bind/world_access.h:52`
(§10).

### Kills, losses and attribution
- The sim keeps **no kill stat**. There is no `stat_killed`. Its stats are per owner: `stat_built`,
  `stat_lost_units`, `stat_lost_buildings` and `stat_harvested` (`WorldShape.gd:151-154`).
  `Outcome.count_losses` adds every dying row to its owner's loss count, whatever killed it
  (`game/sim/Outcome.gd:107-131`).
- `MatchSummary` copies those losses (`game/meta/MatchSummary.gd:114-115`); trophies read them
  (`game/meta/TrophyRules.gd:51`). Nothing in the game credits a killer.
- Kill credit lives only in the balance harness, outside the sim: `tests/smoke/smoke_count.gd:19-24`
  (a shot at the row in its dying tick, then a rupture within its radius, then the row's last
  shooter), `_died` (`:276-300`) and `_striker_at` (`:452-460`). ECO1a adds a mine blast before the
  last shooter (plan line 246).
- `IMPACT` names the shell and its weapon, not its shooter or the shooter's player
  (`Combat.gd:186-196`). `events` is runtime data, rewritten each tick and not hashed
  (`World.gd:662`, `WorldShape.gd:261-263`).

### The view
- `EffectsLayer._on_ticked` reads `SHOT`, `IMPACT`, `DIED` and `MINE_BLAST` (`EffectsLayer.gd:353-374`).
  An `IMPACT` adds a puff where the player sees the point (`:501-514`). A `MINE_BLAST` adds a `BURST`
  quad as wide as the weapon's `blast_milli`, where the player sees it or lost a unit to it
  (`:403-427`). Both go into a fixed ring of slots (`:92-96`, `:567-568`): no object per effect.
- Reduced effects keep "what tells the player something" and drop the ambient
  (`game/view/LifeSettings.gd:15-20`); the burst's lifetime is `blast_life_ms`
  (`LifeSettings.gd:356-361`).

## Decision

### 1. The rule: splash lands with the shell, in PROJECTILES
When a shell arrives in `Combat.advance_projectiles`, after the primary target's hit as today, and
before the `IMPACT` record:
- if `splash_percent` is above 0 and `weapon_blast_milli[weapon]` is above 0, every row that §4
  admits, other than the primary target's row, within the blast radius of the landing point takes
  the splash hit of §2;
- the landing point is the shell's position at arrival, `(x, y)` of the record, which is the target's
  position when it still has a row (`Combat.gd:60-62`);
- a shell whose target is gone still splashes at its landing point (it came down there); no row is
  skipped as primary then.

The same helper serves the full-pool path in `fire` (`Combat.gd:320-329`), centred on the target's
position, so the rule does not depend on how full the pool is. That path still writes no `IMPACT`
(ADR 0009 §4's note), so it shows no burst and earns no harness credit; the perf test keeps it at
0.

One static helper, `Combat._splash(world, x, y, weapon, owner, skip_row) -> int` (returns the rows
tested), shaped like `Mines._blast`: it aliases what it reads into typed locals once per call (at
impact cadence, not per row) and runs one inlined loop over the rows.

### 2. The share (question 1): one shared percent, no falloff
- **One rule int, `splash_percent`**, in `RulesDef` and `data/rules.tres`, for every splash weapon.
  0 = no splash anywhere. A data test keeps it in 0..100.
- **Flat inside the radius, no falloff.** Every admitted row inside the circle takes the same share:
  one number to tune, the burst on the screen is exactly the damage zone, and no square root or
  distance band is needed.
- **The splash hit**, integers only, with the primary's formula and then the share:
  `hit = Combat.damage(base, percent, dealt, taken)`, then
  `splash = max(1, hit * splash_percent / 100)` when `hit` is above 0, else 0.
  `percent` is the weapon's share against the row's armour, `dealt` the shell owner's modifier for
  the weapon, `taken` the row owner's for its type (§5). Range: `hit` is below 2^37 with the data
  bounds of `Combat.gd:84-86`, so `hit * 100` stays far inside an int64.
- **Why one shared int:** the plan's round shape. A share per weapon would make four numbers (two
  shares and two radii) and two rounds; one shared share and two radii are three numbers, one round
  at the cap of three (plan line 259). The factions can still differ through their radii.

### 3. The radius (question 2): per weapon, the existing `blast_milli`
- **The field is reused:** `WeaponDef.blast_milli` / `World.weapon_blast_milli`. It is already a
  weapon table in `defs_hash` and the snapshot, so no table, list or snapshot field is added. A gun's
  blast is its splash radius; a mine weapon's stays its blast (the two never share a weapon, the
  data test above). The doc comments at `WeaponDef.gd:21-22`, `World.gd:394` and
  `MatchSnapshot.gd:378` are reworded in ECO1s2.
- **Measured** from the landing point to each row's position (the unit's centre), by squared integer
  distance, **inclusive edge**: `dx * dx + dy * dy <= blast * blast`, as `Mines._blast` and
  `Strike._land`. The unit's body radius is not added. Squared distances stay in int64 locals,
  never in a `PackedInt32Array`.
- **Data tests (ECO1s2):** a weapon with `blast_milli` above 0 is either a mine weapon (today's
  rule) or a gun with `projectile_speed` above 0 (a hitscan gun lands no shell, so its blast would
  be a silent no-op); it is at most 3 000 (the smaller shipped rupture radius,
  `data/units/fossil_strike.tres:23`); and a splash gun is the `weapon` of exactly one unit type in
  `data/units/` (the harness maps weapon to type, §7).

### 4. Who is hit
- **Friendly fire (question 3): none.** Only rows of another player: not the shell's owner, not the
  neutral owner 0 (as `fire` and `Mines._blast`). There are no alliances in the sim, so "another
  player" is every enemy.
- **Buildings (question 4): not hit by splash.** A row whose type has `type_foot_w` above 0 is
  skipped (`Combat.gd:281`'s building test). Artillery's direct hit on a building stays at 150 %.
  So footprints never count, and dense bases do not multiply the damage. Mobile rows inside or
  leaving a footprint (a unit driving out of its factory) are units and are hit.
- **Air:** follow `weapon_targets`, as `fire` (`Combat.gd:291`) and the rupture (`Strike.gd:248`):
  a row is hit only if `weapon_targets[weapon] & type_layer_bit[type]` is not 0. Both artillery
  guns are ground only, so aircraft and drone squads are never splashed. Carried squads are not rows
  (ADR 0036), so they are not hit either.
- **Rows already at 0 hp or below** in this tick are still hit, as a shot hits them
  (`Combat.gd:66-67`); they die in REMOVE as today.

### 5. Order, armour, upgrades, determinism
- Slots ascending (as today), and inside one splash rows ascending, which is ascending id. Damage
  only subtracts from `hp` and nothing in PROJECTILES reads `hp` to decide, so the result does not
  depend on the order; the order is fixed anyway, for the tests and a future port.
- Armour percent from `weapon_vs_armour` of the shell's weapon against the row's armour class; a
  percent of 0 gives 0, as every hit.
- Upgrades as the primary hit, read at impact: `Upgrades.pick(mod_dealt, ..., owner, weapon)` and
  `Upgrades.pick(mod_taken, ..., row owner, row type)` (`Combat.gd:183-184`). (`Mines._blast` passes
  100 for `dealt`; a shell has a shooter's player, so it keeps the modifier.)
- No randomness, no float, 15 Hz unchanged. No new state: splash reads hashed state and writes only
  `hp`, so the state hash covers it through `hp`.

### 6. Data and numbers
- **ECO1s2 (dormant):** `RulesDef.splash_percent: int = 0` appended to `RULE_SCALARS` and repeated
  in `UNHASHED_SCALARS` (`WorldShape.gd:291`, `:355`); `data/rules.tres` gets `splash_percent = 0`;
  the frozen `data/dev/arena/rules.tres` gets no key, so it reads the script default 0 (the script
  defaults equal the frozen file, `tests/sim/test_defs_data.gd:143-147`). Every `blast_milli` on a
  gun stays 0.
- **ECO1s3 (on): three numbers, one PR each, one round** (ai-dev, ADR 0031 §8, exception 20):
  1. `splash_percent` in `data/rules.tres`;
  2. `blast_milli` in `data/weapons/artillery_gun.tres`;
  3. `blast_milli` in `data/weapons/arcline_gun.tres`.
- **Starting values** (ECO1s3's to change, the round decides): `splash_percent` **50**, both
  `blast_milli` **1 000**. Reason: rifle squads form up 900 apart (`formation_spacing`,
  `data/units/rifle_squad.tres:14`, `renew_rifle.tres:14`), so a one-tile circle reaches the four
  nearest neighbours of the target, not the diagonal ones. Against a Rig Hands squad (100 hp) a
  shell does 48 to its target (80 x 60 %) and 24 to each neighbour. 1 000 is the Shot Truck mine's
  blast and under the Seeder's 1 500 (ADR 0037 §8). The two radii start equal, so the round
  compares like with like; Facet's "precise" (GDD) can later be a smaller Arcline radius.
- The frozen arena copies (`data/dev/arena/weapons/artillery_gun.tres`, `arcline_gun.tres`,
  `data/dev/arena/rules.tres`) are never edited by these rows.

### 7. The record and attribution (question 5)
- **`IMPACT` gains two fields** (ADR 0007 §10): `[4, projectile id, x, y, target id or 0, weapon,
  owner, splash radius or 0]`. `owner` is the shell's owner (`proj_owner`), always written; the last
  field is the radius used, 0 when no splash was applied (`splash_percent` 0, or a weapon with no
  blast). Events are not state (`World.gd:662`), so no hash moves; the record says what happened,
  and the view and the harness need no rule of their own. No record per victim: the count of records
  stays one per landed shell.
- **In the game:** a splash death is a loss for the victim's owner like any death
  (`Outcome.count_losses`), so `stat_lost_units`, `MatchSummary`, the result screen and trophies
  need no change. The game has no kill stat, so there is no killer to credit.
- **In the balance harness** (`tests/smoke/smoke_count.gd`, ECO1s2): a DIED row is credited, in this
  order, to: a shot at it in its dying tick; a rupture within its radius; (from ECO1a) a mine blast
  within its `blast_milli`; **a splash `IMPACT` of the dying tick whose owner is not the victim's and
  whose radius covers the DIED point** (credited to that owner and to the one type that fires the
  record's weapon, §3's data test); then the last shooter. The splash IMPACTs of a tick precede its
  DIED records (phase order, `Combat.gd:94-97`), and positions do not change between PROJECTILES and
  REMOVE, so one pass over the records is exact. The splash shell's own primary target lies at
  distance 0, so it is credited to the shell too. Like the rupture's, this credit is an upper bound
  when another shell's primary hit also landed on the row in that tick.
- With splash dormant, every record's radius is 0, so the counter gives the same numbers as before
  and rounds 1 and 2 stay comparable with B.
- The `owner` field also gives ECO1a2 (damage per type) the shooter's player, once ECO1s2 has merged.

### 8. The view (question 6)
- On an `IMPACT` whose radius field is above 0, `EffectsLayer` adds a `BURST` as wide as the circle
  of that radius at the landing point (a side of twice `IsoProjection.ellipse_px(radius).x`, which is
  the half-width; ground height, as `_add_mine_blast`, whose burst has the same full width since
  ECO1s2v),
  next to the puff it draws today, where the local player sees the point. One ring slot, no object,
  no new draw call.
- **No new art and no new sound:** the burst flipbook of ADR 0059 and the impact cue of today. No
  extra outline ring: the burst is the area.
- **The look waits for the realistic FX (Michael, 2026-11-30):** he turned down today's flat burst
  for the splash: "too cartoon-like; must be realistic like fire and smoke". The splash burst is a
  `BURST` like the mine blast and the rupture, so it takes the realistic look with them from P765
  (explosion smoke flipbook) and P773 (fireball) of `docs/plans/2026-11-29-realistic-fx.md`, whose
  gate shots include a splash `IMPACT`. ECO1s2v ships only the hook. **ECO1s3 (splash on) waits for
  P773**, so no player ever sees the flat splash burst. The mine burst takes the same full width in
  ECO1s2v (Michael, 2026-11-30: the burst shows the whole damage zone).
- **Mine and rupture bursts show the whole damage zone (Michael, 2026-11-30):** `_add_mine_blast`
  and `_add_ruptures` take the same side of twice `IsoProjection.ellipse_px(radius).x` in ECO1s2v.
- **Reduced effects keep it:** it tells the player where damage landed, like the mine burst and the
  superweapon effects (`LifeSettings.gd:15-19`).
- Splash victims get no hit flash of their own (no per-victim record); their health bars drop.
  `AttackCues` reads the record's target (`game/ui/AttackCues.gd:105-108`), so a player who is hit
  only by splash, and is not the shell's target's owner, hears no cue. That can happen only with
  more than two players; left as is.
- With splash dormant, the radius field is 0 and nothing new is drawn.

### 9. Kernels and the twin rule
No kernel resolves projectiles or reads `weapon_blast_milli` (Context), so no twin is written and no
lockstep test changes. If PROJECTILES is ever ported (ADR 0013 §1's port rule; splash adds to its
cost, §10), the splash loop is part of the twin from then on.

### 10. Cost (150 units at 60 fps)
- One scan of the rows per **splash** impact: at most `max_rows` (256, `data/rules.tres:21`) row
  tests, each a few int compares, typed aliases once per impact, no allocation, no event besides the
  existing `IMPACT`. With splash off: one int compare per landed shell.
- Expected: artillery is 80 ‰ of units, so about 12 of 150; at one shell per 60 ticks that is 0.2
  splash impacts a tick, about 30 row tests a tick on average. The worst tick (all 12 land together)
  is 12 x 256 = 3 072 tests, the size of a mine-heavy tick. The spatial grid is not used: it is built
  in GRIDS, before INTEGRATE moves the rows, and its cell lists are not in id order; a bounded scan is
  simpler and exact, as in `Mines._blast`.
- A new stat, **`SPLASH_CHECKS`** (`World.Stat` 13), counts the rows tested, as `MINE_CHECKS` does
  for mines. `STAT_COUNT` in `world_access.h:52` moves 13 to 14 in the same PR, else every kernel that
  reads `stats` refuses the World (a one-line native edit: build-native, the pinned clang-format and
  the "Native kernels" checklist apply). Stats are runtime, not hashed (`WorldShape.gd:261-263`).
- The perf arena keeps splash at 0 (frozen data), so `[sim]` never times it; the bound above and the
  `SPLASH_CHECKS` test stand in. A timing of splash comes only from CI, if ever needed.

### 11. Hashes and goldens
- **ECO1s2 (dormant):** no new hashed array, no `STATE_FORMAT` change, no golden moves:
  `golden_hex`, `bases_golden_hex`, `air_golden_hex`, `TICK_0_SEED_1`, the guide's `GOLDEN_HASH`,
  the smoke and FactionRig pins stay. `defs_hash` changes value for every scenario (one more rule
  int); no test pins a `defs_hash` literal, so what moves are the rule counts (58 to 59 in
  `tests/sim/test_world_hash.gd:93`, `test_world_scenario.gd:105`, `test_world_v1.gd:137`; the int
  count at `test_world_v1.gd:409`) and the rules table of `test_defs_data.gd:68`; plus the
  `IMPACT` literals that now carry the owner (`tests/sim/test_combat_projectiles.gd:86`, `:205`,
  `:243`, `:302`, `:332`, `:355`, and any in `test_combat_fights.gd`). A resume file of an earlier
  build is refused by its `defs_hash` (`game/core/ResumeStore.gd:6`), as for every data change.
- **ECO1s3 (on):** trajectories move in every scenario that loads the shipped `data/rules.tres` or
  rosters and has artillery fire. That is a tuning round: exception 20's pins (the
  `test_defs_data.gd` tables, the FactionRig match pins in `tests/ai/`, the smoke hashes) move and
  are listed. The frozen arenas do not move (ADR 0031 §8). If a pin outside exception 20 moves (the
  guide's `GOLDEN_HASH`, a mission pin, a resume fixture), the row stops and asks the lead, as the
  plan says (lines 241-242); the next free exception number is 35 (34 is the HQ vehicle plan's).

### 12. Tests ECO1s2 needs (headless, gdUnit4)
In `tests/sim/test_combat_splash.gd` (new), on hand-built Worlds of the frozen defs, each with a
splash weapon:
1. Dormant: `splash_percent` 0 with a blast, and a blast of 0 with a percent: neighbours keep their
   hp, `SPLASH_CHECKS` 0, the record's last two fields owner and 0.
2. The radius edge: rows at `blast` and at `blast + 1` from the landing point (on an axis and on a
   diagonal); the first is hit, the second not.
3. The share: `max(1, hit * percent / 100)` with an odd hit (truncation) and a hit of 1 (stays 1).
4. Skips: an own row, a neutral row, a building (and a site), an aircraft and a drone squad inside
   the radius keep their hp; an enemy unit leaving a factory footprint is hit.
5. The primary target takes the full hit only, not full plus share.
6. A gone target: the shell lands on its last aim and still splashes there; nobody is skipped.
7. Armour percent: a weapon with 0 against one class leaves that class untouched.
8. Upgrades: a `mod_dealt` on the shell's owner and a `mod_taken` on the victim's type, each on its
   own and both together.
9. Ascending order and many shells: two shells landing on overlapping circles in one tick; the hp
   equals the sum of their hits, and the records are in slot order.
10. The full-pool path splashes the same rows with no `IMPACT`.
11. `SPLASH_CHECKS` equals the rows tested (one call: the row count).
12. Determinism: a short match with splash on, run twice, gives the same checkpoints; under
    `SimImpls` both implementations give the same final hash (no kernel touched).
13. Data tests of §3 (blast on a hitscan gun refused, the 3 000 bound, one type per splash gun) and
    `splash_percent` in 0..100.
14. The counter (`tests/smoke/`): a splash death credited to the shell's type and player; a shot in
    the dying tick wins over a splash; a death outside the radius goes to the last shooter; the state
    hash is the same with and without the counter; with radius 0 everywhere the counts equal today's.
Mutants (about 8; CLAUDE.md allows about 10): the `<=` edge to `<`; the own-owner skip; the
neutral skip; the building skip; the layer test; the primary skip; the `max(1, ...)`; the
`splash_percent > 0` gate.

### 13. Rows (a proposal for the plan)
- **ECO1s2** (gameplay-dev, after this ADR is accepted, ~110 lines): §1-§7 and §10-§12: the rule,
  the rule int, the record fields, the stat with its `STAT_COUNT` line, the doc comments, the data
  tests and the harness credit.
- **ECO1s2v** (touch-ux-dev or gameplay-dev, after ECO1s2, ~25 lines): §8, the burst on a splash
  `IMPACT`, with `tests/view/test_effects_layer.gd` cases (a burst for radius above 0 where seen,
  none at 0, none in fog, kept under reduced). Split out so each PR has one concern.
- **ECO1s3** (ai-dev, a round of its own after ECO1j and P773, §8): the three numbers of §6. The PR with
  `splash_percent` adds the player's entry to `docs/HOW_TO_PLAY.md` (an artillery shell also hurts
  enemy units close to where it lands, shown by a burst; own units and buildings are safe from it)
  and its help row. If the round reverts, the entry goes with it.

## Consequences
- Artillery gets the job the GDD gives it, with one rule and three numbers; with the numbers at 0
  nothing changes, so ECO1s2 can merge long before the round.
- **The keep test of ECO1s3 needs care** (plan line 259):
  - The rifle production share is the AI's draw (role weights in `data/ai/`). Splash may kill more
    squads and the AI may then build more of them, so the share can rise even when splash works.
  - The harness credit moves too: §7 credits a splash shell's primary kill to the shell, where
    today the last shooter may get it.
  - So the round report should also read rifle survival and ECO1a2's damage per type, not the share
    and kills alone.
- One more number per weapon is now meaningful on guns; the data tests keep a blast off hitscan guns.
- The `IMPACT` record changes shape for every reader. The view and the harness are updated in
  ECO1s2/ECO1s2v. `AttackCues`, `BattleSounds` and `HitFx` read only fields 1-5, which keep their
  meaning.
- PROJECTILES costs more when splash is on; it stays GDScript and inside the bound of §10.
- Bombers (hitscan, speed 0) get no splash under this rule. Splash for them would need shells or a
  hitscan variant: a new ADR, not in ECO1.

## Options considered
- **No splash; reword the GDD** ("Buildings, long range"). No code, but artillery stays a
  900-credit single-target gun at 2.7-2.9 kills per 1 000 credits, and nothing in the rules answers
  massed squads. Michael chose splash (plan question 1, A).
- **A share per weapon.** Lets the factions differ by share too, but four numbers and two rounds
  (plan line 259). The radii already give the factions room to differ.
- **Falloff** (linear by distance, or an inner and an outer band). Needs a square root per row or a
  second radius and a second share: more numbers and a burst that no longer shows the damage zone.
- **Friendly fire.** More "real", but it punishes the player's own blob, makes the AI's held
  artillery (ADR 0037 §15) hurt its own waves, and needs AI code to avoid it. Out of scope.
- **Splash on buildings**, by the footprint centre (as the rupture) or by the footprint. Raises
  artillery's base damage on dense bases, which it already beats at 150 %, and mixes the round's
  measure (rifle squads) with base sieges. Can come later with its own number.
- **A new field `splash_milli`** next to `blast_milli`. Adds a weapon table, a snapshot field and a
  `defs_hash` entry for a value that means the same thing. Reuse is cleaner, and the two uses never
  share a weapon.
- **A query on the targeting grid** instead of a row scan. Its cells are 4 tiles, built before
  INTEGRATE moves the rows and not in id order: it needs a margin and a sort for no gain at 150
  units.
- **Splash-aware targeting** (aim at the thickest group). Touches TARGETING and its C++ twin, adds a
  neighbour count per candidate. Not needed for the round; can follow if splash is kept and the
  shells still land on lone targets.

## Questions for Michael
Six questions; answering "ja til anbefalingerne" takes every recommendation. **Answered
2026-11-30: as recommended, all six.**

1. **How much do units near the impact take?** A: **one share for all artillery, the same inside the
   whole circle, starting at half of the hit (rec.)**. B: less the farther from the centre. C: a
   share per artillery type. A is one number to tune and the burst shows exactly where it hurts.
   - **Michael, 2026-11-30: as recommended.** One shared `splash_percent`, flat, starting at 50.
2. **How big is the circle?** A: **set per artillery gun, measured to the middle of each unit,
   starting at one tile for both sides (rec.)**. B: one size for all. A lets Facet's Arcline later be
   more precise (smaller) than Ironward's Mortar Rig.
   - **Michael, 2026-11-30: as recommended.** Per gun through `weapon_blast_milli`, starting at
     1 000 for both.
3. **Can splash hurt your own units?** A: **no, only enemy units; neutral units are safe too
   (rec.)**. B: yes, your own as well. A keeps your own clumps safe and the computer opponent simple.
   - **Michael, 2026-11-30: as recommended.** No friendly fire; own and neutral units are safe.
4. **Do buildings take splash?** A: **no; buildings take only the direct hit, which already does
   150 % (rec.)**. B: yes, by the building's middle. A keeps this round about squads.
   - **Michael, 2026-11-30: as recommended.** No splash on buildings.
5. **Who gets credit for a splash kill?** A: **in the game it is simply a loss for the side that
   lost the unit, as today (there is no kill count); in the balance report the kill goes to the
   artillery that fired (rec.)**. B: the report keeps "last shooter".
   - **Michael, 2026-11-30: as recommended.** A loss for the owner in the game; the balance
     counter credits the shell's owner and type.
6. **What do you see?** A: **a burst as wide as the circle where the shell lands, with the art and
   sound we already have; it stays on with reduced effects (rec.)**. B: an outline ring as well.
   C: nothing new.
   - **Michael, 2026-11-30: as recommended.** A burst as wide as the circle, on with reduced
     effects.
