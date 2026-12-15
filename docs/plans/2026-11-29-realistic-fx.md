# Plan: realistic fire, smoke, explosions and craters

Date: 2026-11-29. Author: architect, on branch `claude/fx-plan` (base `main` at e6b2c8b9). Rows
P750-P781.

Decision: `docs/adr/0059-realistic-fx.md`, **accepted 2026-11-29**. Michael's answers came after
the FX1 spike clips (`claude/fx1-spike-proof` at 5445d8b3). He chose **the mix**:
- B (baked flipbooks) for smoke, soot and dust, including explosion smoke and collapse dust;
- A (shaders) for flames, glow, the gas jet and fireballs;
- baked 3D craters and shell scorches in place of `decals/crater.svg`;
- bombs get a blast and a crater;
- shells leave scorch marks (at most 48, the oldest fades);
- hit and blast lifetimes of about 1.6 s and 2.6 s;
- 96 px cells;
- realistic orange flames (at most 25 % in the 1.6-45.3° band).

His scene-1 note: "B looks best, but it looks like it floats above the building". So every flame
and smoke source is anchored at its base.

Michael's request (2026-11-29, relayed by the lead): fire and smoke look too cartoonish when
something burns, and so do impact sites and craters after bombs.

## Goal
Burning buildings and vehicles, explosions, impacts and craters look realistic and lit like the
pre-rendered buildings, with no sim change. 150 units at 60 fps on the 2021 phone. Draw calls at
most 20 / 21 / 27 (today 18 / 19 / 25). The sorted atlas page is untouched. The web build grows by
at most 1.5 MB. This is Phase 5 polish; the lead adds the ROADMAP row in the P750 PR: "Realistic
fire, smoke, explosions and craters (ADR 0059), Michael's look check per row".

