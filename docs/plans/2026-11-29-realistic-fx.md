# Plan: realistic fire, smoke, explosions and craters

Date: 2026-11-29. Author: architect, on branch `claude/fx-plan` (base `main` at e6b2c8b9). Rows
P750-P781.

Decision: `docs/adr/0059-realistic-fx.md`, **proposed (draft, waits for Michael's route pick)**.
The look spike (`claude/fx1-spike`, throwaway, another lane) shows route A (code-only canvas
shaders) and route B (flipbooks baked by `tools/prerender`). Rows marked **settle after spike**
are fixed in P750.

Michael (2026-11-29, relayed by the lead): fire and smoke look too cartoonish when something burns,
and so do impact sites and craters after bombs.

## Goal
Burning buildings and vehicles, explosions, impacts and craters look realistic and lit like the
pre-rendered buildings, with no sim change. The budgets hold: 150 units at 60 fps on the 2021
phone, draw calls 18 / 19 / 25, the sorted atlas page untouched, and the web build at most +2 MB.
Phase 5 polish. Proposed ROADMAP row (the lead adds it in P750): "Realistic fire, smoke,
explosions and craters (ADR 0059), Michael's look check per row".

Scope guard (to the lead's follow-up list): superweapon looks (`StrikeFx`), dust and track marks
(`GroundFx`), vehicle scar overlays (`damage/*`), tracers of real hitscan weapons, sound.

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
| Ring and clock | `FxRing.gd` (animated kinds, per-quad age/seed), `EffectsLayer.gd` (match time), `LifeRegions.gd` | P751, P752 |
| FX page (B, mix) | new `game/view/FxPage.gd` (`RuntimeAtlas` composition), `AirFx`, `EffectsLayer`, `ProjectileLayer`, `DecalLayer`, `MineLayer` | P763-P766 |
| Shaders (A, mix) | new `game/view/fx_uber.gdshader`, `FxShade.gd` (twin), `FxNoise.gd`; loading-card warm-up in `MatchRunner`'s start path | P770-P773 |
| Bake (B, mix) | `tools/prerender/bake_fx.gd`, `BakeFx*.gd`, `assets/art/models/fx/`, `assets/art/fx/*.png`, the manifest | P760-P762 |
| Bombs (Q3) | `EffectsLayer._add_shot`, `DecalLayer` scorch ring | P753 |
| CI | `scripts/ci/run-render-tests.sh`, `tests/render/` | P769 |

## Command and data changes
- None in the sim: no Command, no `game/sim` or `native/` file, no `STATE_FORMAT`, no golden. The
  perf suites' hashes are sim hashes and stay.
- View numbers go in `data/life_settings.tres` (not in `defs_hash`): flipbook lengths, the bomb
  `impact_px`/`scorch_milli` per weapon id, `scorch_slots`. Any `data/**` merge starts
  `balance.yml`, so the edits are batched into P764 and P753.

## Route per effect
| Effect | Route A (shader) | Route B (flipbook) | Mix (recommended) |
| --- | --- | --- | --- |
| Damage/collapse/vehicle fire, jet | fire branch: 2 noise taps, mask, blackbody ramp | fire 2 x 16 loop, jet 8 | **A** |
| Glow | sprite, ramp tint | sprite (or premult core) | sprite |
| Smoke, soot, crater smoke, muzzle puff, stack smoke | smoke branch, sun-lit noise normal | smoke 3 x 16 one-shot; soot = smoke x modulate | **B** |
| Collapse dust | smoke branch | dust 2 x 12 | **B** |
| Burst, rupture, mine blast, flyer crash, (bomb) | explosion branch | explosion 2 x 16 at 96² | **B** |
| Impact puff | smoke branch | impact 2 x 12 | **B** |
| Crater, scorch | SVG repaint (no code-only crater; lifted craters cannot take a material) | crater model 3 variants, scorch 3 | **B** |
| Sparks, embers, chips, flash, shells | unchanged sprites (passthrough) | unchanged, packed into the FX page | unchanged |

Costs, budgets and the reasons are in ADR 0059 §5 and §4. In short: B and the mix add +0 calls,
about 1.0-1.6 MB to the web build and APK, and an own 2048x1024 page. A adds +0 calls (with the
uber material), about 10 KB, and 30-60 ALU on fire and smoke fragments (worst ~1.6 M fragments a
frame on a 2400x1080 phone). The frame times come from CI and the phone card only (CLAUDE.md token
budget: no timing runs in a session).

## Test plan (what is proven headless)
- **Ring and clock (P751, P752):**
  - flipbook frame-by-age: one-shot clamps at the last frame, a loop wraps, the phase is
    `LifeClock.pick(id, salt, frames)`, a variant is today's look;
  - same tick + alpha → same plan;
  - `EffectsLayer` plans the same in a pause over 60 frames, and its source does not read `Time`
    (the purity scan widened);
  - quads never above the ring, no allocation per frame (`test_effects_layer_frames.gd`'s scan
    over the touched files).
- **FX page (P763):**
  - every region's pixels equal to its source (the SVG raster or the PNG);
  - the page at most 2048x1024;
  - each layer draws one texture (the tests that pin `LIFE_ART` and `effects_atlas.svg` are
    repointed, not deleted).
- **Bake (P760-P762):**
  - the manifest (hash, bytes, size, the model's hash); PNG total at most 2 MB;
  - frame canvases and anchors equal the `FxRegions` table;
  - the crater ground circle at radius 1500 at the anchor;
  - the flame colour rule (question 2): at most 25 % of opaque flame texels in 1.6-45.3°, sat
    at least 0.30, or none if Q2 is B;
  - no team-key texel; `scripts/prerender.sh --check` on the pinned image only.
- **Shaders (P769-P773):**
  - `FxShade.gd` twin unit tests (ramp, sun term, noise lookup);
  - a source scan: no `TIME`, no `hint_screen_texture`, no `sin`-hash, fixed loops;
  - `FxNoise` digest (made from `LifeClock.mix`);
  - `reduced` → no material.
  - CI render test: passthrough against no material 0/255, and the shader against the twin at
    most 1/255 per channel on nearest-sampled fixtures (ADR 0053 §9's method). A runner with no
    xvfb is a missing tool: the row stops.
- **Bombs (P753):**
  - a bomb SHOT plans an explosion at the target and no tracer; a rifle still plans its tracer;
  - scorches never above `scorch_slots`, the oldest replaced; fog rules as an IMPACT's.
- **Not headless:** the look (Michael on the phone preview, every look row), the phone frame
  time and the first-use shader hitch (the phone card, CI), web size (CI's export report).

## Rows
Production lines exclude tests, fixtures and art (CLAUDE.md). **Gate: Michael** means his look
approval on the phone preview before merge (both orientations, zoom 0.75 / 1.0 / 2.0, a burning
base, a collapse, a bomb run). "lead" means a preview check by the lead, with no look change.

| Id | Row | Owner | Depends | ~Lines | Proof/acceptance |
| --- | --- | --- | --- | --- | --- |
| P750 | **Row 0: Michael's route decision** from the spike (A / B / mix) and questions 2-4; the architect records the answers in ADR 0059 (accepted) and settles the marked rows; if B or mix, the lead edits CLAUDE.md Legal/Layout (ADR 0059 §7) and adds the ROADMAP row | Michael, architect, lead | the spike, this plan | 0 | ADR 0059 accepted; CLAUDE.md edited before any FX PNG merges; 1 docs lens |
| P751 | **Animated kinds in `FxRing`**: frame by age (one-shot, loop with phase), variant kept; per-quad age fraction and seed accessors (for the shader's vertex colour); every kind of today has 1 animated frame, so nothing looks different | touch-ux-dev | P750 | ~120 | ring tests above; look unchanged (lead) |
| P752 | **`EffectsLayer` on match time**: `LifeClock` in place of `Time.get_ticks_msec`, variant by `LifeClock.mix` of the event; STYLE.md "Combat effects" clock line; purity scan covers `EffectsLayer` | touch-ux-dev | P750 (beside P751) | ~120 | pause freezes a burst; same tick, same plan; lead |
| P753 | **Bomb impacts** (only if Q3 is yes): a SHOT of a weapon with an `impact_px` row draws an explosion at the target, no tracer; `DecalLayer` scorch ring (`scorch_slots` 48, pooled sprites, oldest replaced), fog as an IMPACT; the data fields in `life_settings.tres`; **settle after spike** (the art comes from P762/P761 or P773/P774) | touch-ux-dev | P752, P765 or P773, P766 or P774 | ~200 | bomb tests above; HOW_TO_PLAY untouched (no control); **Gate: Michael** |
| P760 | **FX bake tool** (B, mix): `tools/prerender/bake_fx.gd`, our own raymarched density volume on Godot noise, `BakeRig` sun and fill, strip writer, manifest lines, `FxRegions` data, the FX budget test; written fresh (the spike is not copied); **settle after spike** (method, frame rate) | art-director | P750 = B or mix, CLAUDE.md edit | ~350 tools | manifest and budget tests on fixtures; `prerender.sh --check` on the pinned image |
| P761 | **Crater and scorch** (B, mix): `assets/art/models/fx/crater_detail.tres` (3 variants), 3 scorches, baked PNGs, CREDITS row, STYLE.md "Fields" | art-director | P760 | ~80 + art | manifest; ground circle and anchor pins; **Gate: Michael** (sheet: craters on grass, sand, a plateau) |
| P762 | **Flipbooks** (B, mix): smoke, explosion, impact, collapse dust (fire and jet only if all-B); CREDITS row; STYLE.md "Life effects"; the gallery's Life page; **settle after spike** (sizes, counts, premult core) | art-director | P760 (beside P761) | ~60 + art | manifest, page fit, PNG at most 2 MB, colour rule; **Gate: Michael** (gallery sheet) |
| P763 | **FX page**: `FxPage.gd` packs the flipbooks with today's life and effects kinds into one texture once per app run (`RuntimeAtlas`); `LifeRegions` gives page regions; `AirFx`, `EffectsLayer`, `ProjectileLayer` draw it; fixture PNGs until P762 | touch-ux-dev | P751, P760 | ~250 | region-pixel equality; one texture per layer; look unchanged (lead) |
| P764 | **The life rings on flipbooks**: `DamageFx`, `CollapseFx`, `PuffFx` and ambient smoke use the animated smoke and dust (soot = smoke x modulate); `life_settings.tres` lengths (the one data edit) | touch-ux-dev | P762, P763 | ~200 | ring bounds, allocation scan; **Gate: Michael** |
| P765 | **Combat effects on flipbooks**: burst, rupture, mine blast, flyer crash, impact puff; flash without outline | touch-ux-dev | P752, P762, P763 | ~180 | `EffectsLayer` suites; **Gate: Michael** |
| P766 | **Craters and scorch from the bake**: `DecalLayer` crater sheet with variant by `LifeClock.pick(id)`, lifted craters as today; `MineLayer` scorch region | touch-ux-dev | P761 | ~100 | crater suites, `test_field_art.gd` repointed; **Gate: Michael** |
| P769 | **Render tests run every script**: `run-render-tests.sh` runs each `tests/render/render_*.gd` with the case count it prints, with a floor of the recolour's 9; its shell test | release-engineer | P750 = A or mix | ~60 scripts | `test-*.sh`-style shell test; the recolour job stays green |
| P770 | **Shader foundation** (A, mix): `fx_uber.gdshader` (passthrough branch, mode/age/seed from the vertex colour, a match-time uniform), `FxNoise.gd` (128² from `LifeClock.mix`), `FxShade.gd` twin, warm-up under the loading card, `reduced` drops the material; **settle after spike** (uber vs per-pass, noise size) | gameplay-dev | P751, P769 | ~300 | twin and scan tests; render test passthrough 0/255; look unchanged (lead) |
| P771 | **Fire shader**: the flame branch (blackbody ramp, flicker, size from age) for damage, collapse and vehicle fire and the jet in `AirFx`; the render test cases | gameplay-dev (+ art-director: ramp) | P770 | ~200 | twin at most 1/255 (CI); colour rule; **Gate: Michael** |
| P772 | **Smoke shader** (A only): sun-lit noise for the CLOUD pass and `EffectsLayer` puffs | gameplay-dev | P770, P752 | ~200 | as P771; **Gate: Michael** |
| P773 | **Explosion shader** (A only): burst, rupture, mine, flyer crash in `EffectsLayer`'s material | gameplay-dev | P770, P752 | ~220 | as P771; **Gate: Michael** |
| P774 | **Crater SVG repaint** (A only): `decals/crater.svg` without outlines, more tonal steps, scorch variants | art-director | P750 | art | `test_field_art.gd`; **Gate: Michael** |
| P780 | **Budget proof**: `PerfBases` 18 / 19 / 25 checked (expected unchanged), the FX page memory and web size in CI's report, the phone card with effects full and reduced on Michael's phone; the ROADMAP box | qa-engineer | the last look row | ~60 | CI's report; **Gate: Michael** (phone card) |
| P781 | **Close-out**: STYLE.md, dated notes in ADR 0027 §4, ADR 0029 §6, ADR 0053 §1/§2/§6; ADR 0059 status | architect | P780 | 0 | 1 docs lens |

**Row sets by route:**
- Mix: P750-P753, P760-P766 (no fire in P762), P769-P771, P780, P781.
- All-B: drop P769-P774 and add fire and jet to P762/P764.
- All-A: P750-P753, P769-P774, P780, P781.

## Lanes (parallel after P750)
- **T (art-director):** P760 → P761 ∥ P762.
- **V (touch-ux-dev):** P751 ∥ P752 → P763 (fixtures; needs P760's format) → P764, P765, P766
  as their art lands. These touch separate files (rings, `EffectsLayer`, `DecalLayer`), so they
  can run as three lanes.
- **S (release-engineer → gameplay-dev):** P769 → P770 → P771.
  - P771 and P764 both touch `AirFx`/`DamageFx`. Verify the combined tree once before merging
    both, with one read-only interaction review.
- **X:** P753 after Q3 and its art row.
- Critical path (mix): P750 → P760 → P762 → P764 → P780 → P781.

## Risks
- **Fill on the phone (A):** big overlapping smoke at zoom 2.0 is the worst case. This is why the
  mix keeps smoke baked. P780's card is the proof; a session never times it.
- **Shader compile hitch (A, mix):** Compatibility compiles at first draw; P770 warms it under
  the loading card. The spike and the phone card show what is left.
- **Driver variance (A):** the render test proves Mesa only. Mobile GPUs and browsers are
  checked by eye in the look gates. `reduced` is the escape hatch.
- **Bake determinism (B):** bytes are stable on the pinned Mesa only. A Mesa move is one re-bake
  row (ADR 0053 §5), never a red CI.
- **Readability:** realistic orange fire near Karmin red (question 2), and darker smoke hiding
  units. The look gates check zoom 0.75 and fog-dimmed tiles.
- **Loops (B fire):** a 16-frame flame loop can read as a loop. This is why the mix keeps fire in
  code; all-B relies on phase and variants.
- **Scope:** a bomb impact is a new look, not a fix (Q3). Superweapons and dust stay out.
- **Pitfalls:**
  - Every `data/**` merge starts `balance.yml`.
  - `PerfBases` pins draw calls in code, so a forecast change needs its owning row (P780).
  - `run-render-tests.sh` hard-codes one script (P769).

## Decisions for Michael
The four questions of ADR 0059:
1. **Route:** the mix (recommended), with all-B as the fallback if the spike's baked fire holds
   up.
2. **Flame colour:** realistic orange in the outer flame, capped, with yellow-white cores
   (recommended).
3. **Bomb impacts and scorches:** recommended yes.
4. **Ambient stack smoke on the new smoke:** recommended yes.
