# ADR 0059: Realistic fire, smoke, explosions and craters

**In short, for Michael:** fire, smoke, explosions and craters stop looking like cartoons. You pick
how from the look spike: **A**, effects drawn by small GPU programs (shaders) with no new pictures;
**B**, effects rendered once on the developer machine by the same 3D tool that renders the
buildings, so they share the buildings' sunlight; or a **mix**. The recommendation is the mix:
pre-rendered smoke, explosions and craters, and shader flames. It adds about 1.0-1.4 MB to the
download and no draw calls, and the game logic is not touched. You approve the look of each step
on the phone preview before it is merged.

Status: **proposed (draft, waits for Michael's route pick)**, 2026-11-29. Written by the
architect on branch `claude/fx-plan` (base `main` at e6b2c8b9). Plan:
`docs/plans/2026-11-29-realistic-fx.md` (rows P750-P781). The look spike (branch
`claude/fx1-spike`, throwaway) shows both routes; rows marked "settle after spike" in the plan are
fixed when Michael answers.

On acceptance it amends, by dated notes (the accepted texts stay):
- ADR 0053 §1, §2 and §6 (route B or the mix): scope widened from terrain and buildings to effect
  flipbooks and crater/scorch decals. The CLAUDE.md Legal and Layout lines change too (§7 here).
- ADR 0027 §4, "Colours" (flames hue at least 46°), if question 2 is A.
- ADR 0029 §6 (additive rejected) only for the emissive core of §3 here, at 0 extra calls.
- STYLE.md "Combat effects" (the frame clock, outlines) and "Life effects".

## Context
Michael (2026-11-29, relayed by the lead): fire and smoke look too cartoonish when something
burns, and so do impact sites and craters after bombs. The causes, from the code and art:
- **Flat outlined sprites, no light.** `fx/effects_atlas.svg` (burst 80², puff 56², flash 32²
  texels) has 2-3 px `#1C2127` outlines (STYLE.md "Combat effects"); `fx/life_atlas.svg` smoke
  42x38 (3 frames), fire 26x34 (3) are variants picked at birth (`FxRing.add`: `look % frames`),
  so a puff only grows, rises and fades. Terrain and buildings are lit bakes now (ADR 0053).
- **Bombs have no impact.** `drillhead_bombs`/`sunfall_bombs` have `projectile_speed = 0`, so
  `EffectsLayer._add_shot` draws a hitscan **tracer line** and a muzzle flash: no puff, burst or
  crater (only `HitFx` on a building). Craters come from collapses (`BuildingCollapse` →
  `DecalLayer.add_crater`), ruptures (`EffectsLayer._add_ruptures`) and mines (`MineLayer`).
- **Two clocks.** The life rings in `AirFx` run on `LifeClock` and vary by `LifeClock.mix`;
  `EffectsLayer` runs on `Time.get_ticks_msec` (a burst fades on in a pause) and never varies.
- **Budgets.** FX textures are their own, not on the iso page; the sorted page has about 48 rows
  left under 3584 (PR #790), so they stay off it. Draw calls are pinned at 18 / 19 / 25
  (`PerfBases`); GLES3/WebGL2 only guarantee 2048 px textures (PR #790).

## Decision
### 1. View and art only
- No change in `game/sim`, `native/`, Commands, `STATE_FORMAT`, hashes or balance data.
- `FxRing` pools, ring sizes (`data/life_settings.tres`), `LifeClock` timing and
  `LifeClock.mix`/`pick` variation stay; no `randi`/`randf`/`Time` in life files
  (`test_life_purity.gd`). Only the look and the frame per quad change: `FxRing` gains animated
  kinds, frame = f(age on match time), a loop's phase from `LifeClock.pick`.
- `EffectsLayer` moves to match time (`LifeClock`) and picks variants by `LifeClock.mix(event)`,
  so pause freezes every effect and a tick draws the same plan on every device.
- Every layer keeps drawing from **one texture** in one `_draw` (ADR 0027 §9).

### 2. Route A: code-only canvas shaders
- One **uber material per layer** (`AirFx`, `EffectsLayer`). Per-effect materials would need a
  canvas item each, +4 to +5 calls. One per layer costs **+0 calls**: `AirFx` and `EffectsLayer`
  are already one item each, and a material only costs a call where it splits a batch.
- Per-quad mode, age and seed ride in the vertex colour (canvas shaders have no instance
  uniforms). A passthrough branch reproduces today's `texture x modulate` exactly (sparks,
  chips, tracers).
- **No `TIME`.** One uniform per layer per frame carries `LifeClock.ms`. There is no
  `hint_screen_texture`, and no `sin`-hash noise, which breaks at mediump. Noise comes from a
  128x128 RGBA texture made at load from `LifeClock.mix` (no file), and loops are fixed length
  (GLSL ES 3.00 / WebGL2).
- Fire: two scrolling noise taps, a teardrop mask and a blackbody ramp. Smoke: noise density plus
  a normal from its gradient, lit by the bake sun (`BakeRig.sun_grid()`'s formula, held equal by
  a test). Explosion: a growing noise ball on the fire ramp, then smoke.
- Craters: no credible code-only crater. A **lifted** crater sits in the sorted world, where ADR
  0053 forbids a runtime material. Route A therefore repaints `decals/crater.svg` (no outline,
  more tonal steps).
- Both materials are warmed under the loading card (Compatibility compiles at first draw).
  `reduced` removes the material, so today's sprites are drawn: a cheap path and a fallback.

### 3. Route B: flipbooks baked by `tools/prerender`
- **Bake.** A bake scene in `tools/prerender` (Forward+, pinned lavapipe, ADR 0053 §5) renders
  our own raymarched density volumes. They are driven by Godot built-in noise with our parameters
  and lit by `BakeRig`'s sun and fill. The bake writes strips for smoke (soot = smoke x dark
  modulate), fire, jet, explosion, impact and collapse dust, plus an in-repo crater model
  (`assets/art/models/fx/crater_detail.tres`, 3 variants) and scorches. The PNGs are straight
  alpha, listed in the manifest, and CI never re-renders them.
- **FX page.** At load (once per app run), `RuntimeAtlas` packs the flipbooks with the kinds
  still drawn from `life_atlas.svg` and `effects_atlas.svg` into one page of at most 2048 x 1024.
  `AirFx`, `EffectsLayer` and `ProjectileLayer` each still draw one texture: **+0 calls**, no
  material. The SVG stays the source of the small sprites. Craters are one crater sheet: still
  one call.
- Emissive cores (settle after spike): a premultiplied page with one `CanvasItemMaterial`
  (premultiplied blend) per layer gives fire and flashes an additive core. It costs 0 extra
  calls, which removes ADR 0029 §6's reason for rejecting additive.

### 4. Recommended: the mix
B for smoke, soot, impacts, explosions, collapse dust, craters and scorches; A for flames only
(damage, collapse and vehicle fire, the gas jet), in `AirFx`'s uber material with passthrough for
everything else. If the spike's baked fire reads as well at zoom 1.0-2.0, go **all-B** instead
(no shader, no new render test).

### 5. Budgets (estimates; RGBA8, lossless import, no mipmaps; timings come from CI and the phone card only)
| | Today | A | B | Mix |
| --- | --- | --- | --- | --- |
| FX texels (VRAM) | life 276x268, effects 176x84, crater 144x72 (~0.4 MB) | + noise 64 KB | ~0.99 M texels (~4.0 MB) in a 2048x1024 page (8 MB allocated) | ~0.94 M, same page |
| PNG on disk / web + APK delta | SVG 38 KB | ~+10 KB | ~+1.0-1.6 MB (cap +2 MB, outside ADR 0053's +10 MB) | ~+1.0-1.4 MB |
| Draw calls (18 / 19 / 25) | — | +0 (uber); per-effect materials +4-5 | +0 | +0 |
| Distinct materials | 0 in FX | 2 (AirFx, EffectsLayer) | 0 (or 1 premult per layer) | 1 (AirFx) |
| Fragment work, worst | ~0.7 M base px in AirFx (~1.6 M on a 2400x1080 phone), 1 tap | + 30-60 ALU and 2-4 taps on fire and smoke | 1 tap, as today | + ~30 ALU on flames only (~0.35 M fragments) |
| Iso atlas page (3584) | untouched | untouched | untouched (own page) | untouched |

Flipbook sizes (settle after spike): smoke 3 x 16 x 64x64, fire 2 x 16 x 32x48, jet 8 x 48x24,
explosion 2 x 16 x 96x96, impact 2 x 12 x 64x64, dust 2 x 12 x 96x64, crater 3 x 288x144, scorch
3 x 128x64.

### 6. Reduced effects, Compatibility, WebGL2
- `reduced` (`MenuPrefs.reduced_effects()` → `LifeSettings.reduced` at match start) keeps ADR
  0027's meaning (ambient dropped; damage smoke, fire and collapse kept). Route A also drops the
  materials; route B needs nothing (a flipbook frame costs what a still costs).
- Compatibility only (GLES3, WebGL2): no texture over 2048 px, no screen reads, no compute.

### 7. Legal
- Shaders, bake scenes and builders are our code (MIT), written here. No code is copied from
  Shadertoy (default licence CC BY-NC-SA), tutorials or any game. The fbm noise and the Planck
  ramp are textbook maths.
- The flipbook PNGs and the crater model are ours, all rights reserved (ADR 0046). There is one
  CREDITS row per group ("rendered by tools/prerender from ..."). No look from other games: no
  mushroom cloud, no signature explosion shapes.
- Route B or the mix needs **Michael's yes and a lead edit of CLAUDE.md** (agents cannot edit it).
  - Legal: "PNG for terrain and buildings" → "PNG for terrain, buildings, effect flipbooks and
    crater/scorch decals pre-rendered by `tools/prerender/` from our own in-repo 3D models and
    Godot built-in noise (ADR 0053, ADR 0059)".
  - Layout: `tools/prerender/` also bakes the effects.
  - This must land before any FX PNG merges.

### 8. Tests
- **Headless (gdUnit4):**
  - flipbook frame-by-age (one-shot clamps, loops wrap, phase by `pick`);
  - ring bounds and no allocation per frame (the existing scans);
  - one texture per layer;
  - `EffectsLayer` frozen in a pause;
  - B: the manifest (hash, bytes, size), the page fit at most 2048x1024, PNG at most 2 MB, and
    each FX page region equal to its source pixels;
  - the flame colour rule of question 2.
- **CI render test** (A or mix, ADR 0053 §9's model), in `run-render-tests.sh`:
  - passthrough against no material, 0/255;
  - the shader against its GDScript twin `FxShade.gd` on fixtures with nearest-sampled noise, at
    most 1/255.
- **Not headless:** the look (Michael, every look row), the phone frame time (the phone card),
  the first-use shader hitch (the phone).

## Consequences
- Effects share the buildings' light (B) or gain continuous motion (A); pause freezes them all.
- B adds a third bake class, about 1-1.6 MB, and FX re-bakes on a Mesa move. A adds a shader/twin
  pair, a CI-only proof and an unmeasured device-GPU cost. The mix pays a little of each.

## Alternatives considered
- **`GPUParticles2D`/`CPUParticles2D`:** nodes and calls per emitter; break ADR 0027 §3's
  pooled one-ring layers. **Per-effect materials:** +4-5 calls. **FX on the iso page:** 48 rows
  left. **Figma AI or hand-SVG flipbooks:** no shared sun, many frames by hand. All rejected.
- **VRAM compression (ETC2/ASTC):** bands soft alpha, the web needs other formats; a lever only.

## Questions for Michael
1. **Route:** A, B, or the mix (recommended: mix; all-B if the spike's baked fire holds up).
2. **Flame colour:** A, allow realistic orange-red in the outer flame, with at most 25 % of a
   flame's opaque texels in the 1.6-45.3° band and yellow-white cores (recommended), or B, keep
   ADR 0027 §4's hue of at least 46°. The computer's default team colour, Karmin, is red.
3. **Bombs:** a bomb's SHOT draws an explosion at the target instead of the tracer, plus a
   pooled scorch decal (cap 48)? Recommended yes (plan row P753).
4. **Ambient stack smoke** uses the new smoke too (recommended yes, it is the same kind).
