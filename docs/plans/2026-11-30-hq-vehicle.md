# Plan: the HQ vehicle and extra Headquarters

Date: 2026-11-30. Author: architect, row P850, on branch `claude/plan-hq-vehicle` (base `main` at
d44c07ca). Decision: `docs/adr/0063-hq-vehicle-extra-headquarters.md`, **accepted 2026-11-30**
(Michael's answers recorded in the ADR; row P851).

Rows P850-P868, assigned by the lead (2026-11-30): P823 is the exit plan's last, and P830-P849 are
the oil pumpjack's and the radar and satellite plan's (with ADR 0062). Exception 34 is claimed here
(30 is the last on `main`; 31 and 32 are the exit plan's; 33 is the radar plan's).

Michael's decision (2026-11-30, relayed by the lead): "A vehicle that builds a new Headquarters
elsewhere. It is built at the vehicle factory, drives out, and deploys into an extra HQ: Ironward's
Rigworks or Facet's Grid Hub, 3x3. More than one HQ is allowed, and each new one extends the build
reach."

## Goal
1. One HQ vehicle per side, built at the vehicle factory once the radar stands.
2. DEPLOY: pick a spot with a ghost (red/green), the vehicle drives there, sets up for a few
   seconds and becomes an extra Rigworks or Grid Hub, with no build-reach limit.
3. Extra Headquarters extend the build reach, make power and keep structures coming.
4. A living HQ vehicle keeps its player in the match.
5. The computer opponent copes with it and, on Normal and Hard, rebuilds a lost HQ.

Hard rules kept: integer 15 Hz sim, Commands only, numbers in `data/*.tres`, 150 units at 60 fps
(no kernel change, no new draw call, no per-tick allocation).

**ROADMAP:** the lead adds one Phase 5 row in P851: "HQ vehicle and extra Headquarters (ADR 0063):
build, deploy anywhere free, more than one HQ, a living HQ vehicle keeps you in the match, the AI
copes and rebuilds; Michael's name and look checks".

**Scope guard** (to the lead's follow-up list, not these rows): undeploy (an HQ back into a
vehicle); AI forward bases (question 6 C); a fold-out sound; HQ vehicles in missions or lessons;
a second structures queue per HQ; choosing which HQ is primary (ADR 0018 §5's lowest id stays, so a
blacked-out first HQ still stalls the queue while a second one stands).

## Today, in one table (citations in ADR 0063's Context)
| Topic | Today on `main` |
| --- | --- |
| HQ data | `data/units/headquarters.tres`, `renew_hq.tres`: 3x3, 2,000 hp, no cost, no tab |
| Build reach | any own building within `build_reach_tiles` 4 (`Placement._reach_and_cap`) |
| Placement | OUTSIDE, GROUND, OCCUPIED, TOO_FAR, CAP (`game/sim/Placement.gd`); P795 (exit plan) adds exit and dock tiles |
| Defeat | no complete producer building (`game/sim/Outcome.gd:41-58`, `_owns_producer`) |
| Order modes | `carry_mode` 1 UNLOAD, 2 LAYING, 3 SWEEPING; `Carry.release` zeroes it |
| Marks | `build_left` -1, -2, -3 on `main`; -4, -5 in ADR 0056 |
| Commands | 1-18, 20; 19 reserved for PATROL (ADR 0037 §2); generic encoding, `Replay.FORMAT` 4 |
| Formats | `STATE_FORMAT` 8; P701 takes 9, P791 the next |
| Events | 1-8; 9 is ADR 0056's `ITEM` |
| Ghost and bar | `PlacementController.gd`, `GhostLayer.gd`, `GhostControls.gd`, `CommandBar.gd` (`ORDERS`), `CarryAim.gd` |
| AI targets | `AiIntel` offers every seen or remembered producer; `AiSearch` walks unexplored sectors only |
| Atlas | about 48 sorted-page rows left with the relief band; P742 frees about 344 |

On acceptance (2026-11-30, at d9a3db132): P795, P791 (`STATE_FORMAT` 9), P701a (10) and P792 have
merged since d44c07ca, so P852 takes `STATE_FORMAT` 11 and P853 and P854 add the exit checks
themselves (ADR 0063's Context). The table above stays as it was read.

## Affected modules
| Area | Files | Rows |
| --- | --- | --- |
| State and tables | `game/sim/World.gd` (`STATE_FORMAT`, `Event`), `WorldShape.gd` (`ROW_ARRAYS`, `TYPE_ARRAYS`), `WorldRows.gd`, `WorldLoad.gd`, `defs/UnitDef.gd`, `Command.gd` (type 21), `game/core/MatchSnapshot.gd` (COPIED), `PlayerView.gd`, `native/sim_kernels/sanitizer/dump.h` (`KNOWN_FORMATS`) | P852 |
| Placement | `game/sim/Placement.gd`, `PlacementInput.gd`, `PlayerView.gd` (`deploy_placement`) | P853 |
| Deploy | new `game/sim/Deploy.gd`; `Sim.gd` (`_apply` branch, `_own_rows` skip, REMOVE call), `Buildings.gd` (`block`, `unblock_dead`), `Carry.gd` (`release`), `Production.gd` (`apply_queue`), `Removal.gd`, `Outcome.gd` (`count_losses`) | P854, P855 |
| Victory | `game/sim/Outcome.gd`; `game/input/BuildingOrders.gd` (the last-producer question); the pause card's goal text | P856 |
| Data | `data/units/fossil_hq_vehicle.tres`, `renew_hq_vehicle.tres`, `data/factions/fossil.tres`, `renew.tres` (roster ends) | P859 |
| Command bar | `game/ui/CommandBar.gd`, `assets/art/svg/icons/glyph_deploy.svg` | P860 |
| Deploy aim | new `game/input/DeployAim.gd`; `PlayerController.gd`, `GhostLayer.gd`, `GhostControls.gd`, `HudState.gd` (exclusion) | P861 |
| Feedback | `game/view/` target marker, `game/ui/` toast, `SelectionModel.gd` (handover), `data/input_settings.tres` (`deploy_refused_ms`) | P862 |
| Fold-out | new `game/view/DeployView.gd`; `UnitLayer.gd`, `BuildingLayer.gd`; `data/life_settings.tres` | P863 |
| Art | `assets/art/models/{fossil,renew}/*_hq_vehicle*.tres`, `tools/artgen/` sheets, `assets/art/STYLE.md` | P857, P858, P864 |
| AI | `game/ai/AiIntel.gd`, `AiSearch.gd`, `AiMemory.gd`, `AiEconomy.gd`, `AiProduction.gd`, `data/ai/*` | P866, P867 |
| Texts | `docs/GDD.md`, `docs/HOW_TO_PLAY.md`, `data/help/how_to_play.tres` | P851, rows as listed |

## Command and data changes
- **Command 21 `DEPLOY`:** `unit_ids` [the vehicle], `target_x`/`target_y` a point in the
  footprint's top-left tile, empty payload (ADR 0063 §2).
- **Row column `deploy_cell`** (hashed, compacted, snapshot COPIED). `carry_mode` 4 = DEPLOYING;
  `ready_tick` is the set-up's end; `build_left` -6 = DEPLOYED (DIED flag 6).
- **Type tables** `type_deploys_to`, `type_deploy_ticks`, `type_owned_max` from new `UnitDef`
  fields `deploys_to`, `deploy_ticks`, `owned_max`.
- **Events** 10 `DEPLOYED`, 11 `DEPLOY_REFUSED` (the next free kinds at merge).
- **Sim data (P859):** the two units, values in ADR 0063 §1 (Michael's question 7).
- **View data:** `deploy_refused_ms` 2000 (`data/input_settings.tres`, P862); `deploy_brace_percent`
  40 and `deploy_rise_steps` 6 (`data/life_settings.tres`, P863). Not in `defs_hash`, but any
  `data/**` merge starts `balance.yml`.
- **AI data (P867):** a rebuild switch per difficulty (`AiDifficultyDef`), off on Easy.

## Test plan (what is proven headless)
- **State (P852):** `deploy_cell` in `ROW_ARRAYS` and the hash, default 0, compacted, copied; the
  three type tables loaded from `UnitDef` and in `defs_hash`; `STATE_FORMAT` and `KNOWN_FORMATS`;
  type 21 dropped as unknown until P854; a DEPLOYED row counts no loss.
- **Placement (P853):** with `deployer_row`: no TOO_FAR anywhere on the map; the deployer's disc
  ignored, another own unit still OCCUPIED; GROUND over a reserved footprint; CAP; P795's tiles
  (after P795). `known_reason`: an unseen enemy unit or building does not block, a seen one and a
  last-seen record do; `PlayerView.deploy_placement` equals it; an enemy's target cell is hidden
  while it drives and shown once its set-up starts.
- **DEPLOY and set-up (P854):** every validation case (two ids, an enemy's row, a non-deployer, a
  set-up row, outside the map, a payload, a defeated player, after the end); the MOVE, the mode and
  the cell; a later MOVE cancels; arrival inside vs NOT_THERE; each refusal reason and its event;
  the reservation (cost 0 for every ground class, `map_version` + 1, flow invalidated, mines
  cleared, ATTACK goals re-picked); orders naming a set-up row skip it; death in set-up restores
  the terrain's costs exactly; two vehicles on one spot in one tick: the lower row wins.
- **Swap (P855):** at exactly `ready_tick`: the vehicle gone with DIED flag 6 and no loss; the HQ
  complete at the footprint with `ceil(2000 x hp / max)` hp (full, half, 1 hp); `had_producer`;
  `DEPLOYED`; no `stat_built` double count; the HQ makes power and builds structures in that tick;
  a vehicle killed in the same tick's FIRE does not deploy; `owned_max` refuses a second QUEUE
  (queued and alive both count); two runs give one hash; a seat-swap pair mirrors.
- **Victory (P856):** a player with only a driving, a setting-up or an exiting vehicle is not
  defeated; its death defeats in the same step; a queued one does not save; a site does not; draw
  and surrender unchanged; the Sell question does not show while a vehicle lives.
- **UI (P860-P862):** DEPLOY shows for a selection holding a deployer, hides in set-up, at least
  56 x 48 dp, wraps like the other orders, at all six sizes of `ScreenSizes.ALL`; the aim begins on
  the vehicle's tile; drag, tap and grab rules; edge pan; the check mark sends exactly one DEPLOY
  with the origin's point and ends the aim; X and a second DEPLOY tap send nothing; exclusion with
  placement, the strike aim and the order aims; a turn keeps the tile; a hold sends nothing; the
  marker is own only; the refusal shows for `deploy_refused_ms`; the selection hands over.
- **Fold-out (P863):** brace frame and rise step from the set-up progress (own and a seen enemy),
  full height at the swap, nothing drawn for flag 6, reduced effects, a pause freezes it, no
  allocation per frame (the `test_effects_layer_frames.gd` scan pattern).
- **Art (P857, P858, P864):** 16 directions, team share by the key band, readability and role-pair
  silhouette checks (`test_unit_models.gd`), the same-scene audit, `TODAY_*` atlas pins under 3584.
- **AI (P866, P867):** scripted worlds: an enemy with only a vehicle is attacked when seen and
  searched for when not (the last seen point first); a second enemy HQ is a target; the rebuild
  queues and deploys on a fitting slot; mirrored seats choose mirrored slots. AI-vs-AI in GitHub
  Actions only.
- **Not headless:** the looks and names (Michael's gates); phone frame time (the phone card);
  balance (Actions only, P868). No session runs balance or timing runs.

## Exceptions for re-pins
- **Exception 10** (Phase 2 plan): P852's layout change re-pins `golden_hex` in
  `data/dev/perf_gate.tres`, `TICK_0_SEED_1` in `tests/sim/test_world_hash.gd`, the `STATE_FORMAT`
  pins and `KNOWN_FORMATS` in `native/sim_kernels/sanitizer/dump.h`.
- **Exception 34 (this plan, ADR 0063 §12).** Each re-pin lists its pins in the PR body:
  - P852: every other state-hash pin (`bases_golden_hex`, `air_golden_hex`, `GOLDEN_HASH` and
    `GOLDEN_TICKS` in `tests/ui/tutorial/test_guide_view_only.gd`, the smoke-run pins, the replay and
    resume fixtures that pin a hash);
  - P859: the pins of every scenario that loads `data/factions/*.tres` (`defs_hash`, type indices);
    the frozen arenas in `data/dev/arena/` do not move; if one does, the row stops and asks;
  - P867: AI-vs-AI trajectories and the balance baseline (re-run in Actions only).
- **Order of merges.** P701 and P791 also bump `STATE_FORMAT` and re-pin. Whichever of P701, P791
  and P852 merges later takes the next format and re-pins on top, with the combined tree verified
  once.

## Rows
Production lines exclude tests, fixtures and art (CLAUDE.md). Every `game/sim/` row gets mutation
testing (at most about 10 chosen mutants); P852 touches `native/` (one line in `dump.h`), so the
`rts-sim-conventions` "Native kernels" checklist and clang-format apply.

**Gate: Michael** means screenshots or the phone preview before merge: upright and sideways; zoom
0.75, 1.0 and 2.0; own and enemy colour; `reduced` on and off. **Gate: names** means Michael's pick
(answer 1: Spudder and Hubcar) is in the row. "lead" is a preview check with no look change.

| Id | Owner | Depends | What | Test plan | ~Prod lines | Gate |
| --- | --- | --- | --- | --- | --- | --- |
| P850 | architect | - | This plan and ADR 0063 (done 2026-11-30) | 1 docs lens | docs | Michael answered the questions (2026-11-30) |
| P851 | architect + lead | P850, Michael's answers | **Accept ADR 0063** (done 2026-11-30, this revision): answers recorded, names screened from knowledge; dated notes in ADR 0023 (§8 row, §13 rows, decisions row 15), 0007 §1 and §5, 0012 §3, 0017 §2, 0018 §7, 0037 §2 (Command 21), 0060 (P795 covers deploys); GDD edits (below); the lead's ROADMAP row and `svg-art-style` edit (below, separate last commit) | 1 docs lens | docs | - |
| P852 | gameplay-dev | P851 | **Declare everything:** `deploy_cell` column, the three `UnitDef` fields and type tables, `WorldLoad`, snapshot COPIED, `PlayerView` accessors (own target; seen enemy only in set-up), `Command.Type.DEPLOY` 21 with no branch, `Event` 10 and 11, `Deploy.DEPLOYING`/`DEPLOYED`, DIED flag 6 and the `count_losses` skip, `STATE_FORMAT`, `KNOWN_FORMATS` | `tests/sim/test_deploy_state.gd` (new); re-pins under exceptions 10 and 34, listed; ~5 mutants | ~170 | - |
| P853 | gameplay-dev | P852; P795 (whichever merges second adds the exit/dock test to `known_reason`) | **Placement for a deploy:** `deployer_row` (no reach, own disc ignored); `Placement.known_reason`; `PlayerView.deploy_placement` | `tests/sim/test_placement_deploy.gd` (new); `PlayerView` agreement; no golden moves; ~8 mutants | ~180 | - |
| P854 | gameplay-dev | P853 | **DEPLOY and set-up:** `Command.deploy`, the `_apply` branch, `Deploy.run` (arrival, checks, set-up, `Buildings.block`, refusal and its event), `_own_rows` skips a set-up row, `Carry.release` clears `deploy_cell`, `unblock_dead` restores a dead set-up row; the `exit_left` check if P791 is in | `tests/sim/test_deploy.gd` (new), replay round trip of type 21; no golden moves; ~10 mutants | ~260 | - |
| P855 | gameplay-dev | P854 | **The swap and the limit:** `Deploy.finish` in REMOVE (mark, HQ append, hp share, `DEPLOYED`), `Deploy.queue_refused` for `owned_max` in `apply_queue` | `tests/sim/test_deploy_swap.gd` (new); determinism (two runs), seat-swap pair; no golden moves; ~8 mutants | ~140 | - |
| P856 | gameplay-dev | P852 | **Victory:** `Outcome` keeps a player with a living deployer; the last-producer Sell question counts deployers; the pause card's goal words; HOW_TO_PLAY `winning-destroy`, `buildings-sell-last` and `pause-menu` texts updated (ids unchanged) | `tests/sim/test_outcome_deployer.gd` (new, fixture types); `tests/input/` Sell-question case; ~5 mutants | ~70 | - |
| P857 | art-director | P851 | **Ironward HQ vehicle** (artgen model, detail L2, 16 directions, item card, the §9 form, STYLE.md row, `units-look` text) | `test_unit_models.gd` gates, same-scene audit, `TODAY_*` pins; atlas measured first (P742 if no room) | ~0 + art | **Gate: Michael** |
| P858 | art-director | P851 | **Facet HQ vehicle** (as P857) | as P857 | ~0 + art | **Gate: Michael** |
| P859 | gameplay-dev | P855, P856, P857, P858 | **Turned on:** `fossil_hq_vehicle.tres` and `renew_hq_vehicle.tres` (ADR 0063 §1, Michael's numbers and names), appended to the rosters' ends; HOW_TO_PLAY `units-hq-vehicle` and `buildings-extra-hq`; help rows | name and data tests, `test_display_name_fit.gd`; re-pins under exception 34, listed; ~2 mutants (`owned_max` 0, `deploys_to` null) | ~20 + data | **Gate: names**; lead |
| P860 | touch-ux-dev | P852 | **DEPLOY on the command bar:** `ORDERS` entry, `glyph_deploy` (hand SVG), shown and hidden by the snapshot, the set-up progress ring on the chip | `tests/ui/test_command_bar_deploy.gd` (new) at `ScreenSizes.ALL`; fixture types | ~120 | lead |
| P861 | touch-ux-dev | P853, P860 | **The deploy aim:** `DeployAim` (the ghost rules of placement, from the vehicle's tile), tint from `deploy_placement`, `GhostControls`, exclusion, one DEPLOY; HOW_TO_PLAY `orders-deploy` | `tests/input/test_deploy_aim.gd` (new) both orientations | ~280 | lead |
| P862 | touch-ux-dev | P855, P861 | **After the order:** the own target marker and set-up progress, the refusal (red marker, glyph, toast), the selection handover; `deploy_refused_ms`; HOW_TO_PLAY `orders-deploy-refused` | `tests/view/test_deploy_marker.gd`, `tests/ui/` toast case (new) | ~180 | lead |
| P863 | touch-ux-dev | P855 | **The fold-out in the view (answer 4 A):** `DeployView` (turn to the deploy heading, brace frames, rise steps behind the collapse dust, flag 6 draws nothing, reduced effects); fixture frames | `tests/view/test_deploy_view.gd` (new); allocation scan | ~200 | lead |
| P864 | art-director | P857, P858, P863 | **Brace frames,** 3 per side in the deploy heading; the rise checked on both HQs | frame pins, team share, `TODAY_*` | ~0 + art | **Gate: Michael** (both sides deploying on the phone preview) |
| P865 | art-director (+ touch-ux-dev ~40) | P864, P742; question 4 B only | *Conditional, not run (answer 4 A); only if Michael asks for B later:* **full fold-out,** 6 frames per side (Ironward baked with the Rigworks per ADR 0053 once its PNG path ships, Facet SVG) | manifest and recolour crops (Ironward), atlas pins | ~40 + art | **Gate: Michael** |
| P866 | ai-dev | P856 (fixtures); merges after P859 | **AI copes:** `AiIntel` offers seen enemy deployers (first with no producer known), `AiMemory` keeps the last seen vehicle (id, tile), `AiSearch` goes there and then re-sweeps explored sectors; a second enemy HQ is a target (pinned) | `tests/ai/test_ai_last_stand.gd` (new), mirrored seats | ~150 | - |
| P867 | ai-dev | P866, P859, P853 | **AI rebuild (answer 6 A):** Normal and Hard queue one vehicle with no HQ left but a factory and the radar, and DEPLOY at the old anchor or the first slot `known_reason` accepts; `AiDifficultyDef` switch; HOW_TO_PLAY `the-computer-opponent-rebuild` | `tests/ai/test_ai_rebuild.gd` (new); re-pins under exception 34; AI-vs-AI in Actions | ~200 | - |
| P868 | qa-engineer | P867, P862, P863 | **Proof:** cross and mirror sets in Actions against the baseline (outcomes, match length, matches that reach the tick cap no more than before), a headless scripted match (build the vehicle, drive, deploy, place a Turbine Hall next to the new HQ out of the old reach); ROADMAP box | CI report; the scripted match in `tests/sim/` | ~60 | lead |

All rows are under about 400 production lines. Split seams if a row grows: P854 into the Command
plus arrival versus the reservation; P861 into the ghost versus the controls and exclusion.

## Order and lanes
- **Lane S (sim, gameplay-dev):** P852 → P853 → P854 → P855 → P859; P856 beside P853 (after P852).
- **Lane U (input and UI, touch-ux-dev):** P860 after P852; P861 after P853 and P860; P862 after
  P855 and P861.
- **Lane V (view and art):** P857 and P858 from P851 (atlas measured first); P863 after P855; P864
  after P863 and the models; P865 only if Michael asks for 4 B later (answer 4 A).
- **Lane A (AI, ai-dev):** P866 on fixtures after P856, merged after P859; P867 after P866.
- **Proof:** P868 last.
- **Interactions** (combined tree verified once before the second merge):
  - P852 with P701 and P791 (the format number, re-pins);
  - P853 with P795 (`Placement.gd`);
  - P854 with P791/P792 (`exit_left`, `Sim._own_rows`) and ADR 0056's P701 (`_apply` drops locked
    ids in the same helper);
  - P861 with any `PlacementController` or `GhostControls` row;
  - P857, P858 and P864 with every art row that moves `TODAY_*`.
- **Critical path:** P850 → P851 → P852 → P853 → P854 → P855 → P859 → P867 → P868 (nine), the art
  rows P857/P858 beside it and needed by P859.

## HOW_TO_PLAY rows (ids by the file's rule; each ships with its row)
| Id | Row | Action | Result (gist) |
| --- | --- | --- | --- |
| `units-hq-vehicle` | P859 | Build the Spudder or Hubcar (Vehicles tab; needs your radar) | An unarmed, slow vehicle that becomes an extra Headquarters; one at a time; while it lives you have not lost |
| `buildings-extra-hq` | P859 | Own more than one Headquarters | Each lets you build within `build_reach_tiles` of it, makes power and keeps the Structures tab working when another falls; there is still one structures queue |
| `orders-deploy` | P861 | Select the HQ vehicle, tap DEPLOY, move the ghost, tap the check mark | The ghost starts on the vehicle (green fits, red with a sign says why); the vehicle drives there, braces and unfolds (`deploy_ticks`), taking no orders meanwhile, and becomes a Headquarters with the vehicle's share of health. X or a new order before it braces cancels it |
| `orders-deploy-refused` | P862 | The spot turns out blocked when the vehicle arrives | The marker turns red with a sign and "Can't deploy here"; the vehicle stops there; pick another spot |
| `the-computer-opponent-rebuild` | P867 | Destroy the computer's Headquarters | On Normal and Hard it builds its own HQ vehicle, if it still has a vehicle factory and a radar, and sets up a new Headquarters |

Updated (ids unchanged) in P856: `winning-destroy` (and every HQ vehicle), `buildings-sell-last`
(no question while you own an HQ vehicle), `pause-menu` (the goal words). Updated in P857/P858:
`units-look` (the two vehicles in the lists). No row is retired. Teach: none of them is marked
(the How to play screen covers them; the button shows on the bar).

## GDD edits (P851, on acceptance)
- **Match setup:** "Victory: the enemy has no Headquarters, no production building and no HQ
  vehicle left."
- **Units table:** a row "HQ vehicle | Spudder | Hubcar | 2 500 | 1 500 | 0.7 | - | - | Everything",
  and in the Facet paragraph "Hubcar 1.0 tiles/s and 1 100 HP"; "Needs the radar; one at a time"
  (per answers 1, 2 and 7).
- **Buildings:** under the table: "More than one Headquarters is allowed: an HQ vehicle, built at
  the vehicle factory, deploys into an extra Rigworks or Grid Hub on any free spot, with no build
  reach needed. Every Headquarters extends the build reach (ADR 0063)."
- **AI difficulty:** "Normal and Hard rebuild a lost Headquarters with their own HQ vehicle" (per
  answer 6).
- Done in P851 (2026-11-30), with the units count in the Units intro (14 per faction).

## `svg-art-style` edit (the lead, P851, separate last commit)
In "Originality", the list item "a mobile base that unfolds into a headquarters," is removed, and
this sentence is added after the list: "The HQ vehicles (ADR 0063) unfold into our own Rigworks and
Grid Hub and never take C&C's MCV look: no cab-forward truck with a boxy rear body, no crane boom or
folded crane arm, no crane swinging into place, no yellow-grey construction livery, no lid that
opens like a box; describe the vehicle and its fold-out in words in STYLE.md before modelling."

## Landscape, portrait, zoom, reduced effects
- **Orientation:** the bar's DEPLOY wraps into its second row like every order; the ghost's check
  mark and X follow `GhostControls`' column rule inside the safe area; the toast uses the existing
  top slot; nothing assumes width > height. A turn keeps the ghost's tile.
- **Zoom:** the ghost is a 3x3 footprint (192 x 96 px at zoom 1); the brace frames and the rise
  soften at 2.0 like every sprite.
- **Reduced effects:** no rise steps (a dust puff and a cut at half time); the sim is the same.

## Budget
- **Sim:** one column (4 bytes a row in the hash and the snapshot); one compare per row in ECONOMY
  and in REMOVE; the vehicle scan in `Outcome` only in a last stand; no allocation; no kernel.
- **Draw calls:** +0. **Per frame:** one region write per fold-out step; the ghost judged per tile
  change.
- **Atlas (estimates, each art row measures):** vehicles 120-240 rows, brace frames 30-60, rise 0;
  question 4 B 300-450. About 48 rows left on `main` with the relief band; P742 frees about 344.
- **Units:** one vehicle a player (answer 2 B) inside `unit_cap` 75.

## Risks
- **A hidden last vehicle drags a lost match on.** The AI hunts it (P866); P868 counts matches that
  reach the tick cap. Question 3 B or C (not chosen) would bound it if that count rises.
- **Resemblance.** The mechanic is C&C's best-known one; the look rules and every look gate screen
  the vehicle and the fold-out; the Rigworks' crane beam must not read as a crane swinging out.
- **Atlas room** may hold the art rows until P742.
- **Golden churn:** P852, P859 and P867 re-pin; P701, P791 and P812 re-pin too. Each PR lists its
  pins; the later one re-pins on top.
- **Fog blink at the swap:** the vehicle's sight ends in REMOVE and the HQ's starts on its owner's
  next fog turn (at most `fog_period_ticks`); invisible at the HQ, a thin edge at most.
- **A blacked-out first HQ still stalls the structures queue** while a second stands (ADR 0018
  §5). Players may find it odd; changing the primary rule is a separate decision (scope guard).
- **The ghost can be green where the arrival refuses** (§6's known map); the refusal feedback
  (P862) covers it.
- **Names in `defs_hash`:** a later rename moves goldens; hence the name gate before P859.

## Michael's answers (2026-11-30)
The eight questions are at the end of ADR 0063, each with options and a recommendation: names,
limit, victory rule, fold-out look, choosing the spot, the computer opponent, the numbers, the look
gates. Michael answered all of them on 2026-11-30 (relayed by the lead): "Ja til anbefalingerne"
(yes to the recommendations). So: Spudder and Hubcar; one vehicle at a time, no HQ cap; a living
vehicle keeps you in; brace and rise; drag the ghost anywhere; the AI copes and rebuilds on Normal
and Hard; the numbers of ADR 0063 §1; screenshots per art row. Recorded in the ADR in P851.

## Still open
- **Name screen of Spudder and Hubcar:** done 2026-11-30 from the architect's knowledge only, no
  web or trademark search (ADR 0063 §10). Phase 7's trademark screening is the final check; the
  lead adds both names to its list.
- **The look gates** of every row marked **Gate: Michael** (answer 8).
