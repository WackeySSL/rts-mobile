# ADR 0059: Realistic fire, smoke, explosions and craters

**In short, for Michael:** fire, smoke, explosions and craters stop looking like cartoons. Smoke,
soot and dust are rendered once by the same 3D tool and sun as the buildings (route B). Flames,
glow, the gas jet and fireballs are drawn live by small GPU programs (route A). Craters and shell
scorch marks are baked 3D decals. Bombs get a blast and a crater. Every flame and smoke column
stands on the building or vehicle it comes from. The game logic is not touched. The download grows
by about 0.6-0.9 MB, and the draw calls go from 18 / 19 / 25 to at most 20 / 21 / 27. You approve
the look of each step on the phone preview before it is merged.

Status: **accepted, 2026-11-29** (Michael's answers below, after the FX1 spike clips on
`claude/fx1-spike-proof` at 5445d8b3, relayed by the lead in P750). Written by the architect on
branch `claude/fx-plan`. Plan: `docs/plans/2026-11-29-realistic-fx.md` (rows P750-P781).

It amends, by dated notes in P781 (the accepted texts stay):
- ADR 0053 §1, §2 and §6: the scope widens from terrain and buildings to effect flipbooks (smoke,
  soot, dust) and crater/scorch decals. The CLAUDE.md Legal and Layout edit is the lead's, in the
  P750 PR (§7).
- ADR 0027 §4, "Colours": flames may be realistic orange (answer 2).
- ADR 0029 §6 (additive rejected): additive is allowed for the A item of §2, at +1 call per host.
- STYLE.md "Combat effects" (the frame clock, the outlines, the 350 / 600 ms lifetimes) and "Life
  effects".

## Michael's answers (2026-11-29)
1. **Route: the mix.**
   - B (baked flipbooks) for smoke, soot and dust, including explosion smoke and collapse dust.
   - A (shaders) for flames, glow, the gas jet and fireballs: "B's baked fireball reads as a dull
     dark ball".
   - The baked 3D crater and shell scorch replace `decals/crater.svg`.
2. **Flame colour: realistic orange.** The outer flame is orange-red and the core yellow-white. At
   most 25 % of a flame's opaque texels fall in the 1.6-45.3° hue band (sat at least 0.30). This
   amends ADR 0027 §4's rule of at least 46° for flames.
3. **Bombs: yes.** A bomb draws a blast and leaves a crater at its target. Shells leave scorch
   marks, at most 48, and the oldest fades.
