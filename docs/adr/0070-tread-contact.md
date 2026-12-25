# ADR 0070: Tread contact (tanks and harvesters run over enemy infantry)

**In short, for Michael:** a tank or a harvester that drives into enemy infantry now hurts it every
moment the two touch, and a squad that stays under the treads dies. Your own infantry is never hurt.
Tanks hit harder than harvesters (we start at 20 and 10 hit points per tick of contact). There is
no new button: to run a squad over, you send the tank through it with a normal move. A tank that is
attacking stops at its gun range and runs no one over. Harvesters crush enemy infantry that stands
on their route, so both you and the computer will lose squads parked in an enemy ore field. The
computer never aims its tanks at your infantry. The rule goes in switched off first, then switched
on in data after the AI-H1 playtest.

Status: **accepted (Michael, 2026-12-17)**: option A, the four tanks and both harvesters crush,
the AI dodge waits, CRUSH3 lands after AI-H1 (plan section 10). Written in row CRUSH0 on branch
`claude/tank-crush-plan` (base `main` at e20c330a6), from Michael's request of 2026-12-17 ("Lav en
undersøgelse så man kan køre modstanderens folk over med tanks"). Plan:
`docs/plans/2026-12-17-tank-crush.md` (rows CRUSH0 to CRUSH4).

**Amends, once accepted** (dated notes; no accepted line is rewritten):
- **ADR 0007 §10** (events): a new record kind, `CRUSHED` = 13 (§5 below).
- **ADR 0017 §3** (`World.Stat`): a new counter, `CRUSH_CHECKS` = 14; `STAT_COUNT` 14 -> 15 in
  `native/sim_kernels/src/bind/world_access.h:52`, the one native line (§4).

## Context

- Units share space through one rule only: separation (`game/sim/Separation.gd`, C++ twin
  `native/sim_kernels/src/core/separation.cpp`). It pushes overlapping rows of one layer apart and
  knows no classes: a squad pushes a tank as hard as the tank pushes it. Nothing else blocks units
  except terrain (`game/sim/Movement.gd:422-432`).
- Damage only lowers `hp`; `Removal.run` (`game/sim/Removal.gd:49-91`) writes DIED and counts the
  loss. `Mines.run` (`game/sim/Mines.gd`) is the GDScript-only contact rule in FIRE that this
  follows.
- The tick draws no random number, and `game/sim` has no ally concept: an enemy is any other
  player of 1 or more; owner 0 never is.
- A hand calculation (plan section 2) shows that a slow tank pushes an idle squad ahead of it and
  never gets the squad's centre under its hull. The rule therefore uses contact (`d < r1 + r2`),
  not "under the hull".

## Decision

1. **Option A, tread contact damage.** Options B (instant kill with a random dodge) and C (a ram
   order and a step-aside) are rejected: B would be the first random draw of a tick and fails for
   slow tanks; C is three times the size, needs a native port and a new touch control.
2. **Who and whom (data, rule 5).** `UnitDef.crush_damage: int = 0` makes a type a crusher;
   `UnitDef.crushable: bool = false` makes a type a victim. Starting values (CRUSH3): 20 on
   light_tank, heavy_tank, renew_scout and renew_tank; 10 on harvester and renew_tanker
   (Michael: "høster kan også køre dem ned"); `crushable` on the six foot types. Crushers must be
   GROUND; victims are GROUND rows of another player of 1 or more.
3. **When.** Only while the crusher drives: its steering step this tick (`intent_x/y`) is at least
   `RulesDef.crush_min_step_milli` (starting value 50). A tank that is only pushed never crushes.
   An ATTACK or an ATTACK_MOVE stops at weapon range when it meets a target, so a deliberate crush
   is a MOVE through the squad; any driving contact counts.
