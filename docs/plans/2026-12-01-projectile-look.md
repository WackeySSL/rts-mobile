# Projectile and missile look (rows P880-P889)

Michael, 2026-12-01: the Breakers' missiles are drawn "very cartoonish and not very 3D"; go through
everything we have of that. This plan audits every shot, proposes a lit, 3D-built look in the
realistic-FX direction (ADR 0053, ADR 0059, STYLE.md "Combat effects"), and cuts it into small rows.
Rows P880-P889 were unused on `main` and in every remote branch's docs (checked 2026-12-01; P898 and
P899 belong to the radar plan). A proof of the Breaker missile is on this branch
(`ProjectileLayer._draw_breaker`, code-drawn, flag-free, Breaker only); it is the direction, not the
final row. Shots: `tools/capture/projectile_capture.tscn` (row P880).

**Michael, 2026-12-01: yes to this direction** (lit 3D-built bodies by heading, exhaust and glow, a soft continuous smoke trail, climb and arc with a ground shadow, shell streaks, falling bombs). The proof's dotted trail was too weak; the trail row (P884) makes it a soft continuous ribbon. P880 (the capture tool) is #988.


## 1. Inventory (main 320b6eb3e)

Sprites are one flat quad of `fx/effects_atlas.svg`, faces east, rotated to the screen heading.
SHELL 16x8 px, ROCKET 36x12 px. Every outline is 3 px at 2x (thin parts 1.5-2 px) #1C2127.

