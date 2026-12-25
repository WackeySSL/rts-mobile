# Roadmap

Each phase ends at a gate. The next phase starts only after Michael confirms the gate.
Tick a box in the PR that meets the criterion.

## Phase 0: Foundation (local, Michael with Claude Code CLI)
- [x] Public GitHub repository `rts-mobile` with this kit as the first commit
- [x] Godot 4.7.2 project: Compatibility renderer, base 1280x720, stretch `canvas_items` and `expand`, orientation `sensor_landscape`, touch emulated from mouse
- [x] Folder layout from CLAUDE.md, autoload stubs `DetRng` and `CommandQueue`, a main scene with a 32x32 test map and a camera
- [x] gdUnit4 pinned in `addons/` (version compatible with Godot 4.7), `scripts/run-tests.sh`, one passing test
- [x] `scripts/run-sim-smoke.sh` stub that accepts `--matches N` and `--report PATH` and exits 0 with "no sim yet"
- [x] `scripts/export-web.sh` and a "Web" export preset with thread support off
- [x] `ci.yml`: format check, lint, Godot import, tests, web export, Godot and templates cached, error scan of the logs
- [x] `preview.yml`: web build per PR to `pr-<n>/` on the `gh-pages` branch, link commented on the PR, removed when the PR closes
- [x] `assets/art/STYLE.md` from the svg-art-style skill, one sample unit (light tank hull, turret and team layer) and `scenes/dev/art_gallery.tscn` reachable from a dev menu in the preview
- [x] Gate: CI green on `main`, the preview link works on Michael's phone, `/verify` works in a cloud session

## Phase 1: Controls prototype (go/no-go)
- [x] One 48x48 test map with 30 player tanks and 10 static enemy targets
- [x] Camera: one-finger pan, pinch zoom with 3 levels, two-finger pan, edge clamping
- [x] Selection: tap, double-tap (all of type on screen), long-press box select, "All army" button, groups 1-3
- [x] Move orders are attack-moves with a move marker; units spread around the target point
- [x] Hit areas of at least 48 dp through `UiScale.dp()`; gesture tests in `tests/input/`
- [x] Android debug APK as a CI artifact for testing on a real device
- [x] Gate: on a 6-inch phone Michael selects a single tank with the first tap and moves groups without thinking about it, over 3 days of use

## Phase 2: Simulation core
- [x] ADR for the World data model, Command format and state hash
- [x] 15 Hz fixed tick, FixedMath, DetRandom, Command queue, state hash and replay test
- [x] Movement with flow fields and separation; combat with projectiles, armour classes and death
- [x] Fog of war (visible and explored) and its rendering
- [x] View interpolation at the display frame rate
- [x] Performance test: 150 units for 900 ticks, ms per tick reported and the budget enforced
- [x] Gate: 150 units at 60 fps on a mid-range Android phone, and the same seed gives the same match

## Phase 3: Base building and economy
- [x] Buildings from the GDD with placement (ghost, valid and invalid tint, confirm and cancel)
- [x] Build sidebar with tabs, queues, cost and progress; power bar and low-power effects
- [x] Portrait and landscape on the battle screen (ADR 0015): the HUD, selection and build menu keep their dp sizes in both
  orientations and follow ADR 0015 §5's layout as ADR 0025 amends it (the corner HUD and the build drawer; upright the
  same corners as sideways, Michael, 2026-11-05); a turn during a match keeps the camera centre and the world size per
  dp and queues no Command; UI and layout tests run at 1280x720, 2400x1080, 2048x1536, 720x1280, 1080x2400 and
  1536x2048; checked on Michael's phone in portrait: build an item with one hand, jump with the radar's full map,
  rotate during a placement (passed with the Phase 3 gate, Michael, 2026-11-05, issue #340)
- [x] The Android build follows the device's sensor (ADR 0015 §7: `window/handheld/orientation=6`, manifest
  `screenOrientation` 13), as the last row of `docs/plans/2026-10-19-portrait.md`
- [x] Ore fields, harvester loop, refinery and credits
- [x] Production of all MVP units with rally points
- [x] Victory and defeat conditions and a result screen
- [x] Two original factions with their own buildings, units and superweapon (ADR 0023): the Derrick League and the
  Lumen Accord, each with eight buildings, six unit types and one superweapon, both playable; the build menu shows only the
  player's own faction
