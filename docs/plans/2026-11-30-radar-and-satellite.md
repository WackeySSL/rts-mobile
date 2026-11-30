# Plan: the radar needs a working radar building, and the satellite is researched

Date: 2026-11-30. Author: architect, on branch `claude/plan-radar-satellite` (base `main` at
d44c07ca). Rows P840-P849. Checked free: P000-P999 with `git grep -h -o "P[0-9]\{3\}"` over `docs/`
on `origin/main` and on all 1,034 remote branches, plus the commit messages of `git log --all`.
The highest used were P823 (`claude/exit-unload-plan`) and P899 (the same plan's reserve);
P824-P898 were unused. Exception 33 is the next free one (31 and 32 are the exit-unload plan's).
Renumbered 2026-11-30 by the lead's assignment: P830-P839 were taken in parallel (P830 is s15's
oil pumpjack, s13's HQ-vehicle plan claimed P830 and up), so this plan holds P840-P849; ADR 0063,
P850 and up and exception 34 are the HQ-vehicle plan's.

Decision: `docs/adr/0062-radar-power-and-satellite-research.md`, **proposed** 2026-11-30. Michael's
decisions A and B (2026-11-30, relayed by the lead) are final; the ADR's seven questions are
details of how they look and play. Rows P841 onward start after P840 records his answers.

It builds on ADR 0025 §7 (the scope and the full map), ADR 0047 §3 and §8 (`Radar.gd`, the dark
face), ADR 0036 §10 and §11 (research items, the sweep), ADR 0044 and 0048 (lessons, Guide) and
ADR 0030 (the AI managers).

## Goal
1. **Radar (decision A).** The scope and the full map work only while the player owns a finished
   Signal Mast or Relay Post that is not blacked out, and is not on low power. Otherwise the scope
   keeps its place and shows a dark face with a sign for the reason; the full map cannot open.
2. **Satellite (decision B).** Survey Eye (Ironward) and Sunward (Facet) are research items on the
   engineering centre's Research tab that need a standing space centre. When the research is done
   the space centre charges, then the sweep works as today. The research is kept for the match.
3. The lessons still play, and Normal and Hard research and fire the satellite.

Hard rules kept:
- integer, deterministic sim; the radar rule is a pure function of hashed columns;
- Commands only (QUEUE and SUPERWEAPON; no new Command);
- every number in `data/*.tres` (cost, time, charge); no balance literal;
- 150 units at 60 fps: one pass per player per capture, nothing per tick, no per-frame allocation;
- `game/sim` never touches Node or rendering.

**ROADMAP:** Phase 4b. The lead rewords two open criteria in P840 (lines 80-84): "Satellite: ...
researched on the Research tab, needing a space centre" and "Engineering centre research: heavier
bombs, a tougher hull and the satellite per faction". No box is ticked by these rows.

**Scope guard** (to the lead's follow-up list, not these rows):
- P252's other parts (the AI's staging shift and raids on an enemy space centre);
- an AI handicap for the radar (ADR 0047 answer 4 A stands);
- a "build a radar" hint on the scope (question 5, B);
- a sound for the radar coming back.

## Today, in one table (citations in ADR 0062's Context)
| Topic | Today on `main` |
| --- | --- |
| Radar rule | `Radar.dark`: dark only when every complete radar is blacked out; no radar or low power never darkens (`game/sim/Radar.gd:3-9`) |
| Snapshot | `radar_dark`, `radar_dark_until` per player per capture, on the worker (`game/core/MatchSnapshot.gd:291-297`, `:662-671`) |
| Scope | dark face, nudge, full map folds (`game/ui/RadarScope.gd:12-16`, `:182-186`, `:200-227`); fixed 56 dp rect (`HudCorners.gd:27`, `:157`) |
| Full map | "never offline here" (`game/ui/RadarMap.gd:6-7`) |
| Space centre | charges from completion (`Strike.gd:10-16`, `:118-123`); sweep in `Strike.gd:171-180`, `Reveal.gd:39-60` |
| Research | queue-only types (`WorldLoad.gd:83-87`, `:271-301`); requires checked at QUEUE only (`Production.gd:116-142`); bit set by `Upgrades.finish` and never cleared (`Upgrades.gd:94-98`) |
| Upgrades | 4 items, 800 credits, 1 350 ticks (`data/upgrades/*.tres`) |
| AI research | `AiProduction._queue_research` (`:339-357`), floors Easy 0, Normal 400, Hard 250 |
| AI sweep | **none**: `AiStrikes` fires only `strike_type` (`AiStrikes.gd:101-104`, `:121`); P252 never merged |
| Lessons | Basics taps the scope in beat 4 with no radar and on low power (`basics.tres:40-49`, `tutorial_basics.tres:21-43`); Strikes fires the Skyrig (`strikes.tres:61-100`) |
| State | `STATE_FORMAT` 8 (`World.gd:80`); last exception on any branch: 32 |

## Affected modules
| Area | Files | Rows |
| --- | --- | --- |
| Radar rule | `game/sim/Radar.gd`, `game/core/MatchSnapshot.gd` | P841 |
| Dark faces | `game/ui/RadarScope.gd`, `AttackCues.gd`, `EconomyCard.gd`, `RadarMap.gd` (header comment), `assets/art/svg/icons/glyph_no_radar.svg` | P842, P844 |
| Basics | `data/scenarios/tutorial_basics.tres`, `data/tutorial/basics.tres`, `data/tutorial/text_en.tres` | P843, P842 |
| Satellite gate | `game/sim/defs/UpgradeDef.gd`, `Upgrades.gd`, `Strike.gd`, `WorldLoad.gd`, `game/sim/defs/ScenarioDef.gd` + a new `ResearchGrantDef.gd`, `PlayerView.gd`, `game/input/StrikeAim.gd` | P845 |
| Satellite data | `data/upgrades/survey_eye.tres`, `sunward.tres`, `data/factions/fossil.tres`, `renew.tres`, `data/scenarios/tutorial_strikes.tres`, `dev_sweep.tres`, `data/tutorial/strikes.tres`, `text_en.tres` | P846 |
| Card icons | `assets/art/iso/icons/item_survey_eye.svg`, `item_sunward.svg`, `assets/CREDITS.md` | P847 |
| AI | `game/ai/AiStrikes.gd`, `AiDifficultyDef.gd`, `data/ai/difficulty/{normal,hard}.tres` | P848 |
| Measurement | `tests/smoke/smoke_count.gd` | P849 |
| Texts | `docs/GDD.md`, `docs/HOW_TO_PLAY.md`, `data/help/how_to_play.tres`, ADR notes, `touch-ui-rules` | P840, P842, P846, P848 |

Never `native/`: no kernel reads the radar or the gate (COMMANDS and PRODUCTION are GDScript only).

## Command and data changes
- **No new Command, no new World column, no `STATE_FORMAT` change.**
- **Derived, not hashed (P841):** `Radar.state(world, player, stamp)` -> 0 ON, 1 NONE, 2
  LOW_POWER, 3 BLACKOUT; `Radar.required(world)` (any `type_radar` 1); `Radar.dark_until` as today.
  Snapshot `radar_state` (per player, sized once). P842 retires `radar_dark`.
- **Sim data (P845, P846):** `UpgradeDef.Stat.SATELLITE = 3`; `survey_eye` and `sunward` (cost
  1 500, `research_ticks` 900, `requires` and `applies_to` = the faction's space centre, value 100),
  appended last to each faction's `upgrades`.
- **Setup data (P845, P846):** `ScenarioDef.researched: Array[ResearchGrantDef]` (`player: int`,
  `upgrade: UpgradeDef`), empty by default; set in `tutorial_strikes.tres` and `dev_sweep.tres`.
- **AI data (P848):** `AiDifficultyDef.uses_sweep` (default 0; Normal 1, Hard 1, Easy 0).
- **Rules data:** none (the data gate needs no rule int, ADR 0062 §1).
- **View data:** none new; the face reuses `RadarScope`'s constants and theme tokens.
- Every `data/**` merge starts `balance.yml`.

## Test plan (what is proven headless)
- **Radar rule (P841),** `tests/sim/test_radar_dark.gd` extended:
  - NONE for no radar, a site, a cancelled site, a sold mast, an enemy's mast only;
  - LOW_POWER at `used > made`, not at `used == made`;
  - BLACKOUT with every complete radar offline; ON with one online; the second radar finished
    during a blackout gives ON;
  - blacked out and low: LOW_POWER with `dark_until` above the stamp;
  - a World with no `type_radar` 1 (the frozen arena's data, a hand-built world) is ON;
  - the capture writes `radar_state` in place after the first capture (no resize), on a
    `WORKER` and a `SYNC` runner alike;
  - no state or `defs_hash` change (`test_world_hash.gd`, perf goldens untouched).
- **Dark faces (P842),** `tests/ui/test_radar_scope_dark.gd` extended, `ScreenSizes.ALL`, upright and
  sideways:
  - each reason shows its sign texture; the ring only while `radar_dark_until` is above the tick;
  - the scope's rect equals `HudCorners.place`'s in every case (nothing moves);
  - a tap nudges and opens nothing; an open full map folds and its hold is cancelled; a pinned map
    keeps `pinned`;
  - `test_attack_cues_strike.gd`: toast alone while off for any reason;
  - the economy card's tallest case with the third line fits the shortest screen;
  - no allocation per frame (the existing scan pattern); the full Basics run in
    `tests/e2e/test_tutorial_run.gd` and the coverage suite stay green.
- **Basics (P843):** `test_tutorial_run.gd` plays Basics with the mast and the moved beat;
  `test_coach_mark_lead_in_states_basics.gd` and `test_lesson_data.gd`; the radar works at the
  `radar` beat (a headless check on the scenario: `Radar.state` ON after the power plant).
- **Satellite gate (P845),** `tests/sim/test_satellite_research.gd` (new, fixture defs):
  - a SUPERWEAPON on a locked REVEAL row is dropped, the same one is taken after the research;
  - `finish` restarts the charge of every complete REVEAL row of the listed types (a spare too),
    never a site's; a space centre finished after the research charges from its completion;
  - the bit stays after the space centre is destroyed; a rebuilt one charges and fires;
  - the space centre lost mid-research: the research completes; the engineering centre lost: it
    waits; QUEUE refused without a complete space centre;
  - a World without a SATELLITE upgrade is never locked (today's sweep suites stay green unchanged);
  - `Upgrades.rebuild` leaves the mod tables at 100 for SATELLITE;
  - `ScenarioDef.researched` sets the bit and starts no charge;
  - two runs give one hash; `PlayerView.upgrade_stat` equals the World's;
  - `tests/input/test_strike_aim_reveal.gd`: a locked space centre binds no button.
  - Data rule in `tests/sim/test_defs_tech.gd`: a SATELLITE upgrade lists only REVEAL types of its
    faction, `requires` is one of them, at most one per faction.
- **Satellite on (P846):** the faction lists; `tests/ui/test_build_sidebar_research.gd` with three
  cards and the space-centre band; `test_replay_sweep.gd` on `dev_sweep.tres` with its grant; the
  Strikes lesson in `test_tutorial_run.gd`; coverage of `superweapon-satellite-research`.
- **AI (P848),** `tests/ai/test_ai_sweep.gd` (new): Normal researches the satellite once it owns a
  complete space centre and an engineering centre; fires once unlocked and charged; never before
  the research, on low power, while its sweep stands, or twice; Easy never; one SUPERWEAPON per
  think; `perf_ai` frozen files unchanged (`uses_sweep` 0).
- **Not headless:** the faces' look (Michael, P842); the icons (Michael, P847); balance: GitHub
  Actions only (P849). No session runs timing or balance runs.

## Exception 33 (this plan, ADR 0062 §9)
A closed list per row; the PR names every pin it moves and why. Exceptions 3 and 10 do not apply:
no arena pin and no layout moves. If a frozen-arena pin (`data/dev/perf_gate.tres` goldens,
`tests/sim/test_frozen_defs_data.gd`, `tests/sim/test_base_arena_run.gd`) moves, the row stops and
asks.
- **(a) P843:** `GOLDEN_TICKS`, `GOLDEN_HASH`, `GOLDEN_TICKS_PORTRAIT`, `GOLDEN_HASH_PORTRAIT` and
  `GOLDEN_COMMAND_WORDS` in `tests/ui/tutorial/test_guide_view_only.gd:47-51`; the
  `tutorial_basics.tres` entries of `REST` and `ROWS` in `tests/sim/test_relief_flat_maps.gd:29`
  and `:40` (ROWS came with P791; both recomputed on the parent commit plus the mast, as that
  suite's header asks); the beat indices in
  `tests/ui/tutorial/test_coach_mark_lead_in_states_basics.gd`, if it pins them.
- **(b) P846:** the faction upgrade lists in `tests/sim/test_defs_tech.gd:167`; card counts in
  `tests/ui/test_build_sidebar_research.gd`; the research keys in
  `tests/smoke/test_air_tech_report.gd` if they pin a list; the printed smoke hashes (in the PR
  body); the AI baselines, re-run in Actions.
- **(c) P848:** the printed smoke hashes; AI suites whose Normal or Hard runs now fire a sweep
  (listed in the PR); the AI baselines, re-run in Actions.
- **Order:** P846 and P848 both move smoke trajectories; P848 re-pins on top of P846.

## Rows
Production lines exclude tests, fixtures, data and art (CLAUDE.md). Mutation testing only for the
rows that touch `game/sim/` (P841, P845), at most about 10 chosen mutants. Code PRs get 2 review
lenses, docs PRs 1.

**Gate: Michael** means screenshots or the phone preview before merge, both orientations, on the
smallest and a mid phone profile.

| Id | Row | Owner | Depends | ~Lines | Tests / mutants / acceptance |
| --- | --- | --- | --- | --- | --- |
| P840 | **ADR 0062 accepted:** Michael's answers recorded; dated notes in ADR 0023 §8 and §13, 0025 §7, §16 and question 5, 0036 §10 and §11, 0047 §3; GDD edits (ADR 0062 §12); the lead's ROADMAP rewording; dated notes in the air plan (P252's first clause moves to P848) and the missions plan (mission maps that use radar marks give a radar building); `touch-ui-rules` text below if question 6 is yes | architect + lead | Michael's answers | 0 | 1 docs lens |
| P841 | **Radar rule in the sim:** `Radar.state`, `Radar.required`, one pass per player; `MatchSnapshot.radar_state` captured beside today's `radar_dark` (no reader yet, no behaviour change) | gameplay-dev | P840 | ~80 | `test_radar_dark.gd` cases above; no golden moves; ~8 mutants (reason order, `<=` on `offline_until`, the `is_low` test dropped, `build_left` test, the data gate inverted, the owner filter, the in-place write) |
| P842 | **The dark faces live:** `RadarScope` and `AttackCues` read `radar_state`, three signs and the ring by `radar_dark_until`; `radar_dark` removed; `EconomyCard` third line; `RadarMap` header; Basics `low-power` and `radar` texts and `covers` (`camera-radar-offline` added); HOW_TO_PLAY `camera-radar`, `camera-radar-offline` (new), `camera-hold-full-map`, `superweapon-blackout-radar`, `the-screen-in-battle-low-power`, `the-screen-in-battle-economy-card`, with help text; UI suites that open the full map on a real skirmish get a Signal Mast in their fixture | touch-ux-dev | P841, P843, P844 | ~160 | P842 cases above; tutorial run and coverage green; allocation scan; **Gate: Michael** (the three faces, the folded map, the card) |
| P843 | **Basics for the radar rule:** a complete Signal Mast for player 1 in `tutorial_basics.tres` (a free tile near the HQ, every anchor and target tile still valid); the `radar` beat moved after `close`; `camera-hold-full-map` moved from `across` to `radar`; `across` text without the full-map sentence. Plays the same under today's rule, so it merges first | touch-ux-dev | P840 | ~0 + data | `test_tutorial_run.gd`, lead-in states, lesson data; re-pins under exception 33 (a); lead (phone preview: Basics to the end) |
| P844 | **`glyph_no_radar.svg`:** a grey mast outline in the icon set's line style, 28 dp, hand-drawn SVG; CREDITS row (own art, ADR 0046) | art-director | P840 | ~0 + art | icon asset and licence suites; look seen with P842's gate |
| P845 | **Satellite gate in the sim (dormant):** `Stat.SATELLITE`; the array-based lock rule in `Upgrades` with a World wrapper; `Strike.apply_superweapon` drops a locked REVEAL row; `Upgrades.finish` restarts the listed rows' charge; `rebuild` ignores the stat; `ScenarioDef.researched` + `ResearchGrantDef` in `WorldLoad`; `PlayerView.upgrade_stat`; `StrikeAim` skips locked rows; the data rule | gameplay-dev | P840 | ~200 | `test_satellite_research.gd` (new), `test_strike_aim_reveal.gd` case, `test_defs_tech.gd` rule; no golden moves (no data uses the stat); ~10 mutants (lock inverted, any-vs-all bits, restart skipped, site restarted, restart of another player's row, grant restarting a charge, `rebuild` applying SATELLITE, `StrikeAim` binding a locked row) |
| P846 | **Satellite on:** `survey_eye.tres` and `sunward.tres` (1 500, 900 ticks), appended to both factions; grants in `tutorial_strikes.tres` and `dev_sweep.tres`; Strikes `sat` text and `covers`; HOW_TO_PLAY `superweapon-satellite-research` (new), `superweapon-own-satellite`, `build-menu-research`, with help text | gameplay-dev | P845, P847 | ~10 + data | P846 cases above; re-pins under exception 33 (b); AI baselines in Actions; lead (phone preview: research, charge, sweep; the Strikes lesson) |
| P847 | **Research card icons** `item_survey_eye.svg` and `item_sunward.svg` in each faction's item-card style, from the space centres' look; CREDITS rows | art-director | P840 | ~0 + art | icon and credits suites; **Gate: Michael** (the Research tab, both orientations) |
| P848 | **The AI fires the sweep:** `AiStrikes` sweep branch (lowest own REVEAL row, complete, unlocked, charged, online, own sweep off, not low power; one SUPERWEAPON per think), `uses_sweep` (Normal, Hard 1); HOW_TO_PLAY `superweapon-computer-satellite` (new) with help text | ai-dev | P846 | ~90 | `test_ai_sweep.gd` (new); `perf_ai` unchanged; AI-vs-AI in CI only; re-pins under exception 33 (c) |
| P849 | **Measurement:** `first_reveal_tick` per player beside `reveals` and `research` in the smoke report (`smoke_count.gd`); a cross set on the three maps in Actions; a short report to Michael on when the first sweep comes and how often, against today's baseline; a data change only with his yes | qa-engineer | P848 | ~30 | report schema test extended; CI report; lead |

All rows are under about 400 production lines (sum ~570). Split seam if P845 grows: the gate and
the charge restart (sim) versus `ScenarioDef.researched`, `PlayerView` and `StrikeAim`.

## Order and lanes
- **Lane R (radar):** P841 and P843 and P844 in parallel after P840, then P842.
- **Lane S (satellite):** P845 and P847 in parallel after P840, then P846, then P848, then P849.
- **Interactions (verify the combined tree once before merging):**
  - P842 and P846 both edit `docs/HOW_TO_PLAY.md`, `data/help/how_to_play.tres` and
    `data/tutorial/text_en.tres` (different rows and keys);
  - P843 and P846 both edit lesson data (Basics and Strikes; different files but one coverage
    suite);
  - P846 and P848 both move smoke trajectories (exception 33's order).
- **Critical paths:** radar P840 -> P841 -> P842; satellite P840 -> P845 -> P846 -> P848.

## Landscape, portrait, safe areas
- The scope keeps `HudCorners.place`'s 56 dp rect in both orientations; the face is drawn in that
  rect, so a turn moves nothing and nothing else is placed from a changed rect.
- No new control. The disc stays the target (56 dp, above 48 dp); the sign is not a target.
- The economy card's third line is checked on the shortest landscape and the narrowest portrait
  profile (P842).
- The Research tab gains one card per faction; the drawer's grid already scrolls (ADR 0025 §5).

## Budget
- Sim: one pass over `building_rows` per player per capture (was two); the gate on SUPERWEAPON
  only; the charge restart once per player per match. No allocation.
- View: three preloaded textures; no draw call added at rest; redraw on a reason or ring step only.
- AI: one pass over the own building list per think while `uses_sweep` is 1.

## Risks
- **Early game without a map.** Every match starts dark until the mast stands (~1 400 + 800
  credits of buildings in). Players may find navigation harder; the Basics lesson and the HOW_TO_PLAY
  rows teach it. Michael's phone test is the check.
- **UI suites on real skirmish data** that open the full map go red at P842 until their fixture
  owns a mast; P842 finds and fixes them in the same PR (test lines only).
- **Satellite later and dearer** (4:00 from the space centre, 3 500 credits in all): it may rarely
  fire in a median match. P849 measures; the values are data.
- **Smoke and baseline churn:** P846 and P848 each move them.
- **Saves and replays across the update** are refused by `defs_hash` (as after any data change).
- **Legal resemblance** (ADR 0062 §13): the rule matches C&C's; the look stays our own; Phase 7
  checks it again.
- **Pitfalls:**
  - `Radar.gd`'s and `RadarMap.gd`'s headers state the old rule; P841 and P842 rewrite them;
  - a REVEAL test rig built from a scenario that lists factions is locked after P846 unless it
    grants the satellite (`dev_sweep.tres` is one; the hand-built rigs are not);
  - every `data/**` merge starts `balance.yml`.

## Still open
- Michael's seven answers (ADR 0062, Questions). Rows P842, P845 and P846 follow answers 1, 2 and
  3; if he picks B for any of them, P840 rewrites that row before it starts.

## Proposed `touch-ui-rules` text (question 6; P840 applies it only with Michael's yes)
Replaces `.claude/skills/touch-ui-rules/SKILL.md:234-235`:

> - The full map closes after `radar_close_ms` without a touch unless pinned. The scope and the
>   full map work only while the player owns a finished radar building (Signal Mast, Relay Post)
>   that is not switched off, and is not on low power (ADR 0062). Otherwise the scope keeps its
>   place and size and shows a dark face with a sign for the reason (no radar building, low power,
>   switched off; a draining ring while a blackout has an end); a tap nudges it and opens nothing,
>   and an open full map folds (its pin stays). Never hide the scope or move a corner part for it.