| Weapon (unit) | Speed | Launch | In flight (file: region) | Impact | Reads cartoon because |
| --- | --- | --- | --- | --- | --- |
| `breaker_rocket` (Breakers `renew_rocket`) | 300 | FLASH 24 px, `EffectsLayer` | ROCKET quad, `ProjectileLayer.gd` `_draw` (ROCKET_QUAD, `effects_atlas` 84,72,36,12); no trail, no shadow, flat path | `dust` flipbook 112 px + splash `explosion_smoke` | black 3 px outline, flat two-tone fill, flat triangle flame painted on, rotated sticker, no smoke, no ground shadow, 36 px long beside a 29 px tank |
| `rocket` (Wildcatters `rocket_squad`) | 300 | FLASH 24 | same ROCKET quad | `dust` 112 | same as above |
| `tank_cannon` (light tank, `renew_scout`) | 600 | FLASH 32 at +31 px | SHELL quad (84,60,16,8): yellow capsule | `dust` 80 | outlined yellow pill, no streak, no heat, no shadow, same sprite at every heading |
| `heavy_cannon` (heavy tank, `renew_tank`) | 600 | FLASH 24 | SHELL | `dust` 80 | as tank_cannon |
| `artillery_gun` (artillery) / `arcline_gun` (`renew_artillery`) | 300 | FLASH 24 | SHELL, flat, level (no arc) at muzzle height `SpriteLift` | `dust` 80 + burst | a 9-tile lob flies level as a capsule; no arc, no shadow, no whistle of a trail |
| `turret_gun`, `redoubt_gun` | 600 | FLASH 24 | SHELL | `dust` 80 | as tank_cannon |
| `burst_stack_gun` (Fossil AA), `sky_needle_gun` (Renew AA) | 600 | FLASH 24 | SHELL (no distinct AA look) | `dust` 80 | AA shell is the ground shell; nothing says "up" |
| `rifle`, `facet_rifle`, `hoist/kite_crew_gun` | 0 (hitscan) | FLASH 16 | none | none | n/a (2-line tracer, 1.5 dp #FFD84D over 3.5 dp #1C2127: the same outlined look) |
| `glint_gun`, `torchjet_gun` (fighters) | 0 | FLASH 24 | `EffectsLayer` TRACER line, outline pass + colour pass | none | outlined cartoon line |
| `drillhead_bombs`, `sunfall_bombs` (bombers) | 0 | FLASH 24, `AirFx` shows the bomber | nothing falls: the same outlined TRACER line from the bomber to the target | `dust` | bombs have no body at all |
| `shot_charge`, `pulse_seed`, `renew_overload`, `fossil_rupture` | strikes | `StrikeFx` + `strike_atlas.svg` | lance, light seed, net: own pass | `EffectsLayer` burst | out of scope here; keep (reviewed last) |

Cross-cutting: (a) outline weight and flat fills, (b) one frame rotated, so no lighting change by
direction, (c) no trail or exhaust on any shot, (d) no ground shadow, (e) no arc, (f) the FX uber
shader (flames, glow, gas jet, P771) is used by buildings and fires only, never by a shot.

Current shots: `/tmp/claude-0/-home-user-rts-mobile/7942b5a9-543b-5217-b12c-1d431b204f81/scratchpad/proj_audit/now/`
(`now-<case>-<launch|mid>-zoom<100|075>.png`, cases breaker, wildcatter, tank, heavy, artillery;
`crop-*` are 2x crops, `sheet-now.png` a contact sheet).

## 2. Proposal

1. **Body from a model.** Missiles and shells are tiny 3D models (cylinder, ogive, fins; shell with
   a driving band) in `assets/art/models/<faction>/`, built by `tools/artgen` into 16 heading frames
   of SVG with baked light (upper left, as units) and a cool underside. No outline: an edge shade
   instead. SVG frames, so no change to the PNG list in CLAUDE.md.
2. **Heading, not rotation.** The layer picks the frame of the 16 headings from the screen angle
   (as units do) and rotates only by the remainder under 11.25 degrees; the body is foreshortened
   by the heading, so a missile flying at the camera reads shorter.
3. **Hot exhaust.** A white-yellow core, orange halo and a short flame, drawn through the FX uber
   shader's glow item (P771), additive, in the same draw as the frame.
4. **Smoke trail.** A pooled ring per slot, 12-14 points, soft warm-grey puffs that grow and fade
   (the `smoke` flipbook's late frames), spawn per 5 px moved; trail time from `LifeSettings`;
   `life.reduced` halves the points.
5. **Climb and arc.** A rocket climbs for its first ~0.25 s then descends gently; artillery lobs an
   arc whose height scales with range. A soft ground ellipse shadow follows below. Driven by
   `proj_ticks` over the flight (needs it in the snapshot, see risks).
6. **Shell streak.** The shell becomes a small hot tracer: a 2 px bright core, a short orange
   streak behind it fading over 3 frames, and no outline; AA shells are thinner and brighter.
7. **Bombs fall.** Bombers drop a visible finned bomb body that falls and tumbles slightly to the
   target, replacing the tracer line for `*_bombs`; fighter tracers lose the dark outline pass.
8. **Launch and impact.** Muzzle flash from the glow item plus a small launch puff for rockets; the
   impact keeps the `dust` flipbook and adds a short bright flash.

Proof (Breaker, code-drawn, 14-point trail, shadow, shaded body):
`.../proj_audit/proposed/` (`proposed-breaker-<launch|mid>-zoom<100|075>.png`, 2x crops
`crop-*`) and the side-by-side `.../proj_audit/sheet-breaker-now-vs-proposed.png` (left now,
right proposed; top zoom 1, bottom zoom 0.75).

## 3. Legal and performance

- Own art only: our own primitives, our own light, no shape or palette from another game; palette
  stays the STYLE.md steel/amber set. Projectile frames are artgen SVG, allowed by CLAUDE.md;
  pre-rendered PNG would need Michael to extend the list (terrain, buildings, flipbooks, decals) and
  is not better here: 16 frames of a 30 px body are tiny as SVG and the atlas already holds SVG.
- One draw: frames go on the effects page (atlas), the layer stays one `_draw`; glow and trail use
  the uber-shader item and the same page. The proof draws with primitives (about 25 calls per
  missile) and must not ship.
- Pooled: trail rings are packed arrays sized by `max_projectiles`; no object per frame; the
  atlas grows by 16 frames x 4 kinds (about 64 small SVG regions; the atlas budget gate P-ATLAS in
  `tests/art` must stay green). Target: 40 live shots cost under the current layer plus 0.3 ms on
  the reference phone; CI measures, no timing runs in a session.
- Risks: `proj_ticks` and `proj_aim` are not in `MatchSnapshot.COPIED` (ADR 0012 section 3 needs an
  addendum, row P885); fog rules (ADR 0010) apply to trails too.

## 4. Rows (one PR each, in order; each gate is a look check by Michael on the phone preview via
`scenes/dev/art_gallery.tscn`, grass and sand, both team colours where relevant)

| Row | Change | Files | Tests | STYLE.md | Look gate |
| --- | --- | --- | --- | --- | --- |
| P880 | Capture tool for shots | `scenes/dev/projectile_capture.gd/.tscn`, `docs/plans/` | scene loads without `--out` (scene scan) | none | Michael sees the "now" sheet |
| P881 | artgen `proj` category: 16-heading frames, models for breaker missile, wildcatter rocket, tank shell, artillery shell, AA shell, bomb | `tools/artgen/ArtModel.gd` (category `proj`, 16 headings), `assets/art/models/*/proj_*.tres`, `assets/art/iso/*/proj/`, `scripts/gen-art.sh` | `tests/art/test_artgen.gd` determinism and golden hash; `test_artgen_readability.gd` at 32 px greyscale | v+1 "Projectile frames" | frames on the gallery |
| P882 | Layer draws frames by heading, sizes in `LifeSettings`, SHELL/ROCKET regions retired | `game/view/ProjectileLayer.gd`, `FxPage.gd`, `data/life_settings.tres`, `assets/art/svg/fx/effects_atlas.svg` | extend `tests/view/test_projectile_layer*.gd` (quad frame, no new alloc, fog) | Combat effects table | rocket and shell in the gallery |
| P883 | Hot exhaust and glow through the uber shader | `ProjectileLayer.gd`, `FxUber.gd`, `fx_uber.gdshader` | `tests/view/test_fx_uber*.gd` item count, one draw | glow rows | exhaust at 0.75 and 1 |
| P884 | Pooled smoke trail | `ProjectileLayer.gd` (or `ProjectileTrail.gd`), `LifeSettings.gd` | ring bounds, reuse, reduced mode, fog | trail row | trail on grass and sand |
| P885 | Climb, arc and ground shadow; snapshot gets `proj_ticks`, `proj_aim` | `MatchSnapshot.gd`, ADR 0012 addendum, `ProjectileLayer.gd` | snapshot copy test; arc height monotone; sim hash untouched | arc row | artillery lob, Breaker climb |
| P886 | Shell hot streak and AA variant; fighter tracer without outline | `ProjectileLayer.gd`, `EffectsLayer.gd` | greyscale readability at 32 px; tracer lines | shell row | tank duel |
| P887 | Falling bomb body | `AirFx.gd`, `EffectsLayer.gd`, bomb model | bomb drawn only between release and impact; fog | bomb row | bomber run |
| P888 | Muzzle flash and launch puff from the glow item, impact flash | `EffectsLayer.gd`, `fx_uber.gdshader` | flash timing test (40 ms hold, 100 ms) | flash row | full fight |
| P889 | Gallery rows, 150-unit perf scene check, STYLE.md rewrite of "Combat effects" | `scenes/dev/art_gallery.tscn`, `STYLE.md`, `docs/plans` | gallery scene test; `tests/perf` golden hashes unchanged | final version note | Michael approves the whole set |

P881 depends on nothing; P882 on P881; P883-P888 on P882 and run in parallel except P886 and P887
after P883. Each row removes the code it replaces.

**Status (2026-12-03):** rows P881 to P889 are done and the shot set is complete. P889 added the
gallery's Shots page (`game/view/art_gallery_shots.gd`), rewrote STYLE.md "Combat effects" as the
current spec (change log v1.120) and re-ran the deterministic perf pins (golden hashes and draw-call
counts unchanged; no timing run). The look of the whole set waits for Michael's approval.