Scope guard (to the lead's follow-up list):
- superweapon looks (`StrikeFx`);
- dust and track marks (`GroundFx`);
- vehicle scar overlays (`damage/*`);
- tracers of real hitscan weapons;
- burning wrecks (the sim removes dead vehicles; vehicles burn at KRITISK only, as today);
- laying the crater as the fireball ends (the spike's idea, not decided);
- sound.

## Inventory today (read from `main`)
| Effect | File | Draws | How | Pool | Timing |
| --- | --- | --- | --- | --- | --- |
| Damage | `game/view/DamageFx.gd` | SKADET: smoke + small fire/glow, jet (`dmg_gas`) or sparks (`dmg_spark`). KRITISK: soot, large fire, strong glow, sparks at up to `damage_burning_points[1]` points. Vehicles: exhaust (stage 1); soot, car fire, sparks (stage 2). Craters: smoke 8 s and embers 15 s at ground height | `life_atlas.svg` quads through `FxRing`, passes GLOW → CLOUD → FLAME | `FxRing` `damage_slots` 80; `crater_sources` 16 | `LifeClock` match time; `LifeClock.pick`/`mix`, salts 0x70-0x72 |
| Collapse | `CollapseFx.gd` | `hit_flash`, fire, `dust_cloud` round the footprint, `chip` debris | same | `collapse_slots` 40, `collapse_max` 16 | `LifeClock` from DIED, salts 0x76-0x78 |
| Hit | `HitFx.gd` | white flash + 3-5 chips on a shown building | same, FLAME pass | `hit_slots` 16 | `LifeClock`, salts 0x73-0x75 |
| Small puffs | `PuffFx.gd` | muzzle smoke, vehicle exhaust, construction sparks | same, CLOUD pass | `puff_slots` 24 | `LifeClock` |
| Ambient + host | `AirFx.gd` (z 25) | stack smoke, steam, flare flames; plans and draws the four rings above | one `_draw`, one texture (`LIFE_ART`) | own ring `emitter_slots` 80 (240 + 80 quads in all) | `LifeClock`, salt 0x6.. |
| Combat | `EffectsLayer.gd` (z 50) | muzzle flash; tracer **lines** (every hitscan SHOT, the bombs too); impact puff (IMPACT, projectiles only); death burst (vehicle, building), infantry fade; rupture burst + crater; mine-blast burst | `effects_atlas.svg` quads (burst 80², puff 56², flash 32², 2-3 px outlines) + `draw_line` | own packed ring, `capacity` 128 | **frame clock** `Time.get_ticks_msec`; no variation |
| Projectiles | `ProjectileLayer.gd` (z 40) | shells, rockets | `effects_atlas.svg` SHELL/ROCKET quads | the snapshot's slots | snapshot + alpha |
| Decals | `DecalLayer.gd` (z 1) | building shadows (iso unsorted page); craters from `BuildingCollapse` and ruptures, lifted ones in the sorted world | one `Sprite2D` per crater, `decals/crater.svg` (288x144 at 2x → 144x72), scaled radius/1500 | **none**: one node per crater until the match ends | none |
| Mine scorch | `MineLayer.gd` | scorch = the crater art | packed into its `RuntimeAtlas` | per mine | none |
| Flyer crash | `AirLayer.gd` | `effects.burst_at` where the flyer lands | `EffectsLayer` burst | `EffectsLayer` ring | frame clock |

Not in scope but on the same textures: `GroundFx` (dust, life atlas), `StrikeFx`
(`strike_atlas.svg`), `damage/*.svg` (vehicle scars and loose panels on the iso sorted page via
`IsoAtlas.NEUTRAL_SHEET`).

## Affected modules
| Area | Files | Rows |
| --- | --- | --- |
| Ring and clock | `FxRing.gd` (animated kinds, base anchors, per-quad age/seed), `EffectsLayer.gd` (match time, lifetimes from data), `LifeRegions.gd` | P751, P752 |
| FX page and B looks | new `game/view/FxPage.gd` (`RuntimeAtlas` composition), `AirFx`, `DamageFx`, `CollapseFx`, `PuffFx`, `EffectsLayer`, `ProjectileLayer`, `DecalLayer`, `MineLayer` | P763-P766 |
| A shader | new `game/view/fx_fire.gdshader`, `FxShade.gd` (twin), one additive child item in `AirFx` and in `EffectsLayer`, warm-up under the loading card, `PerfBases` | P770, P771, P773 |
| Bake | `tools/prerender/bake_fx.gd`, `BakeFx*.gd`, `assets/art/models/fx/`, `assets/art/fx/*.png`, the manifest | P760-P762 |
| Bombs and scorches | `EffectsLayer._add_shot`, `_add_impact`, `DecalLayer` scorch ring | P753 |
| CI | `scripts/ci/run-render-tests.sh`, `tests/render/` | P769 |

## Command and data changes
- None in the sim: no Command, no `game/sim` or `native/` file, no `STATE_FORMAT`, no golden. The
  perf suites' hashes are sim hashes and stay.
- View numbers go in `data/life_settings.tres` (not in `defs_hash`). Any `data/**` merge starts
  `balance.yml`, so they come in three rows only:
  - P752: `impact_life_ms` 350 and `blast_life_ms` 600 at today's values;
  - P765: those two at 1600 and 2600;
  - P753: `impact_px` per bomb weapon id, `bomb_crater_milli`, `bomb_crater_slots` 16,
    `scorch_slots` 48, `scorch_fade_marks` 8 (a rank fade; it replaced `scorch_fade_ms`).
  - P764's flipbook lengths go into P765's edit if both are in review together.

## Look per effect (settled)
| Effect | Look | Row |
| --- | --- | --- |
| Damage, collapse and vehicle fire (vehicles at KRITISK only), gas jet, glow | A: `fx_fire.gdshader` in `AirFx`'s additive item; blackbody ramp; 4-octave uint-hash noise (glow: radial ramp) | P770, P771 |
| Smoke, soot, crater smoke, muzzle puff, stack smoke (answer 4) | B: smoke and soot flipbooks, 16 frames, 96 px cells | P762, P764 |
| Collapse dust, shell-hit dust | B: dust flipbook | P762, P764, P765 |
| Burst, rupture, mine blast, flyer crash, bomb blast | A fireball (swells, cools white → red) + B explosion smoke | P765, P773, P753 |
| Crater (collapse, rupture, bomb), shell scorch, mine scorch | B: baked heightfield crater (grid mesh) and scorch on one crater sheet | P761, P766, P753 |
| Sparks, embers, chips, hit flash, muzzle flash, shells | unchanged sprites, packed into the FX page | P763 |

Costs are in ADR 0059 §4 (counted from the spike, not timed):
- flipbooks 2.25 MiB raw (budget 3.4 MiB raw, about 0.9 MiB as ASTC);
- PNG and web/APK about +0.6-0.9 MB;
- +1 call per host.

Frame times come from CI and the phone card only (CLAUDE.md token budget).

## Test plan (what is proven headless)
- **Ring and clock (P751, P752):**
  - frame by age: one-shot clamps, a loop wraps, phase `LifeClock.pick(id, salt, frames)`;
  - same tick and alpha give the same plan;
  - `EffectsLayer` plans the same over 60 paused frames, and its source does not read `Time`;
  - the lifetimes are read from `life_settings.tres`;
  - quads never above the ring;
  - no allocation per frame (`test_effects_layer_frames.gd`'s scan over the touched files).
- **Anchoring (P764, P771, P753; answer 6):**
  - at birth every flame, smoke, soot and dust quad has its base anchor within 1 px of its source
    point (damage point, roof emitter, vehicle `damage` point, ground point of a blast);
  - glow and soot are born on the host's points;
  - checked on every shipped building sheet and on the KRITISK vehicles.
- **FX page (P763):**
  - every region's pixels equal its source;
  - the page is at most 2048x1024;
  - each host batch draws one texture (the tests pinning `LIFE_ART` and `effects_atlas.svg` are
    repointed, not deleted).
- **Bake (P760-P762):**
  - the manifest (hash, bytes, size, the model's hash);
  - flipbooks at most 3.4 MiB raw and PNG at most 1.5 MB;
  - 96 px cells with no ink on the cell edge (scene 4's clipped puff);
  - the base anchors agree with the `FxRegions` table;
  - the crater ground circle at radius 1500 on its anchor;
  - no team-key texel;
  - `scripts/prerender.sh --check` on the pinned image only.
- **Shader (P769-P773):**
  - `FxShade.gd` twin tests (uint hash, ramp);
  - the flame colour rule (at most 25 % of opaque texels in 1.6-45.3°, sat at least 0.30, cores
    yellow-white);
  - a source scan (no `TIME`, no `hint_screen_texture`, fixed loops);
  - `reduced` → no material, SVG fallback sprites;
  - `PerfBases` 20 / 21 / 27 in `test_perf_bases.gd`;
  - CI render test: shader against twin at most 1/255 on Mesa. A runner with no xvfb is a missing
    tool, and the row stops.
- **Bombs and scorches (P753):**
  - a bomb SHOT plans a blast and a crater at the target and no tracer; a rifle keeps its tracer;
  - scorches never above 48, the oldest fading by rank (no slot reused while a mark is strong);
    fog as an IMPACT's.
- **Not headless:** the look (Michael), the phone frame time and the first-use hitch (the phone
  card), the web size (CI's export report).

## Rows
Production lines exclude tests, fixtures and art (CLAUDE.md). **Gate: Michael** is his look
approval on the phone preview before merge: both orientations, zoom 0.75 / 1.0 / 2.0, a burning
base, a KRITISK tank, a collapse, shelling and a bomb run, and no source floating. "lead" is a
preview check with no look change.

| Id | Row | Owner | Depends | ~Lines | Proof/acceptance |
| --- | --- | --- | --- | --- | --- |
| P750 | **Row 0: Michael's route decision.** **Decision done 2026-11-29** (the mix, answers 1-6 in ADR 0059, accepted). In the same PR: the lead's CLAUDE.md Legal/Layout edit (ADR 0059 §7) and the ROADMAP row | Michael, architect, lead | the spike | 0 | ADR 0059 accepted; CLAUDE.md edited by the lead before any FX PNG merges; 1 docs lens |
| P751 | **Animated kinds in `FxRing`**: frame by age (one-shot, loop with phase), base anchor per kind, per-quad age/seed for the vertex colour; today's kinds keep 1 frame, so nothing looks different | touch-ux-dev | P750 | ~120 | ring tests; lead |
| P752 | **`EffectsLayer` on match time**: `LifeClock` in place of `Time.get_ticks_msec`, variant by `LifeClock.mix`; PUFF/BURST lifetimes move from code constants to `life_settings.tres` (`impact_life_ms` 350, `blast_life_ms` 600, unchanged); STYLE.md clock line | touch-ux-dev | P750 (beside P751) | ~140 | pause freezes a burst; same tick, same plan; lead |
| P753 | **Bomb blasts, craters and shell scorches** (answer 3): a SHOT of a weapon with an `impact_px` row draws a blast (P773 fireball + P765 smoke) and lays a crater at the target, no tracer; a shell IMPACT leaves a scorch in `DecalLayer`'s pooled ring (`scorch_slots` 48, the oldest `scorch_fade_marks` fade by rank; flak and hits on flyers leave none; bomb craters in a ring of `bomb_crater_slots`, placed at the landing; marks on relief y-sorted); the data fields | touch-ux-dev | P765, P766, P773 | ~220 | bomb and scorch tests; **anchoring: a blast's fireball and smoke rise from the ground point**; **Gate: Michael** |
| P760 | **FX bake tool**: `tools/prerender/bake_fx.gd`, the raymarched noise volume with a shadow march to the sun on `BakeRig`'s camera and sun, 16 frames, 96 px cells with the base anchor, strip writer, manifest lines, `FxRegions` data, the budget test; written fresh (the spike is not copied) | art-director | P750 (CLAUDE.md edit merged) | ~350 tools | manifest and budget tests on fixtures; `prerender.sh --check` |
| P761 | **Crater and scorch**: heightfield crater on a grid mesh (no polar creases; bowl, thrown rim, scorched pit, debris; up to 3 variants at 192x112) and a shell scorch (64x40) as model data in `assets/art/models/fx/`; one crater sheet; CREDITS row; STYLE.md "Fields" | art-director | P760 | ~80 + art | manifest; ground circle and anchor pins; **Gate: Michael** (craters on grass, sand, a plateau). *Note: 2026-12-01, P761 as built: 288x160 cells at 2x (864x200 sheet, 691 KB raw), over the 192x112 budget because the ground circle stays radius 1500; accepted by the lead, Michael approved the look at this size.* |
| P762 | **Flipbooks**: smoke, soot, dust and explosion smoke, 16 frames each at 96 px cells (2.25 MiB raw, budget 3.4 MiB raw, about 0.9 MiB ASTC; PNG about 0.6-0.9 MB, so the web/APK delta is about the same); no fire, jet, glow or fireball (A); CREDITS row; STYLE.md "Life effects"; the gallery's Life page | art-director | P760 (beside P761) | ~60 + art | manifest, page fit, byte budget, no ink on cell edges; **Gate: Michael** (gallery sheet) |
| P763 | **FX page**: `FxPage.gd` packs the flipbooks with today's life and effects kinds into one texture once per app run (`RuntimeAtlas`); `LifeRegions` gives page regions; `AirFx`, `EffectsLayer`, `ProjectileLayer` draw it (the crater sheet stays `DecalLayer`'s own texture); fixture PNGs until P762 | touch-ux-dev | P751, P760 | ~250 | region-pixel equality; one texture per host batch; lead |
| P764 | **Life rings on flipbooks**: `DamageFx` smoke, soot and crater smoke, `CollapseFx` dust, `PuffFx` muzzle puff, `AirFx` stack smoke (answer 4) on the animated kinds | touch-ux-dev | P762, P763 | ~200 | ring bounds, allocation scan; **anchoring: every smoke and soot puff born at its base on the damage point or roof emitter, soot on the host**; **Gate: Michael** |
| P765 | **Combat smoke on flipbooks**: impact dust and explosion smoke for bursts, ruptures, mine blasts and flyer crashes; flash without outline; `impact_life_ms` 1600 and `blast_life_ms` 2600 in `life_settings.tres`; `capacity` 128 re-checked by the bound test (256 if live effects are overwritten in `perf_bases`) | touch-ux-dev | P752, P762, P763 | ~180 | `EffectsLayer` suites; **Gate: Michael** (the shots include a splash IMPACT burst, ADR 0064 §8, fed by a synthetic event while splash is dormant) |
| P766 | **Craters and scorch from the bake**: `DecalLayer` crater sheet with variant by `LifeClock.pick(id)`, lifted craters as today; `MineLayer` scorch region; `decals/crater.svg` and its CREDITS row deleted once nothing reads it (gallery included) | touch-ux-dev | P761 | ~100 | crater suites, `test_field_art.gd` repointed; **Gate: Michael** |
| P769 | **Render tests run every script**: `run-render-tests.sh` runs each `tests/render/render_*.gd` with the case count it prints, with a floor of the recolour's 9; its shell test | release-engineer | P750 | ~60 scripts | shell test; the recolour job stays green |
| P770 | **Shader foundation**: `fx_fire.gdshader` (`blend_add`; mode, age, seed and alpha from the vertex colour; a `LifeClock.ms` uniform, no `TIME`; uint-hash noise, `highp`), `FxShade.gd` twin, one additive child item in `AirFx` and in `EffectsLayer` (empty until P771/P773), warm-up under the loading card, `reduced` drops the material; `PerfBases` 18 / 19 / 25 → 20 / 21 / 27 and `test_perf_bases.gd` | gameplay-dev | P751, P769 | ~300 | twin and scan tests; render test; lead |
| P771 | **Flames, glow and jet**: damage, collapse and vehicle fire (KRITISK) and the gas jet in the flame branch (blackbody ramp, 4 octaves, flicker on match time), the glow as a radial ramp; render-test cases | gameplay-dev (+ art-director: ramp) | P770, P764 (`AirFx` interaction) | ~200 | twin at most 1/255 (CI); colour rule; **anchoring: every flame's base on its damage point, the glow on the host**; **Gate: Michael** |
| P772 | *Dropped 2026-11-29 (answer 1: smoke is B); id retired* | — | — | 0 | — |
| P773 | **Fireball** in the A shader: the fireball branch (swells, cools white → red) in `EffectsLayer`'s additive item for bursts, ruptures, mine blasts and flyer crashes, over P765's smoke; render-test cases | gameplay-dev | P770, P765 | ~180 | twin at most 1/255; **Gate: Michael** (the shots include a splash IMPACT burst, ADR 0064 §8; ECO1s3 turns splash on only after this gate) |
| P774 | *Dropped 2026-11-29 (answer 1: the baked crater replaces `crater.svg`); id retired* | — | — | 0 | — |
| P780 | **Closed by Michael 2026-12-15** (#1204, #1205; the ROADMAP row is ticked with the numbers: Mesa draw calls 12 / 14 / 14 against 20 / 21 / 27, CI's FX page and web size lines, the Pixel 9a phone cards full and reduced at 59.97 / 60.02 fps with no p95 change from effects; the work_tick gate overshoot of 5.67-5.86 ms against 5.60 is a separate perf row). **Budget proof**: draw calls at most 20 / 21 / 27 on the perf arena; the FX page memory and the web size in CI's report; the phone card with effects full and reduced on Michael's phone; the ROADMAP box | qa-engineer | P753, P771 | ~60 | CI's report; **Gate: Michael** (phone card) |
| P781 | **Close-out**: STYLE.md, dated notes in ADR 0027 §4, ADR 0029 §6, ADR 0053 §1/§2/§6 | architect | P780 | 0 | 1 docs lens |

## Lanes (parallel after P750)
- **T (art-director):** P760, then P761 and P762 in parallel.
- **V (touch-ux-dev):**
  - P751 and P752 in parallel, then P763 (fixtures; it needs P760's format);
  - then P764 and P765 once P762 lands, and P766 once P761 lands. They touch separate files, so
    they can run as three lanes.
- **S (release-engineer, then gameplay-dev):** P769, then P770 (beside lane T). Then P771 after
  P764 and P773 after P765.
  - P771 and P764 both touch `AirFx`/`DamageFx`; P773 and P765 both touch `EffectsLayer`. Each
    pair is merged in that order, with the combined tree verified once.
- **X:** P753 after P765, P766 and P773.
- **Critical path:** P750 → P760 → P762 → P765 → P773 → P753 → P780 → P781.

## Risks
- **Fill on the phone.**
  - A's ALU stays on flames and fireballs, about 0.2 M device px at the worst moment.
  - Fireballs are brief but large, so P780's card checks a bomb run.
  - A session never times it.
- **Shader compile hitch:** Compatibility compiles at first draw. P770 warms the shader under the
  loading card, and the phone card shows what is left.
- **Driver variance:**
  - the render test proves Mesa only;
  - mobile GPUs and browsers are checked by eye at the look gates;
  - `reduced` is the escape hatch;
  - uint arithmetic needs `highp`, which ES 3.0 fragments have.
- **Bake determinism:** stable on the pinned Mesa only. A Mesa move is one re-bake row (ADR 0053
  §5).
- **Flipbook stepping:** a 2 s puff shows each of its 16 frames for 125 ms. Crossfading is a
  second quad and is not planned; it is Michael's call at P764's gate.
- **Readability:**
  - orange flames near Karmin red (capped by answer 2);
  - darker, longer smoke (2.6 s blasts) over units;
  - the gates check zoom 0.75 and fog-dimmed tiles.
- **Pitfalls:**
  - every `data/**` merge starts `balance.yml`;
  - `PerfBases` pins the draw calls in code (P770 owns the move);
  - `run-render-tests.sh` hard-codes one script (P769).

## Decisions for Michael
All answered 2026-11-29 (ADR 0059, "Michael's answers"). Nothing is open; the look gates remain.
