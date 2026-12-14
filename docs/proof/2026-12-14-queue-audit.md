# Queue audit, 2026-12-14

Read-only. This audit covers the sheet's queued rows (Opgaver tab, rows 36-72, status "Kø").

Method:

- Each row was checked against `main` at d55c101ed+ (865b1d23f and later):
  - its plan line in `docs/plans/`;
  - the squash subjects on `main`;
  - the code where a subject could miss it.
- Each dependency was checked the same way.

The sheet itself was not readable from the session, so this audit works from the row ids alone.

## Summary

| State | Rows |
| --- | --- |
| Done | none of the queued rows |
| Partly done | P773 (the smoke under it is in; the fireball is not); Phase 7 (splash work SP1-SP3 merged, box not ticked) |
| Ready | P252, P266, P275, P299, P698, P773, P803, P804, P846, V2, V3; I4 (once the picture file is in) |
| Blocked | P255, P256, P267, P268, P284, P295b, P296, P297, P753, P780, P781, P807, P848, P849, P699, I5, V4, V5 |
| Stale, or no plan row | P688b (no plan row on `main`); P255 partly overtaken (below) |

## Row by row

### Air and tech (`docs/plans/2026-11-09-air-and-tech.md`)

| Row | State | Detail |
| --- | --- | --- |
| P252 | **Ready** | AI strikes (sweep as soon as charged, staging step while revealed, space centre as first raid and blackout target). Plan line 206; owner AI (ai-dev); ~200 lines. Deps P234 (8da937421) and P250 (P250c/d, #552/#553) are merged. P251 merged today (#1161). The ROADMAP review-fix row AI1 names P252 as the row that brings the space centre into the AI's orders. |
| P255 | **Blocked / partly overtaken** | LEAD. This is part 1's interim balance run and 1.1 gate. Its interim purpose is now served by the regular `balance.yml` push runs and the AI1 review-fix row. What is left of it is the 1.1 gate: 16 then 18 types, with P284. It waits on the types being in the rosters: the transports and drone squads (P266) are not. |
| P256 | **Blocked** | LEAD. Phone check and the 1.1 wrap-up. It waits on P255 and all art rows (P266). |
| P266 | **Ready** | ART (art-director). Transport models (16 directions), drone squads (8 directions), roster entries, item cards, HOW_TO_PLAY (Teach: load and unload). Plan line 223. Deps are merged: P237 (#409), P264 (#447, data only), P243 (#453), and P26bz's page-2 allocation (#488). On `main` the data files `*_transport.tres` and `*_drone.tres` exist, but no faction roster lists them. Size: art (+ a few data lines). **Gate: Michael** (look). |
| P267 | **Blocked** | AI: drops and drone harassment, ~300 lines. Waits on P266 (the units in the rosters). |
| P268 | **Blocked** | LEAD: the **Phase 4b gate** with P297. Waits on P265-P267 (P267 not done) and ADR 0037's P296 and P299. P300 is done. |

### Ground support (`docs/plans/2026-11-09-ground-support.md`)

| Row | State | Detail |
| --- | --- | --- |
| P275 | **Ready** | LEAD. The balance run after P274, plus the phone check of sell and mend, upright and sideways. Plan line 142. Deps are merged: P271b (#410), P272 (#414), P272b (#412), P274 (#413). Docs only; the run happens in Actions. |
| P284 | **Blocked** | LEAD. Joins P255's gate run and P256's phone check (18 types). P281-P283 are done; it waits on P255/P256. |
| P295b | **Blocked** | AI: ground rides on P267's drop code, ~150 lines. Waits on P267. P290 is merged. |
| P296 | **Blocked** | QA: fairness cases, `perf_bases` bounds with mines and repairers, the replay with every new Command, harness types 26. P293-P295 and P298 are merged; it waits on P295b. |
| P297 | **Blocked** | LEAD: joins P268's gate (26 types). Waits on P296 and P299; P300 is done. |
| P299 | **Ready** | TUX (touch-ux-dev): the **Hold** toggle on the command bar, details below. Plan line 177; ~120 lines. Deps P298 (#450) and P292 are merged. Head of the P296/P297 gate chain on the ground side. |

P299 details:

- What it adds: the shield glyph, lit when every selected unit holds; the chip's shield; the HOW_TO_PLAY Orders row; the six sizes.
- Why it is not done yet: the sim has STANCE (P298), and the AI holds artillery with it (P300, `AiHold`). But `CommandBar.ORDERS` has no `hold` entry, and nothing in `game/ui` or `game/input` sends `Command.stance`.
- The touch-ui-rules skill already describes the button.

### Production exit and unload (`docs/plans/2026-11-29-production-exit-and-unload.md`)

| Row | State | Detail |
| --- | --- | --- |
| P803 | **Ready** | ART (art-director). The Salt Hall arm (Facet): a white ceramic arm, a brine hose, the pan's brine shimmer. Plan line 248; ~0 + art. Deps P801 (#946, #958) and P818 (#963) are merged. **Gate: Michael.** Note: P802 (the Oil Works arm) was superseded by P805 (#998), which baked the arm into the refinery model. P803's plan line still says "as P802" (an artgen SVG step). The art-director should do it the P805 way (baked frames), and the plan line needs that dated note. |
| P804 | **Ready** | TUX (touch-ux-dev): pumping effects, ~80 lines. The Oil Works flare is brighter and the Salt Hall pans steam while pumping; a per-building rate in `AirFx`; `reduced` is off. Plan line 249. Deps are merged: P801, P764 (04460f094, #956), P771 (#978). **Gate: Michael.** |
| P807 | **Blocked** | The refineries' east bays (`door_e` arms). Waits on P803. Its other dep, P802, is superseded by P805, which is done. The factories' east doors are already in (P809a #987, P809b #994, P809s #970). |

### Realistic FX (`docs/plans/2026-11-29-realistic-fx.md`)

| Row | State | Detail |
| --- | --- | --- |
| P773 | **Ready (partly prepared)** | gameplay-dev: the fireball branch in the A shader for bursts, ruptures, mine blasts and flyer crashes, ~180 lines. Plan line 158. P770 (shader foundation) and P765 (combat smoke, the layer the fireball sits over) are merged; P762e baked the explosion smoke and left the fireball to P773 (#918). **Gate: Michael.** ECO1s3 (splash on) waits on this gate. |
| P753 | **Blocked** | Bomb blasts, craters and shell scorches, ~220 lines. Waits on P773; P765 and P766 (#950) are merged. |
| P780 | **Blocked** | QA budget proof (draw calls, FX page memory, the phone card). Waits on P753; P771 is merged. |
| P781 | **Blocked** | Close-out docs; waits on P780. |

### Radar and satellite (`docs/plans/2026-11-30-radar-and-satellite.md`)

| Row | State | Detail |
| --- | --- | --- |
| P846 | **Ready** | gameplay-dev: **Satellite on**, ~10 lines + data. `survey_eye.tres` and `sunward.tres` go into both factions, with the grants in `tutorial_strikes.tres` and `dev_sweep.tres`, the Strikes text, and the HOW_TO_PLAY and help rows. Plan line 174. Deps P845 (5520d4452, #853, the dormant sim gate) and P847 (#862, the icons) are merged. The AI baselines run in Actions. It ticks part of Phase 4b's Satellite box. |
| P848 | **Blocked** | ai-dev: the AI fires the sweep, ~90 lines. Waits on P846. |
| P849 | **Blocked** | qa-engineer: the measurement of the first sweep (smoke report, a cross set in Actions, a report to Michael). Waits on P848. |

### Highland landscape (`docs/plans/2026-11-28-highland-landscape.md`)

| Row | State | Detail |
| --- | --- | --- |
| P688b | **No plan row on `main`** | The plan has P688, P688c and P688d (merged: #742, 5934bfa7c, dddd78146), but no P688b. Either the sheet's row names work that was folded into P688c/P688d, or it was planned outside the repo. The lead should check the sheet's text. |
| P698 | **Ready** | touch-ux-dev: **players get the generated maps**. It is the row that turns P695's dormant generated skirmishes on (#792). Plan line 151; size per the plan line, roughly 200-300. Deps are merged: P691 (#959, Michael's yes), P695a/b, P697 (to P697i, #1056), P688 (P688c/d), P694c. **Gate: Michael** (ROADMAP line 161: his look checks in P691 and P698). |
| P699 | **Blocked** | Close-out (GDD Maps, ROADMAP, ADR notes, retiring the fixed-map tests). Waits on P698 and the balance run. |

What P698 adds:

- Map select shows the three landscape types, a size choice, "New map" and the map code.
- The deploy card shows the type and the code.
- The fixed maps leave the catalog.
- New HOW_TO_PLAY rows.

### Intro and video (`docs/plans/2026-11-29-intro-and-video.md`)

| Row | State | Detail |
| --- | --- | --- |
| I4 | **Ready, but needs the picture file** | touch-ux-dev, ~100 lines: `data/intro/intro.tres`, the pictures as lossy WebP, the size report. Plan line 467. I1 closed on 2026-12-03 with the single picture `intro-start-01`, and M2 is merged. But `intro-start-01` is not on `main`: no `docs/proof/s17-intro/` and no asset. I4 needs Michael's Figma export (and its CREDITS row facts) before it can start. |
| I5 | **Blocked** | touch-ux-dev, ~300 lines: `IntroScreen`, first launch, Settings and Missions entries. Waits on I4. |
| V2 | **Ready** | release-engineer, ~250 lines: `scripts/capture-video.sh`, `scripts/make-video.sh`, `video.yml`. Plan line 470. C1 (the capture director) is merged; none of the three files exist. Note the id clash: the unit-voices plan also has a V2, which is done (#797); this row is the video one. |
| V3 | **Ready** | art-director, ~200 lines: the card scene (title, tagline, end card, captions; brand unmodified). Plan line 471. Dep C1 is merged. Not to be confused with the unit-voices V3 (done, #795) or the visual-polish V3 (P210-P212). |
| V4 | **Blocked** | The promo and three shorts, the narrator lines, the AI shots. Waits on V2 and V3; V1 is done (#875). |
| V5 | **Blocked** | `docs/store/video.md` and Michael's upload. Waits on V4. |

### Phase 7 (`docs/ROADMAP.md` line 253)

No box is ticked.

| Box | State |
| --- | --- |
| `release.yml` | Not started: no workflow on `main`. |
| `ios-testflight.yml` | Not started: no workflow on `main`. |
| Trademark search | Open: lead and Michael, outside the repo. |
| New splash with key art and a loading bar | **Probably met**: SP1-SP3 are merged (SP3 #873: dark Android 12 splash, web loader on the key art; `assets/art/splash/boot_splash_keyart.png`). The box needs the lead's check and tick. |
| Intro on first launch | Waits on I4 and I5. |
| Promo video | Waits on V2-V5. |
| The gate | Last. |

## The ones I would start first

1. **P846 (gameplay-dev, ~10 + data).**
   - Smallest row in the queue.
   - It turns a finished, dormant feature (the satellite research) on for players.
   - It unblocks P848 and P849, so one Phase 4b box can close.
2. **P299 (touch-ux-dev, ~120).**
   - The Hold button is the only ADR 0037 control the player still lacks: the sim and the AI already use STANCE.
   - It is the first link in the P296/P297 chain to the Phase 4b gate.
3. **P698 (touch-ux-dev, ~200-300).**
   - The generated maps are built and dormant; this is the row where players get them.
   - It is the largest player-facing gain in the queue.
   - It needs Michael's look check, so starting early gives him time.
4. **P266 (art-director).**
   - Head of the longest chain: P267 → P295b → P296 → P297/P268, the Phase 4b gate.
   - Every day it waits delays that whole chain.
   - The data (P264) is in, so only the art and the roster lines are missing.
5. **P773 (gameplay-dev, ~180).**
   - Head of the FX chain (P753 → P780 → P781).
   - It also unblocks ECO1s3 (splash on).
   - Its Michael gate makes it worth starting early.

Next in line: P804 (small, ready), P252 (AI), V2 and V3 (parallel, a release-engineer and an art-director lane), and P275 (lead, docs and one Actions run).

Before anyone builds P803, its plan line needs the dated note (baked, as P805). P688b needs the sheet's text. I4 needs Michael's picture file.