- [x] Gate: a full match can be played against a dummy opponent that only builds and defends (passed, Michael,
  2026-11-05, issue #340)

## Phase 4: Opponent AI and balance
- [x] AI with build orders from data, scouting, army grouping, attack waves and retreat
- [x] Easy, Normal and Hard as parameter sets
- [x] `run-sim-smoke.sh` runs real headless AI-vs-AI matches with seeds and writes the report JSON
- [x] `balance.yml` (runs after merges that change AI or balance data and on demand, not on a schedule;
  Michael, 2026-11-06) and an open issue labelled `balance`; first report in `docs/balance/`
- [x] Gate: Normal wins 40-60% against the mirror AI over 100 matches, every unit type is used
  (Michael, 2026-11-10: "no match lasts over 15 minutes" moved to Phase 4b's balance run, where
  Hard and the number balance are tuned once with the new units; P196 and P197 found the long
  matches come from the late all-in and the slow siege, which the AI's logic alone did not fix)
  (passed, Michael, 2026-11-10, issue #398; gate run 42816894821, report
  `docs/balance/2026-11-10-gate.md`)

## Phase 4b: Air and ground support (before launch)
Michael, 2026-11-09: ADR 0036 (air, anti-air, satellite, research, transports, drone squads) and ADR
0037 (sale, mend, repair, medics, ground carrier, mines, hold position), accepted 2026-11-09. It
starts after the Phase 4 gate and ends before Phase 5. Plans:
`docs/plans/2026-11-09-air-and-tech.md` and `docs/plans/2026-11-09-ground-support.md`. The visual
polish rows (P200-P219, ADR 0034 and ADR 0035) run alongside it.
- [x] Air layer and anti-air: aircraft fly straight over rock, water and buildings; only anti-air,
  rocket squads and fighters hit high air, and rifle squads and the Redoubt also hit the low drone
  squads (ADR 0036 §4-§5)
  Ticked 2026-12-21 (row 259 audit): #416, #424, #420, #431, #468, #445, #1207;
  `test_air_movement_lockstep.gd` (straight over rock and a footprint), `test_world_v6.gd` (air
  plane open), `test_target_layers.gd` (the shipped weapon masks: AA, rockets and fighters hit high
  air, rifles and the Redoubt low air too).
- [x] Airfield and aircraft with repair: a fighter and a bomber per faction, the pad cap, ammo, the
  return and reload, repair on the pad for credits, and the Home button
  Ticked 2026-12-21 (row 259 audit): #430, #434, #445, #462, #485, #486; `test_defs_air_units.gd`,
  `test_airfield.gd` (pad cap, ammo), `test_airfield_return.gd`, `test_airfield_repair.gd`,
  `test_command_bar_home.gd`, `test_repair_command.gd`.
- [x] Radar needs a powered mast: the scope and the full map work only while the player owns a
  finished radar building that is not blacked out and is not on low power (ADR 0062, 2026-11-30);
  otherwise the scope stays in its corner as a dark disc with a sign that says why (no radar
  building, low power, blacked out), a tap on it gives a nudge only, and a match starts dark until
  the first radar building stands
  Ticked 2026-12-21 (row 259 audit): #839, #842, #843, #846, #872; `test_radar_state.gd`,
  `test_radar_scope_dark.gd` (the sign per reason, the full map closes, a tap only nudges),
  `test_radar_dark.gd`. "Starts dark" follows from the rule (no radar building is NONE); no test
  asserts it at tick 0 of a real skirmish (follow-up).
- [x] Satellite: researched on the Research tab, needing a space centre (ADR 0062, 2026-11-30); the
  space centre then charges, and its sweep lifts the fog until that space centre is destroyed,
  pauses while it is blacked out or its owner is on low power, and the enemy sees the warning and
  an indicator while it lasts
  Ticked 2026-12-21 (row 259 audit): #419, #422, #425, #853, #862, #1181;
  `test_satellite_research.gd`, `test_reveal.gd` (fog lifts, ends with the site, pauses on blackout
  and low power), `test_reveal_hud.gd`, `test_build_sidebar_research.gd`.
- [x] Engineering centre research: heavier bombs, a tougher hull and the satellite per faction, each
  once per match, from the Research tab
  Ticked 2026-12-21 (row 259 audit): #439, #446, #487, #536, #1181; `test_defs_tech.gd`,
  `test_upgrades.gd` (once per match), `test_satellite_research.gd`,
  `test_build_sidebar_research.gd`.
- [x] Transports and drone squads: Board and Unload, passengers in the unit cap and lost with a
  downed transport; drone squads cross cliffs and water
  Ticked 2026-12-21 (row 259 audit): #423, #428, #435, #447, #452, #469, #470, #1207;
  `test_carry_load.gd` (boarding, the unit cap), `test_carry_unload.gd` (lost with the carrier),
  `test_command_bar_carry.gd`, `test_world_relief.gd` and `test_air_movement_lockstep.gd` (drones
  over cliffs). Crossing deep water is met by the open air plane; no test flies a drone squad over
  `~` water (follow-up).
- [x] Sale and mend: two-tap Sell with the question card for the last producer; the paid Mend switch
  on a building
  Ticked 2026-12-21 (row 259 audit): #408, #410, #412, #414, #1071, #1159; `test_sell.gd`,
  `test_mend.gd`, `test_command_bar_building_orders.gd` (two taps, the question card for the last
  producer, the Mend switch).
- [x] Repair buildings and medics: the Weld Shed and the Drone Dock repair vehicles through the
  Repair button; Patchers and Menders heal squads
  Ticked 2026-12-21 (row 259 audit): #440, #444, #532, #533, #534, #538, #544, #554, #564;
  `test_repair_ground_command.gd`, `test_repair_building_classes.gd`, `test_command_bar_repair.gd`,
  `test_repair_run.gd` (medics heal squads only), `test_defs_repair_data.gd`.
- [x] Ground carrier: the Bunk Wagon and the Linecar with Board and Unload; the Bunk Wagon's squads
  get out at half health when it dies, the Linecar's are lost
  Ticked 2026-12-21 (row 259 audit): #429, #438, #484, #543, #565;
  `test_command_bar_mine.gd::test_board_and_unload_take_a_ground_carrier`, `test_carry_eject.gd`
  (half of each squad's hp, ADR 0037; 0 % loses them), `test_defs_ground_support.gd` (Bunk Wagon 50
  %, Linecar 0 %).
- [x] Mines with fair detection: the Shot Truck and the Seeder lay hidden mines; a player knows an
  enemy mine only through a minelayer's or scout tank's record; own mines never hurt own units
  Ticked 2026-12-21 (row 259 audit): #429, #442, #449, #459, #484, #550, #551, #565, #1254;
  `test_mines.gd` (laying, never the owner's trigger), `test_mine_memory_more.gd`,
  `test_defs_ground_support.gd` (only minelayers and scout tanks detect), `test_mine_layer.gd`,
  `test_ai_fairness_hidden.gd`. An own unit inside an enemy-set blast is spared in code
  (`Mines.gd:354`) but has no test (follow-up).
- [x] Hold position: the Hold toggle keeps units from chasing (`STANCE` 9, TARGETING twin and kernel
  in lockstep)
  Ticked 2026-12-21 (row 259 audit): #442, #450, #547, #1178; `test_stance.gd`,
  `test_command_bar_hold.gd`, `native/test_targeting_lockstep_hold.gd` (no chase; twin and kernel
  match with random stances).
- [x] The AI uses every unit and building it builds through Commands only, with no target it has
  not seen, on Normal and Hard; the fairness suite proves it headless. Player-only before release
  (Michael, 2026-12-21: "kun for spilleren"): aircraft (fighters, bombers), drone squads,
  transports, the Bunk Wagon and the Linecar, engineering research and the satellite, and selling;
  the AI builds no airfield, engineering centre or space centre (AI1a #881, `test_ai_air_tech.gd`)
  Met, 2026-12-22 (P4B-2 #1298, after the row 259 audit): the AI builds and uses AA, radar, the Weld
  Shed and Drone Dock (`Command.repair`), Patchers and Menders, minelayers (`AiMines`), scout tanks,
  Hold (`Command.stance`) and Mend, all through Commands. `test_ai_poisoned_view.gd` plays the
  shipped Kestrel Flats skirmish at Normal (6,000 ticks) and Hard (8,700 ticks): with every hidden
  row poisoned the AI sends byte-equal Commands, with mine laying and Hold at both levels and REPAIR
  and MEND at Hard. `test_ai_fairness_hidden.gd` (Hard: hidden mines, loaded carriers, the enemy's
  mend switches and hold stances) and `test_ai_blackout_fairness.gd` (a cut view) hold too. Limits:
  the Normal run ends before any REPAIR or MEND, and AA is never built in either run (no aircraft is
  seen), so it rests on `test_ai_air_tech.gd` (an unseen aircraft is not counted). The audit's
  `perf_ai_4b` case became the shipped skirmish, because that arena's frozen defs switch the Phase
  4b duties off and make no contact at Hard within 900 ticks.
- [ ] The balance run (seeds 1-100) passes the ADR 0031 gate thresholds with the new units: every
  gated type (the AI's types: all but the HQ vehicles, `owned_max`, and the player-only set above,
  Michael, 2026-12-21), each built in at least 50 of 100 matches; at most 5 of 100 Normal-Normal
  matches are undecided at 20 minutes (Michael, 2026-12-22, ADR 0031's note of that day; it replaces
  "no match lasts over 15 minutes", moved from Phase 4's gate, 2026-11-10); Hard beats Normal and
  Normal beats Easy
  Not met, 2026-12-22, balance run 50797776073 on 873494f85 (tuning set normal-normal, seeds 1-100):
  factions 650/350 per-mille (outside 400-600) are the open clause, and the undecided matches wait
  for a 20-minute run (that one had 30 timeouts at 15 minutes). A second run on seeds 2001-2200
  (50933518111) agrees: 663/338 and 33 timeouts of 200; the same seeds at 20 minutes (50987296558)
  give 680/320, 12 timeouts and 3 of them undecided. The ladders (20 matches each) show Hard over
  Normal (750) but Easy-Normal with 15 of 20 timeouts; ADR 0031 has no coded "beats" check. Since
  #1297 `balance_summary.PLAYER_ONLY` holds the whole player-only set (fighters, bombers, drone
  squads, transports and the two ground carriers), so the gate no longer counts them as gated types
  built 0 times. Causes, the measured Linemen candidate and one decision that waits for Michael
  (surrender): `docs/balance/2026-12-22-phase-4b.md`. Proof: a `balance.yml` run of suite `balance`
  on main.
- [x] Performance: 150 units at 60 fps on the reference phone with aircraft (`perf_air`) and with
  mines and repairers (`perf_bases`), draw calls within the forecast
  Met by the rule of ADR 0014, 2026-12-25 (its eleventh note): Michael's saved release cards on
  369e00cb (Pixel 9a) all say PASS. `work_tick_p95_ms` normalised against 5.60 is 4.886 on bases (the median
  of three runs), 5.245 on support and 5.309 on air (one run each, outside the 5 % margin). All hold
  60 fps with no hitch, at most 3 dropped frames a run, and 21 or 22 draw calls. The cards ran with
  part B of row 283 in, which went out after them; it saved nothing, so they were not run again.
  Before that, Michael had accepted the item on 2026-12-24 ("Det må være godt nok") with support and
  bases MARGINAL. Both arenas have a golden (`test_golden_hashes.gd`) and counted bounds in CI
  (`test_air_perf.gd`, and `test_support_perf.gd` for "Perf support", P296's variant with mines and
  repairers). No card from before 2026-12-22 compares with a new one: the arenas now draw a match's
  dust, smoke, strike effects and strike warning too.
- [ ] Gate: the ADR 0031 gate run on held-out seeds passes with every gated type (the player-only
  set above is not gated, Michael, 2026-12-21), and on Michael's phone, upright and sideways, he
  flies a raid, drops squads over a cliff, repairs, sells, lays and finds mines and holds position
  Not met, 2026-12-22: gate run 50932544296 on 6caf9fda8 (seeds 1001-1100) is a FAIL: 11 timeouts
  against 0 (7 unfinished, 4 stalemate) and a faction share of 605/395 ("rerun"); every other check
  passes. The rerun was not played, since the timeouts fail anyway. That run judged the 15-minute
  rule; the next one plays 20 minutes and allows 5 undecided matches (row 263). Details:
  `docs/balance/2026-12-22-phase-4b.md`. Proof: `balance.yml` `workflow_dispatch` suite `gate` on
  main (normal-normal, cross, seeds 1001-1100, kestrel, native), with one rerun on seeds 1101-1200
  if a share lands in 350-399 or 601-650; then Michael's phone check (raid, cliff drop, repair,
  sell, mines, hold), upright and sideways.

## Phase 5: Polish and meta
- [x] Main menu, map select, settings (sound, haptics, reduced effects (ADR 0027), privacy options placeholder)
  (2026-11-21: P522 #508, P524 #512, P524b #527, P519 #526, P525 #541, P526 #542, P526b #556)
- [x] Commander rank, XP, unlocks and local save; save and resume when the app goes to the background
  (2026-11-21: P510 #495, P510b #496, P511 #497, P525 #541 (locks), P532 #529, P514 #559, P515 #570,
  P516 #577, P531 #528 (pause on background))
- [x] Sound effects (CC0, CC-BY or made in this repo) and music volume
  (2026-11-24: P501 #482, P501b #494, P502 #509, P503 #510, P507 #483, P504 #568, P504b #574,
  P504c #569, P505a+b #618, music P506 #621; the Sound and Music sliders in Settings: P526 #542,
  P449 #614)
- [x] An interactive tutorial that teaches how to play: a lesson of about 3 minutes, opened with
  the Tutorial button under Play (it started by itself on first launch until row 275, Michael,
  2026-12-22), plus short drills, which together include every entry marked Teach in
  `docs/HOW_TO_PLAY.md`; all can be replayed from the menu (Michael, 2026-11-15; ADR 0044 §1)
  (2026-11-23: P540 #560, P541 #566, P542 #576, P543 #584, P543b #593, P543c #603, P543d #607,
  P543e #612, P544 #602, P545 #592)
- [x] "How to play" screen in the main menu and the pause menu that explains every entry in
  `docs/HOW_TO_PLAY.md` (controls, units, buildings, economy, how to win) (2026-11-21: P527 #514,
  P530 #558, P531 #528, P528 #581; "every entry" read as every row outside "Not yet in the game")
- [x] Licences screen in the menu that shows `Engine.get_license_text()`,
  `Engine.get_copyright_info()` and the full texts from `Engine.get_license_info()` (Play builds
  need an in-game notice), plus the LLVM libc++ licence (`docs/licenses/llvm-libc++/`) on Android,
  because Godot's Android template ships `libc++_shared.so` (Phase 2 plan, P26l), and godot-cpp's
  MIT licence (`docs/licenses/godot-cpp-4.5-stable/`) on builds that contain the C++ sim kernels
  (ADR 0013 §11), and the OFL texts of the HUD's two font families, Big Shoulders and Chakra Petch
  (`assets/art/fonts/*/OFL.txt`, SIL Open Font License; ADR 0025 §13, P118b; until this screen exists
  they ship beside every build in `THIRD_PARTY_LICENSES.txt` and in the pack), the notice of the
  game's own art and audio (`assets/LICENSE.md`, all rights reserved; ADR 0046), and the game's own
  boot splash instead of Godot's default (2026-11-21: P529 #530, P520 #506, P533 #531)
- [x] Every menu screen (main menu, map select, settings, tutorial, How to play, Licences) works in portrait and landscape
  (ADR 0015 §5) and is tested at the six sizes of ADR 0015 §6 (2026-11-21: P534 #571; the tutorial
  screen in its own suite, P544 #602, its overlays P542 #576 and P543b #593; follow-up P562)
- [x] Second and third map (Heron Fords and Curlew Crags: P550-P555c, merged by wave 26, 2026-11-19)
- [ ] Pre-rendered terrain kit (ADR 0053, accepted 2026-11-27 in P654; `docs/plans/2026-11-27-prerender.md`,
  rows P656a-P656e): about 80 ground pieces rendered from our own 3D model data at the sprites'
  density, with four variants of each terrain, blends between terrains, cliff edges at rock and
  shores at water, on all three maps and their looks, in portrait and landscape. Numbers: the kit
  PNGs take at most 5 MB, the ground page at most 512 rows of 4096 px, every cell is covered (or
  falls back to today's SVG diamond), and a lip rises only over cells no unit can enter. At most
  9 tile writes per changed cell and none per frame, at most 19 draw calls in an ordinary moment,
  and the same-scene ground bands are green. Michael's look check in P659
- [x] Realistic fire, smoke, explosions and craters (ADR 0059, accepted 2026-11-29;
  `docs/plans/2026-11-29-realistic-fx.md`, rows P750-P781), Michael's look check per row
  - Done 2026-12-15 (P780 closed by Michael; P781 #1206 close-out): draw calls on Mesa p95 12 / 14 /
    14 (units / bases / air arenas, effects full; 11 / 13 / 13 reduced) against the limit of at
    most 20 / 21 / 27 (#1204; CI's draw-calls report, #1205). CI's FX budget report (main
    68f38d63e, run 49525002958): the FX page 2048 x 528, 4,325,376 bytes RGBA8 (at most
    2048 x 1024); the flipbooks 4 strips, 2,359,296 bytes raw (budget 3.4 MiB); the web build
    index.wasm 39,514,754 and index.pck 44,240,336 bytes. The phone cards on 2026-12-15 (Pixel 9a,
    ai_4b), effects full and reduced: 59.97 / 60.02 fps, draw calls p95 34; effects change no p95
    (view 12.06 / 12.10 ms); one 55 ms frame at tick 434 with full effects. The work_tick gate's
    overshoot (5.67-5.86 ms against 5.60, the same with and without effects) is a separate perf
    row, not FX. That row (211) closed on 2026-12-17: median 4.715 ms normalised on three cards at
    c358e2ef8 (ADR 0014, row 211 seventh note)
- [ ] Natural landscape with playable high ground and a skirmish map generator (ADR 0055, accepted
  2026-11-28; `docs/plans/2026-11-28-highland-landscape.md`, rows P680-P699): two heights with cliffs and
  ramps, woods, abandoned houses, bridges and fords; every skirmish map generated from a map seed
  in three landscape types and three sizes, transpose-symmetric, validated before use; replays,
  resumes and map codes store only the spec. Numbers: 200 seeds per type and size validate with 0
  problems, and the kit fallbacks are counted and reported (Michael, 2026-12-15); generation at
  most 150 ms typical and 400 ms worst on the reference phone (CI's report); draw calls
  18 / 19 / 25; relief at most 2,400 sprites and 640 page rows; the balance sweep's seat split
  within the balance gate's seat check (ADR 0031). Michael's look checks in P691 and P698
  - Status 2026-12-15 (P699): met: every skirmish map generated in three types and three sizes
    (P698, P698c, P698d), transpose-symmetric and validated, the spec in replays, resumes and map
    codes, draw calls 18 / 19 / 25, and 0 problems over 200 seeds per type and size. The fallback
    number is decided (Michael, 2026-12-15): the 3,759 ground-edge fallbacks over 1,800 maps are
    counted and reported by the quality sweep, not a gate. Open: the generated balance sweep on
    `main` (run 49496470292: 63 of 180 matches timed out, 35 %; fixes in progress in the rows
    Flow-cache, s10, `flow_cache_size`, and AI close-out, s7, the search fix), and the phone card's
    generation time (150 ms typical, 400 ms worst) and relief budgets (2,400 sprites, 640 page
    rows). Details: the plan's "P699 close-out"
- [x] Factory gate, real drive-out, dock unload (ADR 0060) and oil/lithium fields (ADR 0061), both
  accepted 2026-11-29; `docs/plans/2026-11-29-production-exit-and-unload.md`, rows P791-P823.
  Michael's look check per row. Done 2026-12-16: P807's east arms (#1257) were the last row;
  P821 withdrawn, P823 not triggered
- [x] HQ vehicle and extra Headquarters (ADR 0063, accepted 2026-11-30;
  `docs/plans/2026-11-30-hq-vehicle.md`, rows P850-P868): build, deploy anywhere free, more than one
  HQ, a living HQ vehicle keeps you in the match, the AI copes and rebuilds; Michael's name and look
  checks (proof: `docs/proof/p868-hq-vehicle-proof.md`, P868)
- [x] Every menu fits one screen at 640x360 and 360x640 dp, no scrolling (Michael, 2026-12-07)
  (ADR 0066, accepted 2026-12-07; `docs/plans/2026-12-07-no-scroll-menus.md`, rows NS1-NS23):
  levels, tabs and pages with `‹ n / N ›`; the licence texts are the one exception and scroll with an
  always-visible scrollbar. NS23 ticks it once `STILL_SCROLLS` is pinned empty. Done 2026-12-16:
  `STILL_SCROLLS` pinned empty and `menus-scroll-page` retired (NS23, #1251); NS22's look pass and
  Michael's answers of 2026-12-16 (an opaque confirm plate, wrapped result goal lines, the footer's
  right edge, a centred column on tablet-class screens) in this row's look-fix PR

- [ ] Review fixes (Michael, 2026-11-30: an external review of `main` 73a3d04a; he approved this
  order). Each row is checked against current `main` before it starts; numbers are measured in
  GitHub Actions, never in a session:
  - [ ] AI1, the AI finishes matches: the retreat rules of Normal and Hard, no airfield, engineering
      or space centre in the AI build orders until P251/P252/P295b use them, smaller early Easy
      waves, and a check of `FlowCache.invalidate` (units pressing on walls). Done when a 100-seed
      balance run ends at least 80 % of Normal-vs-Normal matches before the 15-minute cap and
      Easy < Normal < Hard holds. Amended 2026-12-02 (Michael, row AI3): after P825 the reference
      is about 70 % of Normal-vs-Normal decided (run 46829303175, median decided about 13 min);
      AI3's counters did not raise it (runs 46855893135, 46875283743; branch `claude/ai3-counter`,
      ADR 0030's AI3 note). Tanker raids wait for a human playtest that shows matches against
      Normal dragging
  - [ ] AI-H1 (Michael, 2026-12-16), a human difficulty playtest on a phone: Michael plays three
      skirmishes per level (Easy, Normal, Hard) on the release-template build and logs per match
      the result, the length, a felt difficulty of 1-5 and what decided it. Done when a new player
      wins Easy comfortably, Normal is a fair fight and Hard is hard, with a median length of 8-10
      minutes. Results go in `docs/balance/`; each fix is a data change in `data/ai/difficulty/`
      with Michael's yes (GDD "How difficulty is judged")
  - [x] TUT1, the first ten minutes: the Basics text on a ground tap (`text_en.tres` line 85), the
      hand and card never cover a price, the progress bar or the confirm and cancel buttons, LOW
      POWER shown only after power is taught, the camera back on the lesson's subject, a "Play your
      first match (Easy)" step after Basics and Easy as the first skirmish's default
  - [x] ADS1: consent asked again from the menu when the first try failed or the start was offline,
      and a release guard that fails a Play build on fake billing or Google's test ad units
  - [x] CTRL1: long press 300 → 400 ms, and a double-tap on ground with units selected sends an
      attack-move (Michael, 2026-11-30); its `HOW_TO_PLAY` row and `touch-ui-rules` table row
  - [x] CI1: docs-only PRs skip the test shards, branches are deleted on merge, a nightly full run
      on `main`, the preview history pruned. Michael turned on branch protection for `main`
      (required check `verify`, no approvals) and auto-delete of head branches, 2026-12-03
  - [x] PERF1: a frame cap of 60 in a match and 30 in menus, and a cache for the SVG pages baked at
      match start. The frame cap is done (`FrameCap`, set by MenuFlow on every scene change). The
      SVG page cache was dropped on CI's numbers: `atlas_bake_ms` is about 1.2 s now against about
      1.0 s at ADR 0050's budget, 1.2x of the 2x allowed. In-memory reuse across a restart and a
      rematch is the first step if it is ever needed (Michael told, 2026-11-30)
  - [x] ECO1, after P812: economy and unit roles from balance runs (regrowth, splash, the
      dead-weight units). Dropped: Michael chose no economy changes (2026-12-01, confirmed
      2026-12-03). ECO1a (support-unit counters), ECO1s1 (ADR 0064) and ECO1s2 (the splash in the
      sim, dormant at `splash_percent` 0) are in; ECO1a2-ECO1j, ECO1s3 and ECO1r1-r3 stay parked
  - PR previews on GitHub Pages may carry the `creator-dev` music while their links stay within the
    team (Michael, 2026-11-30); the release build is gated by R1

- [ ] Gate: a new player finishes the tutorial without help, every entry in `docs/HOW_TO_PLAY.md` is
  covered by the tutorial or the How to play screen, and the median match takes 8-10 minutes in
  human-vs-AI playtests (Michael, 2026-11-23: AI-vs-AI Normal at 12-15 minutes is accepted; P556,
  `docs/balance/2026-11-23-p556-match-length.md`)

## Phase 5b: Missions (before launch)
Michael, 2026-11-29: ADR 0056, accepted 2026-11-29. Plan: `docs/plans/2026-11-29-missions.md`
(rows P700-P733). It runs beside Phase 6 and ends before Phase 7.
- [x] Mission rules in the sim: objectives, triggers, scripted events, captives, hidden objects,
  charges, claims, staying unseen and the convoy as data, in the state hash; a replay and a restart
  of every mission reproduce its checkpoints under both sim implementations; no mission is resumed
  (2026-12-03: P717's `tests/missions/test_mission_proof.gd` proves all twelve, chapter 2 from
  P730-P732)
- [x] The Missions screen with a tab per side, the briefing, the objectives in battle and the
  mission result with the rewarded retry, in portrait and landscape at the six sizes of ADR 0015
  §6; missions unlock in order within a chapter; stars, best times and the XP paid are saved
  (2026-12-03: P707, P708, P709, P710, P711, P712 and P733)
- [x] Two chapters on fixed maps, Ironward's "The Treadline" and Facet's "Still Air", six missions
  each, no two missions of a chapter with the same main goal; each mission is cleared headless by
  its bot and lost by its loss test; the Actions report shows every mission won by its bot on each
  seed it runs (2026-12-03: P714-P716 and P730-P732; Mission bots run 47104777126 on 1dcf37c73,
  every mission 6 of 6; par times from it, P719, approved by Michael 2026-12-03)
- [ ] Gate: Michael plays both chapters through on his phone, upright and sideways, without help,
  finds what to tap on the Missions screen at once, and passes the art look checks of ADR 0056 §18

## Phase 6: Monetization and Android delivery
- [x] Poing AdMob plugin for Android, `AdService` with fake mode, caps from data (2026-11-29: P401 #477, P402 #491,
  P403 #492, P410 #479, P410b #480; with P405 #516, P407 #504 and P410c #481)
- [x] UMP consent flow and privacy options (2026-11-29: P404 #498, P405 #516 and P405b #517; with P405c #523 and
  P421b #594)
- [x] Rewarded offers (double XP, starting credits), post-match interstitial, menu banner (2026-11-29: P430 #501,
  P431 #503, P432 #549, P433 #580, the interstitial in P403 #492 and P435 #518 for the pause menu's foot; with P430b #515
  and P409 #562)
- [ ] Remove ads purchase with restore
  parked (P400h/i): waits on real Play Billing (P411, P406b); the fake store, rules and rows are merged (P406 #499, P406c #500, P434 #579)
- [ ] The consent and ad screens (UMP form, rewarded offer, post-match interstitial, menu banner) work in portrait and
  landscape and after a turn, checked on Michael's phone (ADR 0015 §5)
  parked (P400h/i): waits on Michael's phone check (P422)
- [ ] The signed bundle for Play internal testing is built on Michael's Mac (`scripts/release/build-play.sh`, ADR 0040's note of 2026-12-25; it replaces `android-internal.yml`, P412 to P414) and uploaded by hand
  waits on Michael: `scripts/release/setup-release-folder.sh` once, then the first upload (M5)
- [x] Privacy policy text and Play Data safety answers drafted in `docs/store/` (2026-11-29: P440 #473)
- [ ] Gate: the build is in Play internal testing on Michael's phone, ads show test creatives, and app-ads.txt on appcode.dk covers the app
  parked (P400h/i): waits on the gate row (P441, after P422, M10 and M11)

## Phase 7: Release
- [ ] The Android release is built on Michael's Mac (`scripts/release/build-play.sh --channel release --version X.Y.Z`, ADR 0040's note of 2026-12-25); `release.yml` (workflow_dispatch with a version input) tags `main` and calls the iOS workflow
- [ ] `ios-testflight.yml` with the iOS AdMob plugin and an App Store Connect API key
- [ ] Trademark search for the name (ADR 0006), the logo and every chosen faction, unit, building and upgrade name (ADR 0006's 2026-10-26 note, ADR 0032, ADR 0036 §16, ADR 0037 §14; "Zenith" first), and the missions' names (ADR 0056 §19: the chapter names "The Treadline" and "Still Air", the twelve mission titles, the commanders Ada Ferrow and Teo Saarel, the mission-only Line Crew, Pump Crew, Bore Rig and Pump Head); English store texts and screenshots in `docs/store/`
- [x] New splash with key art and a real loading bar (ADR 0058 §2: the key art under Cover as the boot splash and the menu's backdrop) (2026-12-15: SP1 #811 the menu backdrop, SP2a #833 and SP2b #852 the boot splash under Cover and IntroPlayer v2, approved by Michael 2026-11-30, SP3 #873, B15 #871, P898 #1192 the visible bar on the real progress with its percentage)
- [ ] Intro on first launch, skippable, with a replay (ADR 0058 §3: still pictures with pan and zoom under the menu track, no AI video, no voice)
- [ ] Play promo video linked (ADR 0058 §6: at least 80 % real gameplay, gameplay within the first 10 s; the URL in Play, plan row V5)
- [ ] Gate: live on Google Play and an approved TestFlight build