4. **Stack smoke** uses the new smoke (the architect's recommendation). Michael sees it at the
   look gate.
5. **Also decided:**
   - `EffectsLayer`'s hit and blast lifetimes go to about 1.6 s and 2.6 s (from 0.35 and 0.6 s).
   - B flipbook cells are 96 px (64 clips the scene-4 puff).
   - No burning wreck (the sim removes dead vehicles); vehicles burn at KRITISK only, as today.
6. **Scene-1 note:** "B looks best, but it looks like it floats above the building". So every
   flame and smoke source is anchored at its base on the damage point or roof, with its glow and
   soot on the host (an acceptance criterion of P753, P764 and P771).

## Context
Michael asked on 2026-11-29: fire, smoke, impacts and craters after bombs look too cartoonish.
The causes, from the code and the art:
- **Flat outlined sprites, no light.**
  - `fx/effects_atlas.svg` (burst 80², puff 56², flash 32²) has 2-3 px `#1C2127` outlines.
  - In `fx/life_atlas.svg`, smoke (42x38, 3 frames) and fire (26x34, 3 frames) are variants picked
    at birth (`FxRing.add`), so a puff only grows, rises and fades.
  - Terrain and buildings are lit bakes now (ADR 0053).
- **Bombs have no impact.** `drillhead_bombs` and `sunfall_bombs` have `projectile_speed = 0`, so
  `EffectsLayer._add_shot` draws a hitscan tracer line and a muzzle flash, and no crater.
- **Two clocks.**
  - The rings in `AirFx` run on `LifeClock` and vary by `LifeClock.mix`.
  - `EffectsLayer` runs on `Time.get_ticks_msec` and never varies.
- **Budgets.**
  - The effect textures are not on the iso page, whose sorted page has about 48 rows left under
    3584 (PR #790).
  - The draw calls are pinned at 18 / 19 / 25 (`PerfBases`).
  - GLES3/WebGL2 guarantee only 2048 px textures.

## Decision
### 1. View and art only
- No change in `game/sim`, `native/`, Commands, `STATE_FORMAT`, hashes or balance data.
- `FxRing` pools, ring sizes, `LifeClock` timing and `LifeClock.mix`/`pick` variation stay. No
  `randi`, `randf` or `Time` in life files. `FxRing` gains animated kinds: the frame follows the
  age on match time, and a loop takes its phase from `LifeClock.pick`.
- `EffectsLayer` moves to `LifeClock` and picks its variants by `LifeClock.mix(event)`, so a pause
  freezes every effect. Its lifetimes move into `data/life_settings.tres`: today's values in P752,
  then 1.6 s and 2.6 s with the new look in P765.
- **Anchoring (answer 6):**
  - A flame's or a puff's anchor is its base, born on the damage point, roof emitter or ground
    point, not the cell centre.
  - Glow and soot are born on the host. A blast's fireball and smoke rise from the ground point.

### 2. A: one additive shader item per host (flames, glow, jet, fireballs)
- `AirFx` and `EffectsLayer` each get one child canvas item with `fx_fire.gdshader`
  (`blend_add`). It draws the flames, glow and jet in `AirFx`, and the fireballs of bursts,
  ruptures, mine blasts, flyer crashes and bombs in `EffectsLayer`.
- Everything else stays in the host's one-texture batch. That is **+1 call per host, +2 in all**:
  18 / 19 / 25 → 20 / 21 / 27, pinned by P770 in `PerfBases`. The spike's two items per host
  (+4) are avoided by the FX page (§3).
- Per-quad mode, age, seed and alpha ride in the vertex colour (the spike's method).
- The noise is domain-warped uint-hash value noise, `highp`, with 4 octaves for flames and
  fireballs only, as the spike compiled and ran on opengl3. The glow is a radial ramp with no
  noise. The shader reads no texture.
- **No `TIME`:** one uniform per frame carries `LifeClock.ms`. No `hint_screen_texture`, fixed
  loops, GLSL ES 3.00.
- The blackbody ramp runs white-yellow core → orange → deep red → gone. A fireball swells and
  cools white → red, and its smoke is B's.
- The material is warmed under the loading card. `reduced` removes it, and today's SVG fire, glow
  and burst sprites (kept on the FX page) are drawn instead.

### 3. B: flipbooks and decals baked by `tools/prerender`
- **The bake:**
  - The spike's method, rewritten: a raymarched noise volume with a shadow march to the sun, on
    the buildings' rig (orthographic iso camera, sun direction, colour, energy; Forward+ on the
    pinned lavapipe, ADR 0053 §5).
  - 16 frames a kind, in 96 px cells: smoke, soot, dust and explosion smoke.
  - The PNGs are straight alpha and in the manifest; CI never re-renders them.
- **Decals:** a heightfield crater (bowl, thrown rim, scorched pit, debris) on a grid mesh (the
  spike's polar mesh creased) and a shell scorch, both lit by the rig. They replace
  `decals/crater.svg`, including `MineLayer`'s scorch, on one crater sheet.
- **The FX page:** at load (once per app run), `RuntimeAtlas` packs the flipbooks with the kinds
  still drawn from `life_atlas.svg` and `effects_atlas.svg` into one page of at most 2048 x 1024.
  The host batch stays one texture (+0), and the SVG stays the source of the small sprites.

### 4. Budgets (counted, not timed; timings come from CI and the phone card only)
| | Today | The mix |
| --- | --- | --- |
| Flipbooks (VRAM) | — | 4 kinds x 16 x 96² = 2.25 MiB raw; budget **3.4 MiB raw** (about 0.9 MiB as ASTC 4x4, a lever only), lossless import, no mipmaps |
| Decals | `crater.svg` 144x72 | crater 192x112 (86 KB raw) per variant, scorch 64x40 (10 KB) |
| PNG on disk / web + APK delta | SVG 38 KB | about +0.6-0.9 MB (the spike's 1.5 MiB raw → 387 KB ratio), cap +1.5 MB |
| Draw calls | 18 / 19 / 25 | at most 20 / 21 / 27 |
| Fill, worst (8 KRITISK, zoom 1; spike counts) | 0.48 M device px, 1 fetch each | soot about 0.8 M px at 1 fetch; flames about 0.2 M px at about 700 ALU (about 8 G ops/s at 60 fps, roughly 2-6 % of a 2021 mid-range GPU); glow 0.17 M px, a radial ramp with no noise |
| Iso atlas page (3584) | untouched | untouched (own page) |

Note (2026-12-01): P761 as built: 288x160 cells at 2x (864x200 sheet, 691 KB raw), over the 192x112 budget because the ground circle stays radius 1500; accepted by the lead, Michael approved the look at this size. The sheet is drawn at `WorldSort.ART_SCALE` (`CraterRegions.draw_scale`), so a crater covers the ground `crater.svg` covers.

### 5. Reduced effects, Compatibility, WebGL2
- `reduced` keeps ADR 0027's meaning and also removes A's material (§2).
- Everything runs on Compatibility (GLES3, WebGL2): no texture over 2048 px, no screen reads, no
  compute.

### 6. Bombs and scorches (answer 3)
- A SHOT of a weapon with an `impact_px` row (bombs) draws a blast (A fireball + B smoke) and lays
  a crater at the target, under the fog rules of an IMPACT. It draws no tracer.
- A shell's IMPACT on the ground leaves a scorch in a `DecalLayer` ring of `scorch_slots` 48
  pooled sprites (flak and a hit on a flyer leave none). The oldest `scorch_fade_marks` (8) fade by
  rank, each 1 / (`scorch_fade_marks` + 1) fainter than the next, so the mark a new one replaces is
  already faint at any rate of fire (P753 review; it replaced a fade over `scorch_fade_ms`, which
  popped under steady fire). The bombs' craters are a ring of `bomb_crater_slots` 16 that fades
  the same way; a crater takes its slot at the bomb's landing. Marks on relief are y-sorted in the
  sorted world with a lifted crater's sort key (ADR 0055 section 9).

### 7. Legal
- Shaders, bake scenes and builders are our code (MIT). Nothing is copied from Shadertoy (CC
  BY-NC-SA by default), tutorials or any game. Value noise and the Planck ramp are textbook maths.
- Flipbook PNGs and the crater model data are ours, all rights reserved (ADR 0046). One CREDITS
  row per group. No look from other games: no mushroom cloud, no signature explosion shapes.
- **The lead's CLAUDE.md edit, in the P750 PR** (agents do not edit CLAUDE.md):
  - Legal: "PNG for terrain and buildings" → "PNG for terrain, buildings, effect flipbooks (smoke,
    soot, dust) and crater/scorch decals pre-rendered by `tools/prerender/` from our own in-repo
    3D models and Godot built-in noise (ADR 0053, ADR 0059)".
  - Layout: `tools/prerender/` also bakes the effects.

### 8. Tests
- **Headless (gdUnit4):**
  - frame-by-age (one-shot clamps, loops wrap, phase by `pick`);
  - ring and scorch bounds; no allocation per frame;
  - one texture per host batch;
  - `EffectsLayer` frozen in a pause;
  - the manifest, the page fit and the byte budget;
  - FX page regions equal to their sources;
  - the flame colour rule (answer 2);
  - **anchoring:** at birth a quad's anchor is within 1 px of its source point;
  - a source scan of the shader (no `TIME`, no screen texture).
- **CI render test** (ADR 0053 §9's model, `run-render-tests.sh`): `fx_fire.gdshader` against its
  GDScript twin `FxShade.gd` (the same uint hash, exact in integers), at most 1/255 a channel on
  Mesa.
- **Not headless:** the look (Michael, every look row), the phone frame time and the first-use
  hitch (the phone card).

## Consequences
- Smoke and decals share the buildings' light. Fire and fireballs move continuously, with no loop.
  Pause freezes all of it.
- There are two pipelines to keep: a third bake class (a Mesa move re-bakes the FX too) and one
  shader/twin pair with a CI-only proof.
- Two more draw calls. A burning base costs about a fifth of route A's smoke ALU.

## Alternatives considered
- **All-A:** fake-normal smoke reads flatter and costs 10-30 % of the GPU at the worst case
  (spike).
- **All-B:** the fire loops every 0.8 s and the fireball is a dark ball (answer 1).
- **Particles nodes, per-effect materials, FX on the iso page, Figma AI flipbooks:** rejected as
  in the draft (calls, pooling, 48 rows left, no shared sun).
- **VRAM compression:** a lever only, if memory runs short.