4. **Where in the tick.** A new GDScript-only `Crush.run` in FIRE, after `Mines.run`, on
   post-INTEGRATE positions. It scans the separation grid's 3x3 block around each crusher, capped
   by `RulesDef.crush_scan` (starting value 16) and counted in `Stat.CRUSH_CHECKS`. FIRE has no
   kernel, so there is no twin; the one native line is `STAT_COUNT`. Integers only, ascending rows,
   no RNG; the hits add up, so the order of crushers does not matter.
5. **Event.** A hit that takes a victim from above 0 hp to 0 or below writes one `CRUSHED` record,
   `[13, victim id, victim x, victim y, victim type, victim owner, crusher id, crusher owner]`: the
   first six ints are `WorldRows.write_unit_event`'s layout for the victim. A victim already at 0 hp
   or below is not hit. REMOVE then writes the victim's DIED in the same tick, after the CRUSHED.
   The view plays a crush in place of the plain infantry death for that id.
6. **No Command.** "Run over" is a plain MOVE. CommandQueue, `Replay.FORMAT` and `STATE_FORMAT`
   do not change; the rule writes only `hp`.
7. **The AI.** No AI code steers at infantry, at any level, and this ADR adds none. The AI's
   crushes are incidental: its tanks passing through and its harvesters on their routes. A
   per-level dodge for the computer's squads (`crush_dodge` on `AiDifficultyDef`, Easy 0) is
   CRUSH4, decided after AI-H1.
8. **Order of landing.** CRUSH1 (sim, dormant: every default 0) and CRUSH2 (view and sound) can
   land in parallel; CRUSH3 switches it on in data with the HOW_TO_PLAY row, after both, and not
   between ADR 0069's AI-H1 baseline and adaptive rounds.

Status note (2026-12-25, row 255, CRUSH3; the text above stays as accepted): **tread contact is on,
and a harvester crushes only on its owner's move order.** The values are the plan's: 20 for the four
tanks, 10 for the two harvesters. As accepted, a harvester also crushed on its own trips. In the
end-to-end match of `tests/e2e/test_skirmish_matches.gd` one unaimed tanker on its route then killed
10 of the 12 rocket squads that stood at the refinery in 7 seconds and the attack was lost; 5, 3 and
2 a tick did not win it either. Michael keeps the harvesters ("ja men høster kan også kører dem
ned"), so `Crush.run` asks one more thing of a type that harvests: order `MOVE` with `harvest_mode`
`IDLE`, the state that an order of its owner leaves (`Harvest.release`). On its own trips (`SEEK`,
`RETURN`), when it is sent to a field, and when it drives out of its factory it hurts nobody. No
computer orders its harvesters about, so theirs crush nobody; the sentences above on harvesters'
routes (Consequences, section 7) no longer hold. No column, format or kernel changes.
Known edge, accepted: `crush_scan` 16 can run out among about 24 squads that stand shoulder to
shoulder, and the 3x3 walk starts in the north-west, so a tank there may miss a squad it touches.
Measured over 160 drives with the cap at 16 and at 64: 8.89 and 8.92 squads crushed on average, and
no difference at 12 squads.

## Consequences

- **Hashes.** CRUSH1 moves no state golden (all defaults 0): the perf arenas' `golden_hex`,
  `bases_golden_hex` and `air_golden_hex`, the guide's `GOLDEN_HASH` and the smoke pins stay.
  `defs_hash` changes value (old resume files and replays are refused, as for any data change),
  and the stat and table count pins move. CRUSH3 moves the matches where a crusher meets enemy
  infantry, under a new exception 37. The frozen `data/dev/arena/` never moves.
- **Balance.** Rocket squads, the answer to tanks, lose the most; fast scouts become the best
  crushers; Facet's faster tanks crush more often. Every lever is in data and the balance run after
  CRUSH3 decides the values.
- **Harvesters crush for both sides,** including the computer's at every level: infantry parked on
  an enemy ore route is at risk. The harvesters' lower value (10) keeps it a hazard, not a weapon.
- **Known edges (accepted):** a tank pressing against rock keeps its steering step and can crush a
  squad beside it while standing still; a tank leaving its factory crushes enemy infantry at the
  gate.
