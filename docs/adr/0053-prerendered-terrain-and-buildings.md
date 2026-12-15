# ADR 0053: Pre-rendered 3D terrain and buildings at today's density, with SVG units for now

**In short, for Michael:**
- **Terrain and buildings** are rendered from our own 3D models into pictures (PNG), as in the
  P653 and P655 tests. The ground gets roads, cliff edges, shores and more variety. The
  buildings get real light, edges and shadow.
- **Units stay generator SVG for now.** They take P655's lessons as SVG: darker gunmetal bodies,
  team colour on the turret and the side panels, and a longer gun (row P658). You
  decide whether units go 3D after you have seen 3D terrain and buildings in the game with the
  SVG units on top (row P659).
- **Sharpness stays as today.** Twice the sharpness would need about 350 MB of graphics memory,
  so it is ruled out.
- **Team colour** on the 3D buildings is put in by the game when a match starts. It is exact to
  about 3 of 255 colour steps, and it costs nothing while you play.
- **The game gets about 7.5 MB bigger** (APK and web).
- You answered all seven questions with the recommended answer (at the end).

Status: **accepted, 2026-11-27.** Michael's answer to the seven questions (2026-11-27, the lead's
AskUserQuestion), verbatim: "Godkend alle 7 (anbefalet)", so the recommended answer to questions 1 to 7. Proposed
the same day by the architect in row P654 on branch `claude/p654-prerender-adr` (base `main` at
7648d987), and accepted in that PR; the planned acceptance row P654b was folded into it. Plan:
`docs/plans/2026-11-27-prerender.md`.

**Amended 2026-11-28** (dated sections, no accepted line rewritten): §8, the ground bands judged
per scene (Michael, "Ja til alle"); §7, raised rock walls in the sorted world with silhouettes
(Michael's option C, "husk nu vi skal lave det bedste spil"), rows P656d1-P656d5.

**Acceptance note.** CLAUDE.md's Legal, Layout and Stack lines are edited by the lead (#686, approved by Michael's answer 2), before any PNG art merges (P656 / P644). No row edits CLAUDE.md. The tool rows P656a and P656b may merge before
that edit; no PNG frame or kit tile may.
Evidence: two prototype branches that are never merged, and that stay the reference:
- `claude/p653-prerender-prototype` (head 5d2fa55d), `docs/proto/p653/README.md`: a tank, a 3x3
  building and a terrain patch, pre-rendered from the repo's own model data.
- `claude/p655-detailed-tank` (head 9c6dcd71), `docs/proto/p655/README.md`: one tank modelled in
  detail in code (42,032 triangles) and pre-rendered at today's density.

**Michael's decisions** (the lead's AskUserQuestion), verbatim:
1. 2026-11-26, before the probes: "Trinvis: terræn + én detaljeret tank (Recommended)" (step by
   step: terrain plus one detailed tank). This is the brief of P653 and P655.
2. 2026-11-27, after P655: "3D til terræn + bygninger, SVG-enheder" (3D for terrain and
   buildings, SVG units).
3. 2026-11-27, verbatim: "Vi kan starte der og så kan tanks laves til 3D senere når jeg har set
   det?" (we can start there, and tanks can be made 3D later when I have seen it?). The lead
   answered yes. So units stay SVG **for now**, and 3D units are an **open decision** for
   Michael (§1, row P659).
4. 2026-11-27: "Ironward (Recommended)". Nordværn is renamed Ironward and Facet stays. This ADR
   says Ironward. The ids (`fossil`, `renew`) and file names do not change. Row P657 renames the
   existing text.
5. 2026-11-27, to this ADR's seven questions: "Godkend alle 7 (anbefalet)" (approve all 7, recommended).

Answers 1 to 4 settle the scope (§1) and the reversal (§2). Answer 5 settles the rest: the
method (density, recolour, bake toolchain), the CLAUDE.md lines, the size, roads as decoration,
the order of the building batches, the SVG units' look and the ground bands.

**Form: a new ADR, not an amendment of ADR 0050.** The repo uses an amendment section for a
dated change confined to one part of an accepted ADR. That covers ADR 0004's and ADR 0012's
amendments, and ADR 0050's own "Amendment (2026-11-26, P621c)", which stays inside §3. This
change is wider:
- It reverses ADR 0050's answer 1 ("no PNG on the map") for two of its three classes of map art.
- It adds a second art source and its bake toolchain, a renderer outside the Stack (Forward+ over
  Vulkan, in a tool only) and a recolour pass at match start.
- It needs two CLAUDE.md lines changed (§6).
ADR 0050 itself followed the same rule when it amended ADR 0023 §5's pipeline from a new ADR.

**Supersedes in part** (dated notes; no accepted text is rewritten):
- ADR 0050 §2's first bullet ("Everything on the map is generator SVG … There is no PNG on the
  map"), for terrain and buildings. The note is placed in this PR: a status note at the top of
  ADR 0050 and a dated line at the end of §2.
- ADR 0050 §4's "Stand-alone pictures" bullet, its first sentence ("Game art on the map is never
  PNG: units, buildings, terrain …"), for terrain and buildings. The skill text is not edited
  here (§6).
- ADR 0050 §1's building budget: the polygon column, for pre-rendered buildings. It is replaced
  by §7's triangle cap. The byte column stays.
- ADR 0050 §5's row "Buildings' SVG", and the Consequences' "There is no PNG path to build".
- ADR 0023 §5 (SVG frames from `tools/artgen`), for terrain and buildings. Its status note is
  placed in this PR, at acceptance, as P621b placed ADR 0050's.

**Holds unchanged:**
- ADR 0050 §8 (one coherent look, the same-scene check) and its frozen `same_scene.tres` (A8).
- ADR 0050's amendment A1-A7: team colour on the large panels over neutral bodies, TEAM_SHARE
  30-65 %, the shape pairs, KRITISK keeping ADR 0029 §5's band.
- ADR 0050 §6 (zoom 2.0, soft by choice) and §3's units' rules as amended (L2 SVG, the sentinel
  key).
- ADR 0023 §1-§2: the projection, the anchors and the sorted world on one page.
- ADR 0027 §4 (3584 rows), ADR 0029 (three stages, the crater), ADR 0034 (no `dmg1`).

No sim rule, Command, `STATE_FORMAT`, hash, `data/` value or balance number changes.

## Context
- **P653's findings** (`docs/proto/p653/README.md`):
  - **The bake works.** Godot 4.7.2 runs headless under `xvfb-run` on Mesa llvmpipe. Forward+
    over Vulkan needs `mesa-vulkan-drivers` (lavapipe). Compatibility starts too, but it has no
    SSAO.
  - **The bake is repeatable.** The same frame baked four times (also with `LP_NUM_THREADS` 1 and
    3) is byte-identical, on one container and one Mesa build.
  - **The projection matches.** All 221,717 diamond pixels of a checkerboard match
    `IsoProjection`, and a cube's corners match it to a pixel.
  - **Density.** At today's density the atlas is the same size as today's, 70.4 MB of texels and
    two pages of 2748 and 2594 rows. At 2x it is about 350 MB and needs 7 pages, so the sorted
    world no longer fits on one page. The highest density that keeps page 1 under 3584 rows is
    about 1.14x linear.
  - **The look gain** is largest on terrain (today there is no road, cliff or shore tile at
    all). Buildings come second. On today's blockout models, units gain little.
  - **Recolour.** Today's recolour swaps hex strings (`IsoPlayerArt.recolour`). On a render it
    matches 0 pixels. `recolour2`, a hue key in linear light, keeps the shading: mean error 3.1 of
    255, p99 38.9, 1 magenta fringe pixel at 1x. It needs a sentinel albedo that never clips.
  - **The terrain kit** would be about 80 sprites of 128 x (64 to 100) texels, about 4 MB at 1x.
    A whole map baked as patches is not viable (183 MB for 64 x 64 tiles).
- **P655's findings** (`docs/proto/p655/README.md`):
  - A tank modelled in detail (42,032 triangles) "gets close at zoom 2 and does not get there at
    zoom 1". At 83 px everything below about 2 art px is lost: rivets, seams, hinges, the track
    links, edge wear.
  - What is kept: the value structure, the team panels, the wheel row, the gun and turret form,
    the shadow. Its recommendation is to keep units SVG with that palette and silhouette, and to
    take the 3D look for terrain and buildings first.
  - The recolour on the detailed tank: mean error 2.5, p99 9, 0 fringe and 0 clipped pixels at
    1x.
  - Effort: about one P638-size row per vehicle or building, and about two per squad.
- **Today's ground** (`GroundLayer`, a `TileMapLayer`, and `GroundAtlas`; the brief's
  "TerrainLayer" is this pair):
  - One 64 x 32 diamond per cell, from 12 SVG diamonds (6 terrain ids, variants `a` and `b` by
    `(column + row) % 2`), plus the field stages and the wellhead, on one page.
  - The diamonds import at `svg/scale` 0.5, so 64 x 32 texels, one texel per world px. That is
    half the sorted world's linear density (`WorldSort.ART_SCALE` 0.5: two texels per world px).
  - Per-map looks (`MapDef.ground_look`, folders under `assets/art/svg/ground_looks/`) swap
    diamonds.
  - There are no transitions, no cliffs and no shores.
- **Today's buildings:**
  - 26 sheets (12 of 3x3, 10 of 2x2, 4 of 1x1). Their parts are `hull`, `dmg2`, `shadow`, plus
    `anim` (up to 16 frames) or `head` (16 directions) on some.
  - Measured from the sheets' canvases (untrimmed, `dmg2` at `DAMAGE_SCALE` 0.75 per axis): 7.95
    M texels for both factions, one colour slot. 6.0 M of them are in keyed parts (all but the
    shadow). That is about 3 M per player.
  - The SVG frames take 1.38 MB on disk.
  - `IsoAtlas` bakes a frame that a key colour touches once per player, and one that none
    touches (a shadow) once per faction.
- **The sorted world** (`WorldSort`, ADR 0023 §2) is one draw call: every sprite is a region of
  the one page, drawn "in white" with no material.
- **CLAUDE.md's Legal line** allows only "SVG authored in this repo (by hand or by
  `tools/artgen/`), or CC0/CC-BY", plus Figma-drawn vector exports and the brand files. A PNG
  rendered by our own tool from our own model data is none of these.

## Decision

### 1. Scope: terrain and buildings pre-rendered; units SVG for now
- **Pre-rendered from our own 3D models, at today's density (§3):**
  - **Terrain:** the ground kit of §7 (P656).
  - **Every building**, 26 sheets in four batches:
    - P644: the Ironward 3x3 buildings (`headquarters`, `refinery`, `vehicle_factory`,
      `fossil_airfield`, `fossil_space`, `fossil_strike`).
    - P645: the Facet 3x3 buildings (`renew_hq` first, in ADR 0050 §2's faceted form).
    - P646: the Ironward 2x2 and 1x1 buildings.
    - P647: the Facet 2x2 and 1x1 buildings.

    They keep the team panels of ADR 0050 A1 and A7's KRITISK band. The recolour (§4) therefore
    lands with the first building batch, P644. Terrain has no team colour, so P656 does not need
    it.
- **Units stay generator SVG** (ADR 0050 §1 as amended). They take P655's gains in SVG, in one
  row, P658, over all 18 detail-2 models (and P643's four, if P643 merges first). It splits into
  P658a (Ironward) and P658b (Facet) only if its production diff goes over about 400 lines.
  - Darker gunmetal neutral bodies, as new materials, not the shared iron and steel.
  - The team colour on the turret and the skirt or side panels.
  - A gun 0.2 tile longer. A taller turret gave no gain and is not taken. If the longer barrel
    would move projectile spawns (muzzle points in `game/view` or `data/`), that change is a
    separate row.
  Ironward goes first. Facet keeps its own white and graphite language.
- **P658's same-scene gate is met.** It was a throwaway measure on `main` at c09c91be, with
  nothing committed. Both models pass every band of the frozen `same_scene.tres`:

  | Model | Body materials | `tone_sat` | `tone_sat_all` | 32 px spread | TEAM_SHARE | Max mirror overlap |
  | --- | --- | --- | --- | --- | --- | --- |
  | Ironward `heavy_tank` (P652 swap, gunmetal step s3) | iron #2B2E32, steel #5C6066, body #4A4D52 | 0.132 | 0.379 | 142.5 | 43.2 % | 0.78, 0.685 with the longer gun (spread -3) |
  | Facet `renew_tank` (t2) | graphite #2B2E32, titanium #5C6066, white kept | 0.113 | 0.325 | 199.5 | 52.1 % | — |

  **Two bands bind, and they set the design limit.** `black_edge_max` (0.02) binds first: iron
  #212427 gives 0.223. `light_left_min` (-0.04) binds second, on Ironward only: s3b #25282B gives
  -0.042. So no body tone goes darker than about #25282B, and a right side is never much darker
  than its left.
- **3D units are an open decision for Michael**, taken after he has seen 3D terrain and buildings
  in the game with the SVG units on top (row P659, after P644). No unit row is planned now. If he
  says yes, a new ADR (or an amendment of this one) and a plan follow. P655 is their starting
  point, `heavy_tank` first.
- **The pipeline stays ready for units.** Nothing in §4, §5 or §7 is building-only:
  - the hull and turret rig and the turret mount (`IsoSheetDef.mounts`);
  - 16 directions (8 for squads);
  - the keyed-part recolour;
  - the trimmed directional frames of `IsoAtlas`.
  The bake tool keeps P655's rig, and `IsoAtlas`'s PNG path takes any sheet.
- **P653 and P655 stay prototype branches**, the references for this ADR, and are never merged.
  Row P656a promotes their tooling into `tools/prerender/`, rewritten and linted (P655's
  `DetailTank.gd` fails `gdlint`'s file length). It is not copied as it is.

Note (2026-12-15, P781, ADR 0059 §3; the text above stays as accepted): the scope widens to the
effect flipbooks (smoke, soot, dust and explosion smoke: `assets/art/fx/<kind>.png`, 16 cells of
96 px, `scripts/prerender.sh --fx`) and the crater sheet (three craters and the shell scorch:
`assets/art/decals/craters.png`, `scripts/prerender.sh --crater`), baked from our own models in
`assets/art/models/fx/` by `tools/prerender/` (the flipbooks raymarch Godot's built-in noise, the
craters our own value noise). Units stay generator SVG.

### 2. ADR 0050's "no PNG on the map" is reversed for terrain and buildings
- ADR 0050 answer 1 ("ja, kør med generator-SVG og Figma AI til menuer") chose generator SVG for
  everything on the map. Michael's answer 2 above reverses that for terrain and buildings. The
  PNG frames come from our own renderer (§5), never from Figma, Figma AI or another tool.
- **What of ADR 0050 still binds the pre-rendered art:**
  - §8's one look and same-scene check;
  - the team panels and their bands (A1-A7);
  - the building byte budget (§1's byte column);
  - the detail rules: no bolts on faces over 0.25 tile², panel cells at least 0.3 tile, hazard
    stripes at least 6 px at 2x;
  - §2's facet form as the Facet target (`round2/figma_facet_hq_1_0.png` on
    `claude/p601-style-proto`);
  - item cards that match their sprite.
- **What stays SVG:**
  - units (§1);
  - fields and the wellhead, ore, effects, damage overlays, glyphs, icons and the UI;
  - the menu pictures (ADR 0050 §2, ADR 0052).
  A later row may move fields and the wellhead to the kit, if the same-scene sheet asks for it.
- The units' SVG rules (ADR 0050 §3 as amended, L2 detail, the sentinel key) do not change.

Note (2026-12-15, P781, ADR 0059 §3; the text above stays as accepted): "effects" in the list above
now means the SVG effects only (`fx/effects_atlas.svg`, `fx/life_atlas.svg`, `fx/strike_atlas.svg`).
The smoke, soot and dust flipbooks and the crater and scorch decals are pre-rendered PNG under
§1's note. Flames, glow, jet and fireballs are drawn live by the FX uber shader (ADR 0059 §2), not
baked.

### 3. Density: 1x only, never 2x
- **Every pre-rendered frame is at the sorted world's density:** two texels per world px, so a
  ground diamond is 128 x 64 texels and a sprite has its sheet canvas in texels. This is P653's
  "1x".
- **For buildings** that is exactly today's frame size, so page 1's rows do not move (§7).
- **For the ground** it is twice the linear density of today's 64 x 32 texel diamonds. The kit is
  about 4 MB against today's 0.4 MB (P653), and the ground layer draws its tiles at scale 0.5 (§7).
  The kit's tiles have to sit under the 1x sprites without looking softer than them.
- **2x is ruled out** for every class: about 350 MB and 7 pages for the roster, 4 pages for page 1
  alone. That breaks the single sorted page (ADR 0023 §2), ADR 0027 §4's 3584 rows and rule 6
  (P653, P655).
- The only density lever is ADR 0050 §6's `bake_scale` of about 1.1, with the same cost and
  verdict there (not now).
- **The bake renders supersampled and box-filters to 1x in linear light.** P653 used 8 texels per
  art px for units and 4 for terrain and buildings.

### 4. Team colour: a hue-key recolour in linear light, run once at match start
- **The formula** (P653 `recolour2`, measured in P653 and P655), per pixel, in linear light, on
  straight (not premultiplied) colour `s`:
  - `m = min(R, B)`.
  - `w = clamp((m - G) / m / k, 0, 1)`, with `k = (A_s.r - A_s.g) / A_s.r` of the sentinel
    albedo `A_s` (0.947 for `#D234D2`), and `w = 0` where `m` is about 0.
  - `E_r = w R / A_s.r`, `E_b = w B / A_s.b`, `E_g = (E_r + E_b) / 2`.
  - `out = s + E × (A_t - A_s)`, where `A_t` is the target albedo, clamped at 0.

  `A_s` is the sentinel triad's mid (STYLE.md "The sentinel key triad", `#D234D2`). `A_t` is the
  player's triad mid (`WorldSort.TRIADS`). The light and dark tones of a triad are not used by
  pre-rendered art, because the light makes the shading. Alpha is copied unchanged.
- **Where it runs: one GPU pass per player at match start, never per frame.**
  - `game/view/team_recolour.gdshader`: a `canvas_item` shader with
    `render_mode unshaded, blend_disabled`, the two albedos as uniforms (linear) and nearest
    filtering.
  - `game/view/TeamRecolourPass.gd`: a Node that `WorldSort` owns. It draws one strip image per
    player (that player's keyed PNG frames) through the shader into a `SubViewport` with
    `transparent_bg` and `UPDATE_ONCE`, reads it back with `get_texture().get_image()`, and
    gives the image to `IsoAtlas`.
  - `IsoAtlas` packs the result into that player's slots, as it packs today's per-player SVG
    frames. The page, its regions and its offsets are what they would be for SVG frames.
  - The sorted world keeps no material and stays one draw call "in white" (ADR 0023 §2). Draw
    calls, memory and frame time while playing do not change.
- **The GDScript twin** `game/view/TeamRecolour.gd` (RefCounted, static, on `Image`) is the
  reference, like the native kernels' twins (ADR 0013). It also serves:
  - the tests;
  - the same-scene composer (`tools/artgen`, headless);
  - the bake's item cards, which are recoloured in the faction colour (A1), so the Python post
    never recolours;
  - a fallback, with `push_error`, if the pass fails on a device.
  Its `coverage(image)` (the sum of `w` over opaque pixels) is how TEAM_SHARE and KRITISK are
  measured on pre-rendered frames (§9). A CPU recolour of about 3 M texels per player in
  GDScript would take seconds on a phone. That is why the match uses the GPU pass.
- **Compatibility and web constraints of the shader:**
  - The GLSL ES 3.0 / WebGL 2 subset only: `texture()` with `filter_nearest` and
    `repeat_disable`, no `SCREEN_TEXTURE`, no derivatives, no loops, no integer textures.
  - The 2D path in Compatibility has no HDR and no linear 2D. The texture holds sRGB-encoded
    8-bit values, so the shader does the exact piecewise sRGB-to-linear conversion and back
    itself.
  - The fragment math is declared `highp`. Mobile `mediump` would band the light recovery, and
    WebGL 2 guarantees `highp` in fragment shaders.
  - It writes straight alpha (`blend_disabled`) into a transparent RGBA8 target, so the readback
    is not premultiplied.
  - The readback (`glReadPixels`) works on GLES3 and WebGL 2. ASTC and ETC are not used: the PNG
    decodes to an RGBA8 `Image`, as the SVG does today.
  - **Sync or async readback.** P644a takes `RenderingServer.force_draw(false)` and then the
    readback in the same call if it works on desktop, Android and the web preview. If not, it
    takes an awaited `frame_post_draw` while the loading card shows. Either way, no frame of the
    match is drawn before the pass is done, so the sentinel magenta is never on screen.
- **Under the dummy renderer** (headless tests, the sim smoke), the pass does not run. Keyed
  frames stay in the sentinel, with the same page, regions and offsets. A test that needs
  colour uses the twin on a fixture.
- **Render rules the formula depends on** (checked by the bake, §5):
  - The sentinel material is rendered at the exact mid albedo. Sun, fill and ambient are set so
    that a lit top face stays at or below 1.0 in linear light. A frame with a clipped sentinel
    pixel is refused.
  - No non-linear grade comes between the render and the recolour. An exposure gain commutes with
    the formula and is allowed. Contrast and saturation (P653's post grade) do not commute: the
    look gets them from the lights and the materials instead.
  - No material other than `team` lies in the key band (hue within 20° of 300° at a saturation of
    0.30 or more). This is ADR 0050 §3's key-band rule, applied to the 3D materials and checked
    on the model data.
- **One copy of the formula ships**: the shader, with the twin as its reference. The Python post
  of §5 does not recolour.

**Implementation note (P644a, 2026-11-29): the recolour pass, its twin and what is not yet proven.**
- `TeamRecolour.gd` is the CPU twin and reference (`recolour`, `coverage`, `opaque_count`,
  `key_weight`); `TeamRecolourPass.gd` runs `team_recolour.gdshader` on a viewport built on the
  `RenderingServer` (no node in the tree), so both the sync `force_draw` path and the awaited path
  read back. A node-based `SubViewport` read back empty from `force_draw` on Mesa. Nothing wires
  the pass yet; P644a2 must call it before the first drawn frame and keep the loading card up for
  `recolour_async`, so no frame shows the sentinel.
- **Fallbacks:** a failed readback, a strip with a side under `MIN_SIDE` 2 (measured blank on
  Mesa) and the dummy renderer use the twin (`push_error` on a failed readback, as §4 says);
  `used_gpu` tells the caller which path ran.
- **Bounds measured** on synthetic fixtures (`tools/prerender/make_recolour_fixtures.py`: a box
  with team plates and a dome with a specular lobe, linear light, 8x supersampled): the twin
  against ground truth has mean 1.0-2.3, p99 2-8, max 3-9, 0 % over 12, 0 fringe; 0 clipped
  sentinel pixels; the key left after recolour falls from 876 / 763 to at most 7.0 / 2.6. The
  shader against the twin is 0/255 on Mesa llvmpipe in all 9 cases (bound 1/255); mobile GPUs and
  the web preview are not measured.
- **Light chroma matters:** the formula's `E_g = (E_r + E_b) / 2` assumption pushed a warm
  1 : 0.88 : 0.70 sun with a blue fill to a mean of 3.85 (over 3.5) on hull / Signal; softened
  lights 1 : 0.93 : 0.82 give 2.31 on these synthetic fixtures. Real bakes are harsher: the sky
  ambient adds chroma too, and a milder warm sun with a blue fill still failed on them (P644b,
  measured by s4). **Building bakes therefore use a white sun and fill at energy 0.90**, with the
  kit's lights unchanged; P644b records the light rounds and adds real crops of baked buildings to
  the fixtures.
- `coverage` is a hue share (a sentinel pixel of any brightness counts 1); `opaque_count` (alpha
  byte 128 or more) is its denominator for TEAM_SHARE.
- CI: a separate, non-required `render-tests` job runs `scripts/ci/run-render-tests.sh` under
  `xvfb-run` with Mesa (installed by apt); `tests/render/render_team_recolour.gd` is a plain script
  that fails if the GPU path did not run. It is not part of verify.sh or the shards.
- P769 (2026-11-29): the runner runs every `tests/render/render_*.gd` in name order, one Godot each,
  and holds each to its `OK <n> cases` line and a floor of cases (the recolour's 9, else 1);
  `scripts/ci/test-run-render-tests.sh` tests it offline against a stub Godot in the verify job.

**Implementation note (P644a2, 2026-11-29): the PNG path in the atlas.**
- `IsoSheetDef.png` (written by `tools/artgen` only when true, so no SVG sheet's bytes move) makes
  `path` end in `.png`. `IsoSheetDef.keyed(part)` is every part but `shadow`: a keyed part is one
  slot per player, the shadow one per faction, named as an SVG frame's slot would be. So a PNG sheet
  packs to an SVG sheet's page, regions and offsets of the same canvases (tested at bake 1.0 and
  0.875, with `planned_page`).
- `IsoAtlas.build` takes a `recolour` Callable (strip, player -> image). Each player's keyed PNG
  frames are decoded once per file (`read_png`: `FileAccess.get_file_as_bytes` and
  `load_png_from_buffer`), laid on one strip (4096 wide, shelves), recoloured, and cut back into
  that player's slots. Then a frame is resized with `INTERPOLATE_LANCZOS` only below bake 1.0; at
  1.0 it must already be its raster, or it is refused with `push_error`.
- `WorldSort` owns a `TeamRecolourPass`, now a `RefCounted` (not a node: the y-sort's children
  stay the sprites, and a node outside the tree is an orphan for as long as the match lives), and
  passes `_recolour_player`, which runs the **sync** pass with the
  player's triad mid inside `bake`. `bake` runs from the first layer's `sync`, inside that
  frame's process step, so the readback is done before that frame is drawn and no frame shows the
  sentinel. `recolour_async` is not wired: the menu's loading card is gone by the time the match
  scene's layers bake. If the sync path fails on a device, the next step is to move the bake into
  the loading flow; that is a row of its own.
- `tools/artgen/owned.tres` (`OwnedIds`, one list) lives beside `ArtGen`, not in `tools/prerender/`:
  every export preset excludes that folder, and `ArtGen` ships (the dev galleries load it), so a
  class it names must ship too; `test_prerender_isolation` fails if code outside the folder names
  one of its classes or paths. The list is empty, so the shipped game, the golden
  hashes and the page pins do not change. For an owned id `ArtGen.build` writes only the sheet (with
  `png = true` and an `item_<id>.png` card path), and no SVG frame or card. P644b deletes the old SVG.
- The galleries: the Buildings page bakes through the same Callable with a pass of its own, and the
  Iso page recolours a PNG frame through its pass and resizes it to the zoom with Lanczos. Headless,
  both stay in the sentinel.
- Fixture building: `tests/art/fixtures/png_building/` (hull, `dmg2` at 0.75 and shadow; `keep`
  imports). Not proven headless: the sync readback inside a process frame on Android and on the web
  preview, and its time (`atlas_bake_ms`, CI and P659's phone card).

**Implementation note (P644a2, 2026-11-29): the PNG path in the atlas.**
- `IsoSheetDef.png` (written by `tools/artgen` only when true, so no SVG sheet's bytes move) makes
  `path` end in `.png`. `IsoSheetDef.keyed(part)` is every part but `shadow`: a keyed part is one
  slot per player, the shadow one per faction, named as an SVG frame's slot would be. So a PNG sheet
  packs to an SVG sheet's page, regions and offsets of the same canvases (tested at bake 1.0 and
  0.875, with `planned_page`).
- `IsoAtlas.build` takes a `recolour` Callable (strip, player -> image). Each player's keyed PNG
  frames are decoded once per file (`read_png`: `FileAccess.get_file_as_bytes` and
  `load_png_from_buffer`), laid on one strip (4096 wide, shelves), recoloured, and cut back into
  that player's slots. Then a frame is resized with `INTERPOLATE_LANCZOS` only below bake 1.0; at
  1.0 it must already be its raster, or it is refused with `push_error`.
- `WorldSort` owns a `TeamRecolourPass`, now a `RefCounted` (not a node: the y-sort's children
  stay the sprites, and a node outside the tree is an orphan for as long as the match lives), and
  passes `_recolour_player`, which runs the **sync** pass with the
  player's triad mid inside `bake`. `bake` runs from the first layer's `sync`, inside that
  frame's process step, so the readback is done before that frame is drawn and no frame shows the
  sentinel. `recolour_async` is not wired: the menu's loading card is gone by the time the match
  scene's layers bake. If the sync path fails on a device, the next step is to move the bake into
  the loading flow; that is a row of its own.
- `tools/prerender/owned.tres` (`OwnedIds`, one list) is empty, so the shipped game, the golden
  hashes and the page pins do not change. For an owned id `ArtGen.build` writes only the sheet (with
  `png = true` and an `item_<id>.png` card path), and no SVG frame or card. P644b deletes the old SVG.
- The galleries: the Buildings page bakes through the same Callable with a pass of its own, and the
  Iso page recolours a PNG frame through its pass and resizes it to the zoom with Lanczos. Headless,
  both stay in the sentinel.
- Fixture building: `tests/art/fixtures/png_building/` (hull, `dmg2` at 0.75 and shadow; `keep`
  imports). Not proven headless: the sync readback inside a process frame on Android and on the web
  preview, and its time (`atlas_bake_ms`, CI and P659's phone card).


### 5. Renderer and bake: a tool in a pinned container; committed PNGs; CI checks, never re-renders
- **The game does not change renderer.** The game stays Compatibility (CLAUDE.md Stack). The bake
  is a developer tool. It runs Godot 4.7.2 (the pinned engine) headless under `xvfb-run`, on
  Forward+ over Vulkan with Mesa lavapipe, for SSAO. Blender is not used.
- **Pinned bake image** (the versions P653 measured), checked by `scripts/prerender.sh` before
  any render:
  - Ubuntu 24.04.5 LTS;
  - `mesa-vulkan-drivers`, `libgl1-mesa-dri`, `libglx-mesa0`, `libgbm1` and `mesa-libgallium`,
    all `25.2.8-0ubuntu0.24.04.5`;
  - `libllvm20` `1:20.1.2-0ubuntu1~24.04.3`;
  - `xvfb` `2:21.1.12-1ubuntu1.9`;
  - Python 3.13 with numpy 2.5.3 and Pillow 12.3.0 (`tools/prerender/requirements.txt`).
  On any other version the script stops and names what differs (CLAUDE.md: say what is missing
  and stop). It installs nothing by itself.
- **The code lives in `tools/prerender/`:**
  - the mesh builder: P653's `ArtMesh` faces with bevel strips, and P655's plane-clipped solids,
    cylinders, domes and tori;
  - the camera and light rig at `IsoProjection`'s angles, with its constants read from
    `IsoProjection` and `ArtShadow`, never copied;
  - the bake scenes;
  - the Python post: a linear-light box filter to 1x, the exposure gain, and PNG write.

  Code there is MIT, like `tools/artgen`.
- **The model data is the source** (ADR 0046's reserved scope):
  - The building's `ArtModel` under `assets/art/models/` stays the source of its footprint,
    silhouette, anchors, cuts, emitters, lifts and damage rules (`char`, `hide`).
  - The 3D detail of each building is data next to it, in
    `assets/art/models/<faction>/<id>_detail.tres` (parts, materials, seeded variation).
  - It is never GDScript per building. P655's code-built tank was right for a probe. In
    production the art is data, all rights reserved, and the builder is code, MIT.
- **One writer per file:**
  - `tools/artgen` still writes every sheet (`IsoSheetDef`: sizes, anchors, cuts, parts,
    frames). For an id the pre-render owns (`tools/artgen/owned.tres`, one list), it writes the
    `.png` frame and card paths, and it writes no SVG frame or SVG card.
  - `tools/prerender` writes only that id's PNG frames, its card and the manifest.
  - `gen-art.sh --check` stays byte-stable over the sheets.
- **Frames keep the sheet's canvas and anchor.** A pre-rendered frame has the artgen sheet's
  canvas, anchor and cut row for its part, so it overlays today's frame exactly (P653 checked
  this on `vehicle_factory`).
  - Shadows are a separate frame: the geometry flattened along +gx by `ArtShadow.REACH`, unlit
    black at the same-scene band's alpha (0.3-0.4), as P653 did.
  - Self-shadowing and SSAO are baked into the hull, the head and the anim frames.
- **Committed outputs and the manifest:**
  - The PNGs go to the sheet's folder (`assets/art/iso/<faction>/bld/<id>_<part>.png`; cards
    `assets/art/iso/icons/item_<id>.png`). The kit goes to `assets/art/terrain/`.
  - Encoding: 8-bit RGBA, sRGB, straight alpha, and no time, gamma or ICC chunks, so the bytes
    depend only on the pixels.
  - `assets/art/prerender/manifest.tres` lists every PNG with its sha256, bytes, size in texels,
    its source model files' sha256 and the renderer stamp. The stamp is Godot's renderer line
    (for example "Vulkan 1.4.318 - Forward+ - llvmpipe") and the Mesa version.
  - **CI checks, it never re-renders.** A headless gdUnit4 test checks:
    - every PNG against its manifest line (hash, bytes, size);
    - that no PNG is missing from the manifest;
    - the budgets of §7;
    - that each frame's size is its sheet's canvas at its part's factor;
    - that a model file whose hash moved without a re-bake fails, naming the id.
- **The determinism caveat.** A bake is byte-identical only on one Mesa build: other Mesa, LLVM
  or a real GPU differ in the low bits.
  - `scripts/prerender.sh --check` re-renders and compares only when the stamp is the pinned
    one.
  - Moving to another image is an explicit **re-bake row**: every PNG and the manifest are
    regenerated in one PR, and Michael sees the same-scene sheet. It is never a CI failure path.
  - A model change re-bakes only its own ids.
- **Imports:**
  - Building frames use the `keep` importer and are read with
    `Image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))`, as the SVG text is read
    today. The pck carries the PNG bytes once.
  - Kit tiles and cards import as lossless 2D textures (`compress/mode` 0, no mipmaps), as
    today's diamonds and cards do.
  - If the atlas's fit lowers `bake_scale` below 1.0, PNG frames are resized with
    `Image.INTERPOLATE_LANCZOS` after the recolour. At 1.0 nothing is resized.

### 6. Legal
- **Geometry, materials and textures** come only from this repo's model data and code: the
  `ArtModel` files, the `_detail.tres` data and the `tools/prerender` builders. Noise, sky and
  materials are Godot built-ins driven by our parameters. Never allowed:
  - asset packs, scans, HDRIs or web textures;
  - sculpt imports;
  - AI generators, Figma AI included, for map art.
- **Figma file `HsBPSXZ6PTRp6KkdhEi6bT`** is a look reference only, under ADR 0049 §1's tool rules:
  - nothing is traced, measured to copy or imported;
  - screenshots stay in the scratchpad, and no Figma pixel is committed;
  - none of its names are taken (Helix, Prisme, Aegis);
  - its building list, which reproduces Red Alert's tech tree as a set, is not followed.
  The ids stay ours (`vehicle_factory`, `renew_hq` …), and the names stay those of ADR 0049 §6
  and ADR 0023 §7.
- **Ownership** (ADR 0046):
  - The PNGs and the `_detail.tres` data are under `assets/`, so they are "Copyright (c) 2026
    AppCode ApS. All rights reserved."
  - `tools/prerender` is MIT.
  - `assets/CREDITS.md` gets one own-work row per group: the kit, each building batch and the
    cards. Each row names the source model files and "rendered by tools/prerender", with the
    licence "All rights reserved (AppCode ApS)".
- **CLAUDE.md lines, approved by Michael's answer 2** (2026-11-27). The lead edits CLAUDE.md, not
  a row:
  - **Legal,** "Assets: only SVG authored in this repo …": add "or PNG rendered in this repo by
    `tools/prerender/` from the repo's own model data (ADR 0053)".
  - **Layout:** add `tools/prerender/`, the bake of terrain and buildings, 3D models to PNG frames
    (ADR 0053).
  - **Stack:** add one clause saying Forward+ over Vulkan is used only inside the offline bake
    tool, and that the game stays Compatibility.
  CLAUDE.md's Legal, Layout and Stack lines are edited by the lead (#686, approved by Michael's answer 2), before any PNG art merges (P656 / P644). The tool rows (P656a,
  P656b) can merge before that.
- **The `svg-art-style` skill** (ADR 0050 §4's "Stand-alone pictures" bullet, if P630b applied
  it) gets a matching note through the lead. No skill is edited in this PR.

Note (2026-12-15, P781, ADR 0059 §7; the text above stays as accepted): the legal rules above
cover the flipbooks and the crater sheet too: their model data, builders and noise are ours or
Godot's built-ins, with no asset packs, scans or AI images, and the PNGs are © AppCode ApS, all
rights reserved (ADR 0046), with one `assets/CREDITS.md` row per group. CLAUDE.md's Legal line
names them (the lead's edit in the P750 PR).

### 7. Budgets and wiring
| | Today | After | Gate |
| --- | --- | --- | --- |
| Atlas pages (cross-faction) | 2748 / 2594 rows | **Unchanged for building bodies**: same canvases. Heads (16 directions) are trimmed, so within the 40-row tolerance | Every page under 3584. P644-P647 pin the rows |
| Atlas memory | About 86-88 MB | Unchanged | ADR 0027 §4 |
| Ground page | 12 diamonds and fields, about 0.4 MB | The kit: about 80 tiles, about 4 MB (P653) | At most 512 rows of 4096 px (8 MB), the look included |
| Building PNG on disk | 1.38 MB of SVG | About 3.5 MB (7.95 M texels at P653's 0.44 B a texel) | Per frame the ADR 0050 §1 bytes: 3x3 128 KB, 2x2 80 KB, 1x1 48 KB. P653's `vehicle_factory` hull and shadow: 105 KB for both |
| Kit PNG on disk | 0.4 MB | About 4 MB | At most 5 MB |
| APK and web export | — | About +7.5 MB. PNG does not shrink further in the pck, and the SVG it replaces packs 8-10 times | At most +10 MB, reported per PR |
| Mesh (bake only) | Blockouts of 20-40 primitives | At most 60,000 triangles per building (P655's tank: 42,032) | The bake tool refuses more |
| Match-start bake | `atlas_bake_ms` | PNG decode in place of the buildings' SVG raster, plus one pass and readback per player (about 3 M texels, 12 MB) | ADR 0050 §5: at most twice today's on the reference phone. CI reports it (no timing runs in a session) |
| Draw calls | Forecast 18 (ADR 0035 §7) | Sorted world unchanged. Ground: at most +1 (the edge layer) | 19. P656d moves `PerfBases`' constants with their test if it adds the layer |
| 150 units at 60 fps | — | Unchanged at 1x: same quads, the same one page, no material, no per-frame work in the ground layer | P659's phone card |

- **Building frames and damage stages** (ADR 0029, ADR 0034, ADR 0050 A7):
  - The frames per building are today's sheet: `hull` 1, `dmg2` 1, `shadow` 1, `anim` n (each
    crop at most a quarter of the body) and `head` 16. No `dmg1`.
  - `dmg2` (KRITISK) is the same mesh posed with the model's `char` and `hide` rules: charred
    materials and the hidden parts removed. It is rendered at `DAMAGE_SCALE` and cut at the
    sheet's cut row, so the Damage child's trim rule (`IsoAtlas`) holds as it is.
  - KRITISK keeps 20 to 50 % of the intact frame's key coverage (ADR 0029 §5, A7). A charred team
    face is rendered in a non-key material, so it leaves the band wholly.
  - The collapse, the crater, the hit flash and the chips stay view code (ADR 0029).
- **Detail scale** (P655: below about 2 art px is lost at 1x): nothing under 2 art px across is
  modelled (rivets, hinges, fine seams). It would only add noise and triangles.
- **Ground wiring** (`GroundLayer`, `GroundAtlas`; the sim/view split is unchanged):
  - **What it reads.** The view chooses each cell's pieces from the snapshot's terrain grid and
    the map's `ground_look`. Nothing is stored in the sim, and no `data/` file changes: the kit
    description `assets/art/terrain/kit.tres` holds only art mappings, no balance numbers.
  - **The piece choice is a pure static function of:**
    - the cell's and its 8 neighbours' terrain ids;
    - the look;
    - a fixed integer hash of the cell's coordinates, which picks one of up to 4 variants.
    It never uses `randi()` or a `DetRandom` (rule 3). It is unit-tested with tables.
  - **Two tile layers on the one kit texture:**
    - the base layer: one flat piece per cell (a road piece replaces it where a look lays a road);
    - the edge layer: at most one piece per cell (a blend into the lower-priority terrain, a
      shore at water, a cliff lip at rock).
    Both draw their 128 x 64 texel tiles at scale 0.5, as the sorted world draws its 2x art.
  - **The lip rule.** A piece may rise at most 36 texels (18 world px) above its diamond. It may
    only rise over cells that block every move class (rock or water, `TerrainDef.cost` 0 for all
    three). The ground draws at z 0, under the sorted world, so no unit or building can stand
    behind a lip and be drawn over it. A test checks the rule on every shipped map.
  - **Writes.** The first fill writes every cell once. A `map_version` change rewrites the
    changed cells and their 8 neighbours, at most 9 writes per changed cell. There is no
    per-frame work.
  - **Fallback.** A terrain or look with no kit piece uses today's SVG diamond path, so
    `covers_map()` holds and no map shows a hole.
  - The fog, the minimap, `MapView`'s bake and `MinimapImage` are unchanged. They read the sim's
    terrain.
- **Edge pieces by neighbour** (P656g, 2026-11-29; Michael, 2026-11-29: "lav bløde hjørner og
  ujævne sider" for rock, and the water's edge in the colour of the land it meets).
  - *Implementation note (P656g).* `TerrainKit.edge_key` gives a shore, and the new `rock/edge`
    kind, the piece `<own>/<kind>/<neighbour>_<mask>` when the kit has it, else the plain mask;
    the neighbour is the terrain on the mask's (first) edge, the diagonal one for an inner corner.
    Shores come per land (grass, sand, scrub), the bank band in that land's tone with the thin dark
    waterline kept. A rock edge lies on the rock cell itself, with the shore masks: the neighbour's
    ground as a band whose depth wanders between 0.04 and 0.18 tile along the side (0.08 at the
    cell's corners, so bands of neighbouring cells meet) and an outer corner rounded by a circle of
    radius 0.8 tile; at most 35 % of the cell is covered (tested; the worst piece 29 %), so a rock cell still reads as
    blocked and the band never reaches over the passable neighbour. A rock edge toward water, ore or
    another terrain without pieces is none. The standard kit's 72 pieces (`water_shore_*`,
    `rock_edge_*`) come from `models/terrain/water_shore_detail.tres` and `rock_edge_detail.tres`;
    the ground page is **408 rows** of 512. P656h (a hashed choice among edge variants, so a long
    straight edge does not repeat) is still open.
- **Roads are decoration** in a map look's decor list, under `assets/art/terrain/looks/`. They do
  not change movement, because the sim has no road terrain. A road that sped units up would be a
  sim and balance change for a later phase (question 4, answered: decoration only). `HOW_TO_PLAY.md` says roads are only
  looks.
  - *Implementation note (P656f, 2026-11-29).* The decor list is `LookDecorDef`
    (`looks/<look>/decor.tres`, `roads`: cell -> the road mask, the two edges it leaves by). A
    road cell's base piece is `TerrainKit.road_key` of its own terrain instead of its hashed base,
    in the same one write, so the write bound is unchanged; a terrain with no road piece (only
    grass and sand have them) keeps its base. `GroundAtlas` puts the road pieces on the kit page.
    `heron` and `crags` lay two roads each, the second the first's half-turn image, on low grass
    and sand only. **Gap:** `GroundLayer` reads a look's decor only when the look draws from a
    kit, and today no look has its own `kit.tres` (P656c2), so heron's and crags' roads show from
    P656c2 on; until then those maps keep their SVG diamonds and no road. P656f is dormant
    infrastructure: the `terrain-roads` help entry and Michael's look check move to P656c2.
    *P656f2 (2026-11-29):* the road is 0.70 tile of asphalt on a 0.84 tile shoulder (it was 0.36
    and 0.46), the most a road can take inside its own cell; a tank (footprint radius 0.40 to 0.45
    tile) now has most of its hull on it. Michael chose this over two-cell roads. Art only.
    **Hand-over to P694:** roads also come from code: `GroundLayer.decor` (a `LookDecorDef` built
    in code) stands in for the look's file on any kit-drawn map, a map with no look included. The
    generator hands its road cells and masks to the view (for example as a view-only field of the
    generated `MapDef`, like `ground_look`) and the match scene sets `decor` before the first fill.
  - *Implementation note (P656c2a, 2026-11-29).* **A look kit** (`looks/<look>/kit.tres`) is the
    standard kit plus re-baked pieces for the look's own terrains: their bases (at most 4 each),
    the blends and shores of those terrains, and the grass and sand roads; for crags (P656c2b) also
    the rock walls (P656d4). Relief crests and props stay the standard art. Heron's kit replaces
    grass, sand and water and has its own rock and scrub bases: 128 own pieces under `looks/heron/`
    (`heron_*`), baked from `models/terrain/looks/heron/` (the standard models re-tinted; the water
    deeper, with two current lines a base piece that run on from tile to tile), P656g's shores and
    rock edges by neighbour in Heron's tones included. Its ground page is **340 rows** of 512; the wall band is the standard one (no own wall piece). With it Heron Fords
    draws its ground from the kit and its roads show; `terrain-roads` is back in the help. **No
    blend or shore is drawn on a cell whose road piece is drawn** (the road piece carries its own
    ground), so a road runs on across a grass and sand edge. **Rock and scrub must read as blocked
    ground (Michael, 2026-11-29):** Heron's rock bases carry 3 to 5 low boulders and its scrub
    bases 5 to 7 low shrubs, flat ground pieces within the 3-texel bleed like the stones of the
    grass bases: a deliberate exception to the "flat sheet" rule of 2026-11-27 for these two
    blocking terrains. The standard kit's rock and scrub were still flat sheets on every kit map
    (Kestrel Flats included) until P656c2s. `scripts/cloud/install-prerender.sh` installs the bake
    image's pins in a cloud session, read from `scripts/prerender.sh --pins` (the one copy).
  - *Implementation note (P656c2s, 2026-11-30).* **The standard kit's rock and scrub read as
    blocked too:** rock bases 0-2 carry 3 to 5 low boulders (warm grey-brown, inside the P656g rock
    edge; bases 3-8 keep their stones) and the four scrub bases 5 to 7 low shrubs over their tufts,
    Heron's generator in the standard tones. **No seam line along a blend:** a blend's or shore's
    fill is discs, and the discs on its full side reach past the diamond with their darker sides,
    which drew a faint dark line over the neighbouring cell (seen in the zoom-2 captures). The post
    now takes `--ground` for the kit (`prerender.sh --kit` passes it): a 128 x 64 piece's see-through
    texels outside its diamond take the colour 1.5 texels inside its edge, alpha kept; a bridge's
    deck and pier are excepted (raised over the water, their dark sides are their look). Every
    ground piece of the standard and Heron kits was re-baked; the pages keep their rows, measured
    before and after: 408 each (Heron's is 408 since its own shores and rock edges by neighbour, not
    the 340 noted for P656c2a above).
  - *Implementation note (P656h, 2026-11-30).* **Edge variants by hash.** A blend side, and a shore
    or rock edge side towards grass, sand or scrub, has a second piece `<mask>_1`: the same band
    mirrored along its edge (baked from the model's `..side_<edge>_1` parts), so it meets the next
    cell's band at the vertices exactly as the first piece does, in any mix of the two. A rock
    edge's band is symmetric along its edge (whole half-waves), so its mirror would be the same
    piece: its second piece is the band of the side with the other wave count (ne and se, sw and
    nw), moved onto its edge, 0.08 deep at both corners like every rock edge. On a ne or
    nw side the mirrored discs that would rise past the north vertex further than the first piece's
    are slid along the edge, away from it (the north vertex stays clear, as before).
    `TerrainKit.edge_hash` names an edge by one cell and one axis (the ne edge of (x, y) is the sw
    edge of (x, y - 1), the nw edge of (x, y) the se edge of (x - 1, y)), so both cells beside an
    edge get the same hash, and `edge_key` with the cell picks variant `hash % count`. Corners and
    the plain shore sides (the rare fallback) keep one piece. 36 pieces a kit (standard and Heron):
    the ground page is **476 rows** of 512 (7 shelves of 31 pieces; 408 before), pinned in
    `tests/view/test_edge_variants.gd`, so one more shelf would pass the cap.
  - *Implementation note (P656c2b, 2026-12-01).* **A ridge look and relief do not mix:** a look
    kit with `raised_walls` (Curlew Crags) never loads the relief pieces (`WallLayer.load_pieces`),
    and no relief map may use one (`tests/view/test_ridge_band.gd`). Its band is its own raised rock
    and props, 464 rows of 640; with the relief set it would be 702. A relief map with a ridge look
    first needs its own band or page, or the P744 split.
    **The ridge's cast shadow (Michael, 2026-12-01: "shadow only"):** the low edge step (0.27 tall)
    shades the ground at its sunny-side foot, as the bake's sun casts (`ArtShadow.REACH` towards
    +x), so the ridges have a lit and a shaded side. Two flat ground pieces, `rock/shadow/<nw|nw_w>`,
    are baked from `crags_ridge_detail.tres`: a part named `shadow_*` renders only its shadow, cut to
    the diamond, with no edge fade. `GroundLayer` draws them on its shade layer, over the edges, for a
    `raised_walls` kit only: on each cell that is not rock with a rock neighbour at nw. The Crags
    ground page stays at 408 rows; the wall band is unchanged.

**Amendment (Michael, 2026-11-28, P656d step 0: option C, "real occlusion"): raised rock walls
in the sorted world, with silhouettes.** Michael chose option C after the step-0 study: raised
rock walls are drawn in the y-sorted world, so they hide the units and buildings behind them, and
a unit hidden behind a wall shows a silhouette, so it stays readable and tappable. His words,
verbatim: "husk nu vi skal lave det bedste spil" (remember, we are making the best game). He
rejected the cheaper view rule of the step-0 draft (raise only rock whose three back cells are
rock, water or off the map, and keep the ground under the sorted world). That draft is not
adopted. Plan rows P656d1-P656d5 (`docs/plans/2026-11-27-prerender.md`).

This amendment replaces, for rock, three things in §7 above: the lip rule's 36 texels and its
sentence "the ground draws at z 0, under the sorted world, so no unit or building can stand behind
a lip and be drawn over it"; the draw-call row's "Sorted world unchanged. Ground: at most +1"; and
the 150-units row's "no per-frame work". It also changes ADR 0023 §2's z table (a dated note is
placed there). §4's "the sorted world keeps no material" holds as written. The sim, the Commands,
`STATE_FORMAT`, the hashes and `data/` do not change.

- **A1. Which cells rise, and how high.**
  - **Every rock cell rises** when the map's look has the wall pieces (A3). A look without them
    keeps rock flat (its base piece), as the fallback. Rock blocks every move class
    (`TerrainDef.cost` 0 for all three), so no unit or building ever stands on a wall.
  - **`RISE_MAX` is 64 texels (32 world px), one diamond height.** The top of a raised cell
    (c, r) lies exactly on the screen diamond of the cell behind it, (c - 1, r - 1). This is the
    largest raise whose cover stays within ring 1, the three cells behind (c - 1, r), (c, r - 1)
    and (c - 1, r - 1); from 33 px on, ring 2 is covered too. It is Michael's "64-80" at its low
    end, 1.3 times P653's plateau (48.6 texels, 24.3 px).
  - Measured on the five shipped maps (step 0, 4 samples a px), all 628 rock cells raised:

    | Map | Rock cells | Passable cells | Hidden in part at 32 px | Of these wholly | Share of passable |
    | --- | --- | --- | --- | --- | --- |
    | kestrel_flats | 160 | 3,860 | 119 | 89 | 3.1 % |
    | curlew_crags | 396 | 2,740 | 281 | 224 | 10.3 % |
    | heron_fords | 46 | 3,330 | 60 | 36 | 1.8 % |
    | tutorial_basics | 20 | 1,270 | 13 | 11 | 1.0 % |
    | tutorial_drills | 6 | 1,016 | 6 | 4 | 0.6 % |
    | **All** | **628** | **12,216** | **479** | **364** | **3.9 %** |

    At P653's 24.3 px the same 479 cells are touched (364 of them by half or more, none wholly),
    so the lower wall hides no fewer cells, only less of each. No start cell and no ore cell is
    touched at either height. `perf_bases` has 34 rock cells and 26 touched cells.
- **A2. The ground layers stay flat.** Every piece the base and edge layers draw is exactly its
  128 x 64 diamond: blends, shores and roads rise 0. The rock lips of P656c (up to 27 texels into
  the cell behind) are not drawn by the ground layers; P656d4 replaces them with the wall pieces.
  So the edge layer's draw order no longer matters, and the old lip rule becomes: **no ground
  piece rises; all height is in the sorted world.**
- **A3. The wall pieces.** Three kinds per look, from the kit (`kit.tres`, kind names
  `wall_top`, `wall_face`, `wall_rim` on `rock`), re-baked by P656d4 with P653's own cliff method
  (the strata and ragged edge of `docs/proto/p653/tools/build4.py` and
  `tools/prerender/bake_terrain.gd` on `claude/p653-prerender-prototype`):
  - `wall_top/0-3`: the rock base variants, drawn 32 px up (the boulder on one cell in eight, by
    §7's cell hash);
  - `wall_face/se`, `sw`, `s` (both): the front faces, chosen by which of the two front edge
    neighbours (c + 1, r) and (c, r + 1) is not raised. Back faces are never seen and not made;
  - `wall_rim/ne`, `nw`, `n` (both), `inner_n`: the top's ragged back edge where a back neighbour
    is not raised.
  - Each piece is a crop of one 128 x 136 texel canvas whose ground centre is at (64, 104): the
    raised prism fills rows 8 to 136, and at most `RIM_MAX` = 8 texels above it may hold the
    ragged edge. Nothing of a wall piece lies outside the prism except that edge, so a wall casts
    no shadow onto the ground in a sorted piece (a cast shadow, if the look gate asks for one, is
    a ground piece in a later row).
  - The inner-corner stub must not show: two faces that meet round a lower cell end on the
    shared corner. The pieces are made so; the look gate checks it.
- **A4. The sort rule.**
  - One `Node2D` per diagonal row d = c + r that holds a raised cell, a child of `WorldSort`, at
    y = (d + 1) x 16 px: the centre y of every cell on that row. Its children are the row's pieces,
    each at its cell's centre, in the order face, top, rim. The row node does not y-sort its
    children. So a wall cell sorts exactly as a 1 x 1 footprint does (ADR 0023 §2, the centre
    key), and cells on one row never overlap except at their tips.
  - Why it is exact: a unit's ground point is never inside a rock diamond. A point behind the
    cell's two back edges has a smaller y than its centre and is drawn first, so the wall covers
    it; a point in front of the two front edges has a larger y and is drawn after. Against a
    square footprint the separation argument of ADR 0023 §2 holds unchanged, and two raised cells
    of one height are in painter's order by d. Only a unit within half a tile of a cell's east or
    west tip can sort wrongly, by a few px at the tip, as at a building's tip.
  - Per diagonal row, not per cell, so the engine sorts at most cols + rows - 1 more items
    (127 on a 64 x 64 map, 75 on Curlew), not 628.
- **A5. The texture.** The wall pieces are frames of the sorted page (`IsoAtlas.PAGE_SORTED`),
  packed once (they are neutral: no key colour), after every sheet so that no sheet's region
  moves. Interleaved with units and buildings they stay in the sorted world's one batch: same
  texture, no material. The kit's own page (the ground) is never drawn in the sorted world.
  Budget: two states (A6) of about 11 pieces, at most 2 shelves, **at most 224 rows**; the
  cross-faction page goes from 2756 to at most 2980 of its 3584 rows (about +3.7 MB of texture at
  most). `test_iso_atlas_budget` pins it.
  2026-11-28, P656d4b: the stone set (9 wall tops) takes the band to 280 rows (16 pieces, lit and
  dim, which needs 2 shelves); the cap is 288 (`IsoAtlas.WALL_BAND_ROWS_MAX`); the cross-faction
  page goes from 2756 to at most 3036 of its 3584 rows (3044 at the cap).
- **A6. Fog on walls.** The fog (z 4) lies under the sorted world, so it cannot dim a wall. Each
  wall cell shows one of three states, from the local player's fog at that cell:
  - seen: the lit pieces;
  - explored, not seen: a dim copy of the pieces, each texel's RGB times
    (1 - `explored_alpha` / 255) with its alpha kept, exactly what the fog's black does to the
    ground. The copy is made once at the bake, natively (`Image.adjust_bcs` if a test shows it is
    that multiply, else a native blend), never per texel in GDScript;
  - never explored: hidden. The cells behind show their own ground and fog.
  The state changes by a region write, so no batch breaks and no material is added.
  (Note 2026-12-09, P215: the dim now goes toward `FogLayer.fog_rgb`, as the fog does: the draw colour is
  `IsoAtlas.state_colour(true, shade, fog_rgb)`, `k + a * fog / 0.5` per channel, not a plain black multiply.)
  `FogLayer` hands `WallLayer` each cell it patches (and the whole grid on a rebuild); a cell that
  is not a wall costs one byte read. The satellite fade (P235) fades the ground; walls switch to
  their new state when the fade starts. A wall's state steps per cell while the ground fog is
  soft across one tile; the look gate judges it.
- **A7. Silhouettes.**
  - **What shows one:** a ground unit's rig that is shown (own always; an enemy or neutral one
    only where the local player sees it, the rig's own fog rule, so the fog is respected) and
    whose cell is in the near-wall set: a raised cell among (c + 1, r), (c, r + 1),
    (c + 1, r + 1), (c + 2, r + 1), (c + 1, r + 2), (c + 1, r - 1) and (c - 1, r + 1). The set is
    one byte per cell, built with the walls and on a `map_version` change. A rig reads its byte
    when its cell changes: O(1), no search.
  - **How:** each rig has two more `Sprite2D` children, the silhouettes of its Hull and its
    Turret: the same atlas region as the part they copy, written where the part's region is
    written, at absolute z 11 (above the sorted world at 10, under the aircraft at 20 and the bars
    at 30). They are made with the rig and pooled with it, so nothing is allocated per frame.
  - **The shader** (`silhouette.gdshader`, canvas_item, Compatibility and web): one material
    shared by every silhouette, so all of them are **one draw call**. A texel is drawn only where
    a raised cell in front of the unit covers it. With the raise exactly one diamond height, the
    raised cells whose walls cover a point p are exactly the three cells that the ground segment
    from p's flat ground point (u, v) to (u + 1, v + 1) crosses: (floor u, floor v), then
    (floor u + 1, floor v) if frac u > frac v, else (floor u, floor v + 1), then
    (floor u + 1, floor v + 1). The texel is drawn when one of them is raised (a one-byte-per-cell
    mask texture, nearest filter) and its centre y is larger than the unit's ground y. The
    unit's ground y is the sprite's own origin (`MODEL_MATRIX`), so each silhouette sprite stands
    at the rig's ground point with the part's mount folded into its offset. The projection's 32
    and 16 reach the shader as uniforms from `IsoProjection`, which stays the one file that
    holds them.
  - **The look:** an x-ray, not a flat fill: a texel of team colour (saturation at least
    `team_sat_min`) keeps its hue, every other texel is one flat dark body colour, all at the
    silhouette alpha. So own and enemy read apart by their team panels (TEAM_SHARE 30-65 % of a
    unit) with one material for all players. The values are the material's, set by eye at the
    look gate. If Michael prefers a flat fill in each player's colour, that is one material per
    player and one draw call more per player with a silhouette on screen.
  - **Buildings get none.** A wall hides at most 32 px of a building, its pick shape works
    through the wall, and its bar and selection frame draw at z 30 over the wall. The look gate
    may ask for building silhouettes in a later row.
  - A hidden unit's ring and shadow stay on the ground under the wall; its health bar (z 30),
    its projectiles (40) and its effects (50) draw over the wall, as before.
  - The GDScript twin `game/view/WallCover.gd` (static, pure) holds the same three-cell test. It
    is the reference the tests read, the picking's inverse (A8) and the near-wall builder. A CI
    render test of shader against twin joins P644a's xvfb step when that step exists.
- **A8. Picking and placement.**
  - **A tap on a silhouette selects the unit:** `Picker` hits a unit on its lifted centre and
    radius, not on its pixels, and a unit is hit before the ground and buildings, so a hidden
    unit is tapped as a visible one. Box select and double-tap use the units' centres and include
    hidden units. Nothing in `Picker` changes.
  - **A tap on a wall resolves to the wall's cell.** The ground taps (move, the strike's aim, the
    carrier's unload point) go through `WallCover.ground_at(p)`: the front-most raised cell of
    p's three cells (A7), the larger centre y first, gives that cell's centre; with none, the
    flat `IsoProjection.px_to_ground(p)` as today. So a tap on a wall top no longer lands on the
    hidden cell behind it, and the sim's rule for a blocked target applies as for a tap on flat
    rock today.
  - **Placement keeps the flat inverse.** The ghost and its marks draw at z 60, over the walls, so
    a site behind a wall stays readable under the finger; the sim decides what is buildable, as
    today.
- **A9. Other layers.**
  - `GhostMemoryLayer` (remembered enemy buildings, one dim colour) moves from z 5 to **z 12**:
    at z 5 a wall behind a remembered building would draw over its roof. At 12 it draws over
    walls; a remembered building exists only where no own unit sees, so no live unit stands at
    it. Still one draw call.
  - **Air:** aircraft (z 20) draw over walls, unchanged. An aircraft's shadow whose ground point
    lies in a raised cell is drawn 32 px up at **z 19**, so it lies on the wall top and not under
    it: one draw call more while any shadow is on a wall (P656d5).
  - Field props (wellheads) stay at z 1 under the sorted world. On Curlew two wellheads, (27, 19)
    and (27, 35), have a raised cell two rows behind; it covers at most 3 px of the prop's top
    corner. Accepted; no shipped ore cell is touched by a wall.
  - Unchanged: the minimap and `MinimapImage` (rock is the wall), `MapView`'s bake and the
    fallback, the decals and craters (under walls, as on the ground), the move markers.
- **A10. Draw calls and the budget.**
  - On `PerfBases` (code today: `CALLS_FORECAST` 17, `CALLS_STRIKE` 18, `CALLS_WORST` 23; ADR
    0035 §7's 18 / 19 / 25 wait on P216, which has not landed): the edge layer +1 (P656d1), the
    walls **+0** (A5), `GhostMemoryLayer`'s move +0, the silhouettes **+1 while any is on
    screen** (P656d3). So **18** in an ordinary moment, **19** with a unit behind a wall or a
    strike aimed, 20 with both, **about 25** at the worst moment. The constants become 18, 19 and
    25 with a card line clause for the silhouettes. The ordinary moment keeps the gate of 19; all
    figures stay under the trigger of 40 and the ceiling of 60. If P216 lands, it adds its two.
  - 150 units at 60 fps on the 2021 phone: the walls are static (nodes made at match start and on
    a `map_version` change; per tick only the patched fog cells that are walls, per frame
    nothing in script). The engine sorts at most 127 more items and culls the wall sprites off
    screen (Curlew has about 870: 396 tops, 240 faces and the rims). The
    silhouettes cost a byte read when a rig changes cell and fill only on near-wall units (four
    texture reads a texel). No timing figure is claimed here; P659's phone card is the check.
- **A11. Tests (headless).** The wall-piece choice tables (every front and back mask); one row
  node per diagonal at y = (d + 1) x 16; for every shipped map, the sort keys put each raised cell
  after a unit in its ring 1 behind and before a unit in front; every wall sprite shows a region
  of `PAGE_SORTED` and has no material; the three fog states and the write bound (a patch of k
  wall cells writes at most 3 k sprites); the twin's three-cell set equals a brute-force prism
  sweep at 4 samples a px on crafted grids; `ground_at` on tops, faces and flat ground; the
  near-wall bytes; no node made after warm-up over 300 frames; the page pins with the wall band at
  most 224 rows; `RISE_MAX` equals one diamond height (2 x 2 x `IsoProjection.HALF_H` texels);
  no start cell and no ore cell in a raised cell's ring 1 on any shipped map, and the counts of
  A1 pinned per map; the fallback (a look without wall pieces draws no wall and covers nothing).
  Not headless: the shader's output (the CI render test), the look (Michael's gate) and the frame
  time (P659's card).

### 8. Same-scene coherence with SVG units on pre-rendered terrain (ADR 0050 §8)
The sheet shows the SVG units and the pre-rendered buildings on the kit's ground. Recoloured
buildings come from the twin, because the composer is headless. `same_scene.tres` stays frozen
(A8). The ground bands go into a new file, `tools/artgen/same_scene_ground.tres`, which is not
frozen; its bands change through review.

| Band (`same_scene.tres` unless named) | Units (SVG) | Buildings (PNG) | Terrain kit |
| --- | --- | --- | --- |
| Light order (`light_up_min`, `light_left_min`) | yes | yes | On the pieces with raised faces only: cliffs, shore banks, boulders |
| Shadow direction (`shadow_dx_min`) | yes | yes | Yes, for the shadows baked into pieces (boulders, lips) |
| Shadow alpha (0.3-0.4) | yes | yes (shadow frame) | No: baked ground shadows are judged by eye |
| `tone_value`, `tone_sat`, `tone_sat_all_max` | yes | yes | No: they bound a sprite's neutral body, and the ground has no faction or team material |
| Edges (`black_edge_max`, no black outline) | yes | yes | Yes |
| Detail density (30-75 edges per 100 px² at zoom 1) | yes | yes | No. The ground has its own ceiling instead: at most the units' floor (30), so every sprite reads busier than the ground |
| Readability (32 px greyscale, `spread_min` 80) | yes | yes | Measured for every sprite over each kit terrain |
| **New, `same_scene_ground.tres`:** the ground's mean saturation | — | — | At most 0.30 (`tone_sat`'s ceiling), so the ground stays calmer than the panels |
| **New:** ground pixels in a route triad's hue band at a saturation of `faction_sat_min` or more | — | — | At most 5 %, so sand and dirt never eat an orange or blue panel |
| **New:** key band (hue 300 ± 20°, saturation 0.30 or more) | — | — | 0 pixels |

P656e sets the new bands from today's diamonds and the kit, and attaches the sheet. If the kit
fails a band from the frozen file, the row stops and brings its numbers to the architect. Michael
judges the look in P659.

**Amendment (Michael, 2026-11-28, "Ja til alle", at P656c's look gate): the two new ground bands
are judged per scene.** The ground's mean saturation (at most 0.30) and the triad-band share (at
most 5 %) are measured over a rendered scene, not per terrain: P653's water, the reference look
Michael asked for, is about 0.49 saturation and lies wholly in the blue route band, and P653's
light plateau is about 22 % in the orange band. Whether a unit still reads on such ground is
decided by value and saturation contrast, not by hue distance alone: in P656c's team-risk shot a
Kobolt unit in the shallows keeps a 32 px greyscale spread of 120 (hue gap to the water about 9
degrees) and a Signal unit on the plateau 133 (hue gap 4 degrees), both over `spread_min` 80.
P656e writes the scene bands into `same_scene_ground.tres` on that basis.

**Implementation note (P656e, 2026-11-29): how the ground bands are measured, and water.**
`tools/artgen/same_scene_ground.tres` (`SameSceneGroundBands`, measured by `SameSceneGround`) holds
the bands; `same_scene.tres` is untouched.
- **A scene is a shipped map** (Kestrel Flats, Curlew Crags, Heron Fords, Tutorial Basics,
  Tutorial Drills), drawn in the kit as the ground layers draw it: each cell's base piece
  (`TerrainKit.base_key`) with its edge piece (`edge_key`: a blend or a shore) over it, at zoom
  1.0 (64 x 32 px a diamond). Walls, field props and decor are not part of it.
- **The triad share counts land cells only.** The kit's water lies wholly in the blue route band
  (saturation 0.49, 100 % of its pixels), so Heron Fords reads 5.7 % with water counted, over
  Michael's 5 % (question 7). The band stays at 5 % (`triad_share_max`, unchanged) over land, the
  sand and dirt it was written for; water is listed in `triad_skip`.
- **Water is judged by readability instead**, the real risk being team blue on water blue: every
  roster sprite, Facet's blue units included, keeps a 32 px greyscale spread of at least
  `spread_min` (80) standing on each kit terrain, water added (`terrains`). The spread is taken
  over the sprite's box with the ground showing round it.
- The key band is 0 pixels on every kit piece; the density ceiling (30 edges per 100 px²) is
  judged per scene.

| Scene | Mean saturation (max 0.30) | Land in a triad band (max 5 %) | With water counted | Density (max 30) |
| --- | --- | --- | --- | --- |
| kestrel_flats | 0.261 | 0.0 % | 1.7 % | 2.57 |
| curlew_crags | 0.249 | 0.0 % | 0.0 % | 2.52 |
| heron_fords | 0.274 | 0.0 % | 5.7 % | 3.33 |
| tutorial_basics | 0.259 | 0.0 % | 0.4 % | 1.62 |
| tutorial_drills | 0.259 | 0.0 % | 0.2 % | 1.62 |

Readability on the kit: the lowest spread is `power_plant` on grass, 85; on water the lowest is
`power_plant`, 100, and Facet's units read 115 (`renew_artillery`) to 184 (`renew_tanker`).

**Implementation note (P644b, 2026-11-29): Michael's approval, the team share of the 3D buildings
and KRITISK.**
- **Approved.** Michael approved P644b's same-scene sheet (`claude/p644b-shots`,
  `docs/proof/p644b/`) on 2026-11-29 and chose option A: the team colour stays where the buildings'
  `ArtModel`s have it (bands, gantry, rings, lintel), about 10 % of the frame, with no large team
  panels.
- **Michael re-approved under neutral light, 2026-11-29** (the building lights below; warm and
  neutral pairs on `claude/p644b-shots`).
- **TEAM_SHARE, the gate for a detail-1 PNG building:** its coverage (section 4) on the intact
  hull frame is at most the same model's SVG key-band share plus 2 points, and at least 2 %. So the
  bake keeps the team area Michael approved (option A), the `ArtModel`'s own. Not ADR 0050 A3's 30
  to 65 % (detail 2 and up, the units), and not `test_artgen_readability.gd`'s detail-1 band of 2 to
  12 %, which is set on its exact-tone marker measure and reads lower than coverage or the key band
  (today's SVGs read up to 15.0 % by key band and pass it).

  | Id | SVG key-band share | Bake coverage | Gate (SVG + 2) |
  | --- | --- | --- | --- |
  | `vehicle_factory` | 11.2 % | 9.2 % | 13.2 % |
  | `headquarters` | 11.5 % | 10.3 % | 13.5 % |
  | `refinery` | 13.2 % | 11.8 % | 15.2 % |
  | `fossil_airfield` (P644c) | 15.0 % | 16.3 % | 17.0 % |
  | `fossil_space` (P644c) | 13.7 % | 12.7 % | 15.7 % |
  | `fossil_strike` (P644c) | 14.5 % | 12.7 % | 16.5 % |

  The airfield's bake is 1.3 points above its SVG, the one model over: its four flat team pad rings
  show whole in 3D, where the SVG's edge tones hid part of them. Seen and accepted (the lead,
  2026-11-29), inside the gate.
- **KRITISK** (20 to 50 % of the intact key coverage) is measured on the composed stage: the body
  from the cut row down plus the `dmg2` patch at 1 / `DAMAGE_SCALE`. The 3D patch shows more of a
  team face than the SVG did, so `vehicle_factory` read 60.3 %; its detail model chars the lintel
  at `dmg2` (`DetailModel.kritisk_char`, bake only, the `ArtModel` and its SVG unchanged): 30.3 %.
  `headquarters` 35.0 %, `refinery` 41.8 %.
- **How a building is built** (`tools/prerender/BakeBuilding.gd`): the `ArtModel`'s primitives are
  the body (its silhouette, so frames overlay today's canvases), the `_detail.tres` parts lie on
  them, and `dmg2` is the `ArtModel`'s own pose: hidden primitives left out, a char of 75 % or more
  built in the detail model's `char` material, and a detail part follows its pose `group`.
- **Building lights: a neutral sun and fill, the sun at 0.90** (`BakeRig.BUILDING_LIGHT`,
  `BUILDING_SUN_ENERGY`; the lead, 2026-11-29). P644a's twin, measured on the real bakes against a
  re-bake with the team paint in the target colour (`RecolourStats`, section 9), failed Signal under
  the kit's lights: the recolour left too much blue, +5 to +8 in the shades and mid-tones and about
  0 in sunlit highlights. The formula reads the key's share w from the paint's own chroma; where the
  blue fill and the sky dominate, w reads under 1 on pure paint, and Signal's large step down in
  blue is left short (Kobolt hardly moves blue and passed every round). Signal's mean error, bound
  3.5 (fringe bound 2):

  | Round | Sun | Fill | Sun energy | VF hull / dmg2 | HQ hull / dmg2 | Refinery hull / dmg2 | Fringe | Result |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | The kit's lights | 1 : 0.96 : 0.88 | 0.78 : 0.86 : 1 | 0.95 | 4.68 / 3.90 | 4.50 / 5.14 | 5.12 / 5.35 | up to 18 | fails |
  | Mild | 1 : 0.98 : 0.95 | 0.92 : 0.95 : 1 | 0.95 | 3.38 / 2.75 | 3.27 / 3.69 | 3.70 / 3.93 | 0 | fails the mean |
  | Neutral | white | white | 0.95 | 2.84 / 2.31 | refused | refused | 0 | HQ dmg2 clips 2 sentinel pixels |
  | **Neutral, 0.90** | white | white | 0.90 | 2.81 / 2.24 | 2.73 / 2.98 | 3.00 / 3.21 | 0 | **passes** |

  - Milder warm lights still fail on real bakes, so P644a's synthetic "at or below 1 : 0.93 : 0.82"
    is not enough for buildings. The sky ambient (procedural: a blue top, a warm horizon) is
    unchanged in every round and carries the 2.3 to 3.3 that is left.
  - The kit keeps its own lights and sky, so no kit re-bake. Buildings lose the slight warm sun and
    cool fill split of the ground; Michael re-approves the look (warm and neutral shots in pairs).
  - Every frozen same-scene band holds under the neutral lights with no albedo lift.
  - `tests/art/test_recolour_real_bakes.gd` holds the twin on real crops (each building's hull and
    `dmg2`, Signal and Kobolt) to section 9's contract, one rule for every building: a mean of 3.5,
    p99 40, at most 2 % over 12, fringe 2 and no clipped sentinel. Worn-paint chips (metallic and
    grey, so w reads 0) are the twin's remaining misses: at most 0.5 % of a crop, 20/255 at most
    (16 on P644b's, 19 on P644c's lattices).
  - Measured on the full frames under the building lights (mean / p99 / share over 12; fringe 0 and
    no clipped sentinel everywhere), so that a drift shows as a changed number:

    | Id | Signal hull | Signal `dmg2` | Kobolt hull | Kobolt `dmg2` |
    | --- | --- | --- | --- | --- |
    | `vehicle_factory` | 2.81 / 10 / 0.1 % | 2.24 / 9 / 0.1 % | 1.37 / 6 / 0 | 1.20 / 5 / 0 |
    | `headquarters` | 2.73 / 10 / 0.1 % | 2.98 / 11 / 0.1 % | 1.35 / 6 / 0 | 1.46 / 8 / 0 |
    | `refinery` | 3.00 / 10 / 0.2 % | 3.21 / 11 / 0.4 % | 1.44 / 5 / 0 | 1.67 / 6 / 0 |
- **Exposure.** The post's gain stays 1.0: at 1.25 the sentinel clips. The frozen value band
  (0.45 to 0.75) is met by the neutral albedos instead (lighter than the SVG palette's mid tones,
  because the render's light, not a ramp, makes the top faces).

**Implementation note (P644c, 2026-11-29): Michael's approval and the `anim` frames.**
- **Approved.** Michael approved P644c's same-scene sheet (`claude/p644c-shots`,
  `docs/proof/p644c/`) on 2026-11-29: `fossil_airfield`, `fossil_space` with its 16 lift frames and
  `fossil_strike` with its 4 derrick frames, under option A's team area (the gate of P644b's note:
  airfield 16.3 % against 17.0 %, space 12.7 % against 15.7 %, strike 12.7 % against 16.5 %).
- **Michael re-approved under neutral light, 2026-11-29** (the building lights of P644b's note;
  pairs on `claude/p644c-shots`).
- **The `anim` element** is the `ArtModel`'s own (`frame_prims(&"anim", f)`), one PNG per pose frame
  (`<id>_anim_f<N>.png`) on the sheet's `anim` canvas, drawn alone as the generator draws it over
  the body; detail parts do not follow its poses. The shadow casts the body with the element at rest
  (`shadow_prims`).
- KRITISK 37.9 / 25.0 / 46.7 %; frames at most 118 KB; 32 px spread on each kit terrain 112 to 132
  under the building lights (P644b's note), every frozen same-scene band green with no albedo lift.
- The twin on the real bakes, under the building lights, measured on the full frames (mean / p99 /
  share over 12; fringe 0 and no clipped sentinel everywhere). The tall lattices put more paint in
  shade, so p99 and the share over 12 run higher than P644b's, inside section 9's contract. The
  crops of each frame are in `tests/art/test_recolour_real_bakes.gd`:

  | Id | Signal hull | Signal `dmg2` | Kobolt hull | Kobolt `dmg2` |
  | --- | --- | --- | --- | --- |
  | `fossil_airfield` | 2.91 / 12 / 0.9 % | 2.45 / 9 / 0.2 % | 2.15 / 6 / 0.1 % | 2.25 / 5 / 0 |
  | `fossil_space` | 2.88 / 13 / 1.1 % | 2.63 / 12 / 0.4 % | 1.56 / 7 / 0 | 1.68 / 8 / 0 |
  | `fossil_strike` | 3.05 / 11 / 0.5 % | 3.32 / 13 / 1.1 % | 1.79 / 6 / 0 | 1.38 / 5 / 0 |

**Implementation note (P644d, 2026-11-29): the Ironward 3x3 buildings in the game, and their cards.**
- **Approved by Michael 2026-11-29**: the six buildings in the game (both players, intact and below
  a third of health, zoom 1 and 2, both orientations) and the PNG cards beside the SVG cards
  (shots on `claude/p644d-shots`).
- `tools/artgen/owned.tres` lists the six ids of P644b and P644c (`headquarters`, `refinery`,
  `vehicle_factory`, `fossil_airfield`, `fossil_space`, `fossil_strike`). `gen-art.sh` rewrote
  their sheets only (`png = true`, `.png` frame and card paths). Their frames were published with
  `prerender.sh --publish` from the merged detail data on the pinned image: byte-identical to the
  bakes Michael approved. Their SVG frames, cards and imports are deleted;
  `ArtManifest.svg_leftovers` names any that come back, and the manifest test runs it.
- The publish step writes a "Keep File" `.import` beside each building frame (frames are read as
  bytes at match start, as the SVG frames are); kit tiles keep Godot's lossless texture import.
- **Cards** (`BakeCard.gd`, `prerender.sh --card --sheet RES`; the lead's call, keep today's look):
  the SVG card's plate, grid and faction corner (`ArtIcon.plate`, one writer of that look) with the
  posted shadow, hull and anim frame 0 laid at their sheet origins (the moving part at rest, as
  `ArtIcon.card` draws it), the key recoloured to the faction's fixed colour through the twin,
  fitted to `ArtIcon.FIT_PX` with Lanczos on premultiplied alpha, centred. CPU only, headless: the
  sources of its manifest line are the sheet and those frames, and `--check` re-makes it. The twin
  leaves under 0.1 % of a card in the key band (about one team pixel, on edge texels).
- The game's card readers (`CommandBar`, `BuildButton`, `BuildSidebar`, `StrikeControls`) take
  `CommandBar.card_art(type_id)`: the `.png` where one ships, else the SVG. The game does not read
  `owned.tres` (`tools/` is not exported).
- `SameScene` reads a pre-rendered sheet's frames as PNG, recoloured to the player's mid through
  the twin, so the same-scene sheet and audit show the shipped buildings.

**Implementation note (P799b, 2026-12-01): a door is baked as an element, like `anim`.**
- `BakeBuilding.ELEMENTS` (`anim`, `door`, `door_e`) are the parts drawn alone on their own canvas,
  one PNG per frame (`<id>_<part>_f<N>.png`, `bake_model._element`) from
  `ArtModel.frame_prims(part, frame)`, with no detail part. The hull keeps the shut door and the
  shadow leaves the door out (`ArtModel.shadow_prims`, ADR 0060 section 8), so a door frame never
  changes the shadow.
- The Heavy Yard (`vehicle_factory`) is the first: its roller shutter (s6's model lines, P799)
  re-baked hull and dmg2 and its three door frames. `BuildingDoors` shows them as it showed the SVG
  frames. Look approved by Michael 2026-12-01 (the lighter drum kept; `claude/p799b-shots`).

**Implementation note (P805, 2026-12-01): the Oil Works' arm is the second element door.**
- `refinery`'s `door` part is five frames `refinery_door_f0-f4.png` from the same `_element` path:
  the arm (mast, boom, hose, coupling, pump lamp) alone on its canvas, with no hull copy, so the
  hull, dmg2, shadow and item card are byte-identical to before. Its prims follow the model's last
  `broken` line, so no earlier prim's seed moved. `BuildingDoors` shows frame 0 always (ADR 0060
  section 10).

**Implementation note (P803, 2026-12-15): the Salt Hall's arm, the Facet twin of P805.**
- `renew_refinery`'s `door` part is five frames `renew_refinery_door_f0-f4.png` from the same
  `_element` path, in the dock column the P645a detail left free: a white ceramic mast on the
  hall's lid (x 0.45, y 1.18, from the lid at z 0.7), a ceramic boom on the Oil Works' pivot height
  and reach, a pale `brine` hose, a titanium coupling, and `mint` (Facet's lamp material) for the
  coupling ring, the pump lamp and the hose pulse. The prims follow the model's last `broken` line,
  so the hull, `dmg2`, shadow and item card are byte-identical; no emitter moved (P804's points
  hold). No tooling changed.
- The plan line's "near pan's brine shimmering in the pump frames" is not in the frames: a `door`
  prim lies on the +y side (ADR 0060 section 8) and the pans stand at y -0.75, and an element drawn
  over the hull there would also paint over the salt heaps in front of the pans. The pans' pumping
  cue is P804's steam (`AirFx`); the pump frames carry the mint pulse on the brine hose instead.

**Implementation note (P645a, 2026-12-03): the Facet headquarters, refinery and factory, first of
the Facet 3x3 batch.**
- **Approved.** Michael approved the look of the headquarters and the refinery on 2026-12-03
  ("begge bygninger ja, de er ok") and of the factory the same day ("fabrik ok", the dark roof
  included); shots on `claude/p645a-shots`, `proof/p645a/`, `proof/p645a/refinery/` and
  `proof/p645a/factory/`.
- `renew_hq` (the Grid Hub) is pre-rendered in ADR 0050 section 2's faceted form: white ceramic and
  graphite panels on the `ArtModel`'s hexagonal hall and drum (its silhouette, so the frames overlay
  today's canvases). `assets/art/models/renew/renew_hq_detail.tres` adds, as detail parts, graphite
  panel seams, louvred vent plates, glass mullions, a titanium ledge, roof copings, a six-facet
  graphite crown on the drum, mast collars and a cross arm, a roof plate and door header on the
  entrance pavilion, and slats on the three battery cabinets. No part is in the team material, so
  the team area is the `ArtModel`'s own (option A). Parts on the drum follow their pose groups, so
  `dmg2` hides them with the drum's upper stage. Hull 9,872 triangles, `dmg2` 7,728. Frames: `hull`,
  `dmg2`, `shadow` and the beacon's two `anim` frames; the card is baked with `prerender.sh --card`.
  The building lights are P644b's (neutral, sun 0.90); no tooling changed for Facet.
- **TEAM_SHARE** (coverage on the intact hull frame; SVG key-band share + 2 points, at least 2 %):

  | Id | SVG key-band share | Bake coverage | Gate (SVG + 2) |
  | --- | --- | --- | --- |
  | `renew_hq` | 13.6 % | 11.9 % | 15.6 % |

- **KRITISK** on the composed stage: 45.0 % (body from the cut row 280, 280 + `dmg2` patch at
  1 / `DAMAGE_SCALE`, 3,115; of 7,546 intact), inside 20 to 50 %. Frames: hull 120,494 bytes, `dmg2`
  57,735, against 131,072 for a 3x3.
- **The pair** with its P644 counterpart, 32 px silhouettes (`tests/art/test_prerender_pairs.gd`, on
  the PNG frames): `renew_hq` against `headquarters` 0.695 in d06 and in d10 (a building has one
  view), bound 0.85. Against the old SVG `renew_hq` it read 0.759.
- **Same scene and 32 px spread**: the frozen audit and the ground bands are green with `renew_hq`
  on PNG frames (`bash scripts/same-scene.sh`: 0 bands missed); the spread is 148 on grass, sand,
  water, scrub and rock (bound 80).
- **The twin on the real bakes** (full frames, under the building lights; mean / p99 / share over
  12; fringe 0 and no clipped sentinel). The crops are in `tests/art/test_recolour_real_bakes.gd`:

  | Id | Signal hull | Signal `dmg2` | Kobolt hull | Kobolt `dmg2` |
  | --- | --- | --- | --- | --- |
  | `renew_hq` | 2.84 / 11 / 0.1 % | 2.70 / 12 / 0.3 % | 1.93 / 11 / 0.6 % | 1.99 / 10 / 0.1 % |

- **In the game**: `tools/artgen/owned.tres` lists `renew_hq`, `renew_refinery` and
  `renew_factory`; their sheets are `png`; the frames and the cards are published with the manifest
  and their SVG frames, cards and imports are deleted. One fix in
  `ArtManifest.svg_leftovers`: it matched any file starting with `<id>_`, so `renew_hq` also named
  `renew_hq_vehicle`'s SVG frames; it now matches `<id>_<part>` only.
- **`renew_refinery`** (the Salt Hall, 2026-12-03) follows the same recipe:
  `renew_refinery_detail.tres` adds graphite coping and ribs on the three brine pans, weirs across
  the brine, glass mullions and a faceted lantern on the hall, ribs on the glass column, hatches and
  a vent on the tanks and slats on the racks (9,660 triangles hull, 7,624 `dmg2`; frames `hull`,
  `dmg2`, `shadow`; the ArtModel has no `door` or `anim` element). **The dock side is left free**
  for the later dock arm (P803): the +y side, the middle column of the footprint (x from -0.5 to
  0.5, the `dock` cell 1, 3 and the emitter at (0, 1.9)), the dock mouth, its rails and mint lights
  (the ArtModel's own) and the ground in front carry no added part: no lintel, rib or glass mullion
  in that column.
  - TEAM_SHARE 13.7 % against the SVG key-band share 15.7 % + 2 = 17.7 %.
  - KRITISK 51.2 % at first (the pans' middle team band and the hall's band stay at `dmg2`); with
    `kritisk_char` on `tb_b` it is **33.6 %**.
  - Frames: hull 106,673 bytes, `dmg2` 58,180, shadow 1,648 (128 KB = 131,072).
  - Pair `renew_refinery` against `refinery`: 0.670 in d06 and in d10 (bound 0.85;
    `tests/art/test_prerender_pairs.gd`).
  - Same scene green (0 bands missed); 32 px spread 154 on every kit terrain (bound 80).
  - The twin on the real bakes (mean / p99 / share over 12; fringe 0 except 2 on the Signal hull,
    the bound; no clipped sentinel):

    | Id | Signal hull | Signal `dmg2` | Kobolt hull | Kobolt `dmg2` |
    | --- | --- | --- | --- | --- |
    | `renew_refinery` | 2.80 / 9 / 0.43 % | 2.13 / 6 / 0.27 % | 1.97 / 9 / 0.40 % | 1.46 / 7 / 0.27 % |

- **`renew_factory`** (the Assembly Hall, 2026-12-03): `renew_factory_detail.tres` adds graphite
  vent plates with ceramic slats on the two walls, ribs on the upper walls, a ledge under the roof,
  copings on the lid, glazing bars on the flat roof strip and graphite caps on the three vents
  (about 5,600 triangles hull, 5,200 `dmg2`; to 6,000 triangles; frames `hull`, `dmg2`, `shadow`).
  **The two doors are elements, as in P799b**: `door` (the +y door, `renew_factory_door_f0-f2.png`)
  and `door_e` (the +x door, `renew_factory_door_e_f0-f2.png`) are baked alone on their sheet
  canvases from `ArtModel.frame_prims`, with no detail part; the hull keeps both doors shut and the
  shadow leaves them out. The two door columns, x within 0.55 on +y and y within 0.55 on +x (the
  `exit` cell 1, 3), carry no added part.
  - **The roof glass is `GROUND` kind** (a model-data choice, no tooling change): flat glass with a
    small mottle (`grain` 0.2 / 0.12 / 0.06) keeps the hull's PNG under the 128 KB bound, where the
    glass kind's plate noise made it 132 to 134 KB. Ceramic 0.95, glass 0.27 / 0.35 / 0.36 and
    graphite 0.42 / 0.46 / 0.49 are the values that bring the frozen `value` band (0.45 to 0.75)
    over its floor (0.395 with the first, darker roof) without a recolour miss: a brighter roof read
    2.2 to 2.6 % of Kobolt team pixels over 12, because the thin team rails sit on it.
  - TEAM_SHARE 9.86 % against the SVG key-band share 11.23 % + 2 = 13.23 %.
  - KRITISK 51.5 % at first; with `kritisk_char` on `post_r` it is **48.4 %**, a thin margin (the
    broad team band stays at `dmg2`).
  - Frames: hull 124,566 bytes, `dmg2` 75,566, shadow 1,615, doors 1,529 to 4,074 (128 KB =
    131,072).
  - Pair `renew_factory` against `vehicle_factory`: 0.658 in d06 and in d10 (bound 0.85).
  - Same scene green (0 bands missed); 32 px spread 119 on every kit terrain (bound 80).
  - The twin on the real bakes (mean / p99 / share over 12; fringe 0; no clipped sentinel):

    | Id | Signal hull | Signal `dmg2` | Kobolt hull | Kobolt `dmg2` |
    | --- | --- | --- | --- | --- |
    | `renew_factory` | 2.59 / 11 / 0.08 % | 2.69 / 9 / 0 | 2.00 / 14 / 1.69 % | 1.54 / 5 / 0 |

- Michael's look check of the Facet building is a gate before the merge (proof sheets: the pair on
  grass and sand, both orientations, zoom 0.75, 1 and 1.5).

**Implementation note (P645b, 2026-12-07): the Facet airfield, space centre and strike site, the
rest of the Facet 3x3 batch.**
- **Approved.** Michael approved the airfield on 2026-12-07, its light on the tower and no mast by
  its pads (see below). The first
  space centre and strike site (a launch tower and a spark column) he sent back the same day:
  **grounded, down-to-earth buildings that show what they do** (look only; gameplay and names
  unchanged). He approved the redrawn pair on 2026-12-07 ("Ja det ser godt ud"). The shots are on
  `claude/p645a-shots`: `proof/p645b/airfield/` and `proof/p645b/v2/` (62c1e3cc).
- **`renew_airfield`**: `renew_airfield_detail.tres` puts white ceramic and graphite panels on the
  `ArtModel`'s four pads, its hexagonal terminal, its control pylon and its two cells. The frames
  are `hull`, `dmg2` and `shadow`. A slim floodlight mast over the left pad, added first to bring
  the pair with `fossil_airfield` from 0.854 under the 0.85 bound, is gone again: Michael,
  2026-12-07, "Fint med lys på tårnet, så skal masten der står ude i landingspladsen bare fjernes"
  (the light is on the tower, so the mast out on the landing area goes). The tower's beacon keeps
  the pair at 0.821.
  **No lamp stands on a landing pad** (Michael, 2026-12-07): the pads keep their ring, their cross
  and their team band, and the light sits on top of the control tower (the pylon) as a mint beacon
  on its lid (`ArtModel`), which makes the hull canvas 6 rows taller (384 x 218).
  `test_airfield_art` pins the rule: no mint part on a pad, and the pylon's topmost part is mint.
  Its check that no pad is hidden reads the Glide Deck's own team ring round each pad centre (half
  its 12 points at least: the back pad shows 7, behind the terminal's front, the others 12; a spot
  with no pad shows 1 to 4); the Derrick pads keep their lamp-mark check. A second test keeps
  every part of the model and its detail data under 0.3 tile within 0.6 tile of a pad's centre,
  so no mast or lamp stands on or by a pad. The airfield's mint (the beacon and a small light)
  bakes as plain lit colour (`kind` GLASS, as Ironward's `lamp`), not as an emissive LAMP, whose
  emission (`base * 1.6`) clips mint to white.
- **`renew_space` (Zenith)** is redrawn in the `ArtModel` as a control centre. It has a two-storey
  ceramic and glass lab wing and a lower office block with a glass lobby. A lattice antenna mast
  stands beside them, and a large dish sits on a pedestal above the roof. There is no tower, rocket
  or craft. The footprint and the emitter order are kept. The `launch` emitter is now at the dish
  face. The 12 `anim` frames turn the dish 0 to 30 degrees and back; an `anim` element may not
  hide a part, so it is no longer a blinking lamp. `dmg2` blows the glass, chars the bands, drops
  the pedestal and bends the mast. A slim graphite core runs up the lattice mast (detail data,
  in the mast's two pose groups): without it the thin rods break into dots at 32 px, and the
  default view read as 5 pieces against the bound of 3 (`test_space_centres.gd`); with it, 1.
- **`renew_strike` (Dusk Array)** is redrawn as a launch site on the ground. A ceramic missile
  (team band, nose cone, four fins) stands ready on a hardened graphite pad, with walls and a ramp.
  Beside it are a lattice gantry with an arm, a control bunker and two fuel tanks. The `launch`
  emitter is at the missile's tip, so StrikeFx's light seed leaves from it; the effect is
  unchanged. The 4 `anim` frames run one light along the pad. `dmg2` drops the nose and the arm
  and bends the gantry. The hull canvas grows to 384 x 314 for the missile.
- The style guide's section "Grounded Facet buildings" (`assets/art/STYLE.md`) records the rule for
  the Facet buildings. Ironward's Skyrig and Deep Bore (`fossil_space`, `fossil_strike`) follow it
  when they are next built, as their own row.
- **The gates** (TEAM_SHARE against the SVG key-band share + 2; KRITISK on the composed stage; the
  frames against 131,072 bytes for a 3x3; the pair at 32 px in d06 and d10, bound 0.85; the 32 px
  spread on every kit terrain, bound 80):

  | Id | SVG share | Coverage (gate) | KRITISK | Hull / `dmg2` / shadow bytes | Pair | Spread |
  | --- | --- | --- | --- | --- | --- | --- |
  | `renew_airfield` | 15.76 % | 14.54 % (17.76) | 40.6 % | 85,598 / 47,348 / 2,261 | 0.821 | 140-144 |
  | `renew_space` | 15.33 % | 13.84 % (17.33) | 40.8 % | 107,305 / 64,851 / 2,759 | 0.518 | 169 |
  | `renew_strike` | 11.83 % | 10.90 % (13.83) | 40.7 % | 95,042 / 53,001 / 2,237 | 0.519 | 129-130 |

  The `anim` frames are 15,302 to 19,497 bytes (space) and 346 to 367 (strike). The pairs are
  against `fossil_airfield`, `fossil_space` and `fossil_strike`. Same scene green
  (`bash scripts/same-scene.sh`: 0 bands missed).
- **The twin on the real bakes** (full frames, under the building lights; mean / p99 / share over
  12; fringe 0 except 1 on the Signal strike hull, bound 2; no clipped sentinel):

  | Id | Signal hull | Signal `dmg2` | Kobolt hull | Kobolt `dmg2` |
  | --- | --- | --- | --- | --- |
  | `renew_airfield` | 2.24 / 9 / 0 | 2.09 / 9 / 0 | 2.75 / 10 / 0.04 % | 3.27 / 10 / 0 |
  | `renew_space` | 2.86 / 11 / 0.15 % | 2.99 / 10 / 0.36 % | 1.73 / 8 / 0 | 1.68 / 7 / 0 |
  | `renew_strike` | 2.69 / 10 / 0.13 % | 2.10 / 10 / 0 | 2.24 / 12 / 0.74 % | 1.73 / 7 / 0 |

- **The hull crop of `renew_strike`.** The real-bake suite takes the hull crop at (103, 143), not
  at the densest-team window, which held three highlight pixels on the bunker's left wall: full
  frame (88, 214), (88, 215) and (88, 217). There the Signal truth differs from the sentinel render
  by 25, 25 and 24/255. Their key weight reads 0 (a pale grey-blue highlight, not paint the twin
  can find), so the twin leaves them as they are. That is over the shared 20/255 rule for a pixel
  with no key (`test_each_truth_differs_from_its_source_only_on_the_team_paint`), and the rule
  stays as it is for every building. The three pixels are not hidden:
  - the full-frame contract above counts them and passes;
  - a 16 x 16 crop of the same bake from (80, 207) (`src_renew_strike_hull_bevel.png`,
    `truth_signal_renew_strike_hull_bevel.png`) pins them at crop (8, 7), (8, 8) and (8, 10). The
    twin's error there must stay at most 30/255
    (`test_the_three_bevel_pixels_of_the_strike_hull_stay_within_their_bound`), so a regression
    in that bevel still shows.
- **In the game**: `tools/artgen/owned.tres` lists the three. Their sheets are `png`. The frames
  and the cards are published with the manifest, and their SVG frames, cards and imports are
  deleted.
- **The pages.** PNG frames are keyed per player (`IsoSheetDef.keyed()`), so a building's
  unkeyed `anim` frames gain a copy in their own faction's mirror class when it moves to PNG.
  Canvases that are kept therefore still move the Lumen mirror page. The flat Lumen mirror page
  goes from 2784 to 2855 rows. The relief pages are 3314 (cross), 3381 (Derrick) and 3323 (Lumen),
  all under the 3544-row bound. The kit rooms are 698 (relief cross), 631 (relief Derrick), 689
  (relief Lumen, from 845) and 586 (mission cross), all at least the 532 floor (`BAND_STANDARD`
  468 + P744's 64).

**Implementation note (row 109, 2026-12-08): the Flight Yard's light on its tower.**
- Michael's airfield rule of 2026-12-07 (see the P645b note) holds for Ironward's Flight Yard
  (`fossil_airfield`) too: no light and no mast on or by a landing pad; the light is on the tower.
  - The pad crosses are `iron` (a dark cross, as the Glide Deck's), not `lamp`.
  - The detail data's 16 small lamps on the pad edges (four a pad) are gone.
  - The lamp on the steel mast's cab roof is the airfield's light. It grows from 0.1 to 0.18 tile
    so it reads at zoom 1.
  - The canvas is unchanged (384 x 206), so no page moves. Three low rust drums (under 0.3 tile) by
    the front pad's corner stay: they are neither a light nor a mast.
- `test_airfield_art` holds the rule for both airfields:
  - the tower's topmost part is the light (`lamp` on the Flight Yard's mast, `mint` on the Glide
    Deck's pylon);
  - no model or detail part in a pad's zone rises over 0.3 tile or is of the light's material
    (zone: within 0.47 tile of the centre on both axes for the square pad, 0.6 tile for the round
    one). On the old model it fails ten times a pad.
  - Each pad shows its own team ring (12 points, at least half), now on both airfields: the Flight
    Yard's lamp-mark check went with the lamps.
- The gates, on the published frames:
  - TEAM_SHARE 16.52 % against the SVG key-band share 15.12 % + 2 = 17.12 % (16.42 % before);
  - KRITISK 38.1 %;
  - frames: hull 78,667 bytes, `dmg2` 43,517, shadow 1,848;
  - pair with `renew_airfield` 0.821;
  - 32 px spread 106 on every kit terrain;
  - same scene green;
  - the twin on the real bakes (mean / p99 / share over 12): Signal hull 2.88 / 12 / 0.89 %,
    Signal `dmg2` 2.35 / 8 / 0.11 %, Kobolt hull 2.15 / 6 / 0.05 %, Kobolt `dmg2` 2.25 / 4 / 0;
    fringe 0, no clipped sentinel.

**Implementation note (P646a, 2026-12-08): the five Ironward 2x2 buildings.**
- **Approved.** Michael saw the five proofs on 2026-12-08 ("generelt syntes jeg Ironward,
  bygningerne er mere detaljeret og pænere"). The shots are on `claude/p645a-shots`, in
  `proof/p646a/`.
- `barracks` (the Bunkhouse), `power_plant`, `fossil_engineering` (the Drafting Hall),
  `fossil_radar` (the Signal Mast) and `fossil_weld_shed` are pre-rendered on their ArtModels'
  silhouettes and canvases:
  - each has its `<id>_detail.tres`;
  - `tools/artgen/owned.tres` lists them, and their sheets are `png`;
  - their frames and cards are published with the manifest, and their SVG frames, cards and
    imports are deleted.
- The `anim` elements are baked alone from `frame_prims`, as P644c and P799b say: the power plant's
  4 fan frames, the Signal Mast's 16 antenna frames and the Weld Shed's 8 arm-and-arc frames.
- **Option A, deepened team parts** (lead's call, 2026-12-08). On two buildings the detail data
  makes some of the ArtModel's own team parts deeper. These are not new panels, and the coverage
  stays under the SVG share + 2.
  - Power plant: the three fan rings grow from 0.08 to 0.12 tile tall, and the second stack's
    ring from 0.14 to 0.18. The thin rings were mostly antialiased edge, and the Signal `dmg2`
    mean was 3.63 to 3.71, over the bound of 3.5. With the deeper rings it is 3.38, and the
    coverage rises about 0.5 point, to 16.92 %.
  - Weld Shed: the three bottle collars grow from 0.07 to 0.16 tile. `dmg2` kept almost no team
    paint, and KRITISK read 16.9 %, under the floor of 20 %. With the deeper collars it reads
    22.7 %, and the coverage rises about 1 point, to 13.98 %.
- **Palette choices**, in each building's detail materials:
  - a lighter `concrete` on the Bunkhouse, the power plant and the Weld Shed, for the 32 px spread;
  - lighter `steel` and `iron` on the power plant: the same-scene `value` band read 0.436, under
    its 0.45 floor;
  - a greyer bottle `olive` on the Weld Shed, against recolour edge error next to the team paint;
  - a darker rust roof on the Bunkhouse, for its 32 px spread;
  - the Drafting Hall's `team` material at roughness 0.8 (the house value is 0.5): at 0.5 the
    bomb's two rings clipped the sentinel on 22 lit hull pixels, and `post` refused the frame.
- **The bake places posed rods and spheres.** `BakeBuilding.emit` built a `rod` from its rest
  ends and a `sphere` at its rest centre, so a pose's moves left them where they stood:
  - the Weld Shed's arc stood still while its arm swung;
  - four of its eight frames were copies of others, which `test_repair_building_art` caught.

  They now go through `ArtPrim.place`, as every other shape does in `ArtMesh.faces`, and
  `test_bake_building` pins it. The same fault sits in two published bakes: the KRITISK frames of
  `renew_space` (the `mast_up` rods do not bend over with the mast) and `renew_strike` (the
  `gantry` rods stand while the gantry bends). They are re-baked in their own row, as a look
  change for Michael.
- **The gates** (TEAM_SHARE against the SVG key-band share + 2; KRITISK 20-50 %; at most 81,920
  bytes a frame for a 2x2; the pair at 32 px in d06 and d10 against the Facet counterpart, bound
  0.85; the 32 px spread on every kit terrain, bound 80):

  | Id | SVG share | Coverage (gate) | KRITISK | Hull / `dmg2` / shadow bytes | Pair | Spread |
  | --- | --- | --- | --- | --- | --- | --- |
  | `barracks` | 14.50 % | 12.67 % (16.50) | 30.6 % | 50,404 / 26,631 / 1,066 | 0.525 | 87-126 |
  | `power_plant` | 18.92 % | 16.92 % (20.92) | 36.5 % | 60,271 / 31,254 / 1,209 | 0.623 | 91-125 |
  | `fossil_engineering` | 12.85 % | 12.64 % (14.85) | 43.9 % | 43,984 / 22,578 / 1,212 | 0.774 | 109 |
  | `fossil_radar` | 14.36 % | 11.85 % (16.36) | 28.7 % | 51,197 / 28,004 / 1,309 | 0.502 | 113 |
  | `fossil_weld_shed` | 14.61 % | 13.98 % (16.61) | 22.7 % | 59,382 / 23,359 / 1,154 | 0.812 | 120-133 |

  The pairs are against `renew_barracks`, `renew_power`, `renew_engineering`, `renew_radar` and
  `renew_drone_dock`. The `anim` frames are 2,751 to 3,142 bytes (power plant), 2,403 to 7,286
  (Signal Mast) and 2,420 to 2,692 (Weld Shed). At 32 px every default view is at most 3 pieces;
  the Signal Mast's open lattice reads as 1 piece in the hull and in all 16 frames. Same scene
  green (`bash scripts/same-scene.sh`: 0 bands missed).
- **The twin on the real bakes** (full frames; mean / p99 / share over 12; fringe 0 and no clipped
  sentinel on every frame):

  | Id | Signal hull | Signal `dmg2` | Kobolt hull | Kobolt `dmg2` |
  | --- | --- | --- | --- | --- |
  | `barracks` | 3.04 / 8 / 0 | 2.76 / 6 / 0 | 1.61 | 1.46 |
  | `power_plant` | 3.23 / 11 / 0.39 % | 3.38 / 11 / 0.17 % | 1.76 | 1.93 |
  | `fossil_engineering` | 2.81 / 13 / 1.02 % | 2.12 / 6 / 0 | 1.56 / 7 / 0.12 % | 1.41 / 4 / 0 |
  | `fossil_radar` | 2.80 / 12 / 0.37 % | 3.29 / 15 / 1.88 % | 1.57 / 6 / 0 | 2.13 / 8 / 0 |
  | `fossil_weld_shed` | 2.47 / 10 / 0.14 % | 3.26 / 12 / 0.52 % | 1.48 | 1.70 |

  The Kobolt cells with one number give the mean only. The Signal Mast's `dmg2` is the thin
  margin (1.88 % over 12 against 2 %). Even the bare ArtModel body read 2.34 % there, and decks in
  the mast's second and third stages pushed it to 2.56 %, so the detail keeps one deck. The
  real-bake suite (`tests/art/test_recolour_real_bakes.gd`) holds a hull and a `dmg2` crop of each
  building, each the window with the most team pixels that keeps the suite's "the truth moves only
  the team paint" rule.
- **The pages.** PNG frames are keyed per player (the P645b note), so the Derrick League's mirror
  page grows from 3007 to 3016 rows. Its relief kit room goes from 631 to 627, and the mission
  cross room from 586 to 587. Every room is at least the 532 floor.

**Implementation note (row 111, 2026-12-08): Zenith and Dusk Array re-baked with the rod fix.**
- P646a's bake fix (posed rods and spheres go through `ArtPrim.place`) is applied to the two Facet
  buildings that carried the fault. The re-bake changes these frames:
  - `renew_space`'s KRITISK frame: the upper mast now bends over in one piece; before, its rods
    stood apart from the bent top.
  - `renew_space`'s dish frames 1 to 11: the feed-horn boom now turns with the dish. Frame 0, at
    rest, is unchanged.
  - `renew_strike`'s KRITISK frame: the gantry's legs now bend with its platforms.
- The intact hulls, the shadows and the cards are unchanged; the proof is on `claude/p645a-shots`,
  `proof/r111/`.
- The gates on the re-baked frames:
  - KRITISK: `renew_space` 40.8 % (unchanged), `renew_strike` 41.2 % (was 40.7 %).
  - `dmg2` bytes: 65,921 and 53,455.
  - Recolour: within ADR 0053's bounds, with the numbers in the PR.
**Implementation note (P646b, 2026-12-08): the Ironward gun turret and flak tower, the first
pre-rendered heads.**
- **Approved.** Michael approved the proofs on 2026-12-08 ("P646b, ironward bygningen er ok"); the
  shots are on `claude/p645a-shots`, in `proof/p646b/`. The radio aerial at the back corner (the
  ArtModel's own, group `aerial`) stays. In game the head is drawn at every damage stage and covers
  most of it.
- `defence_turret` and `fossil_aa` are pre-rendered on their ArtModels' silhouettes and canvases:
  - each has its `<id>_detail.tres`, with `hull` and `head` parts;
  - `tools/artgen/owned.tres` lists them, and their sheets are `png`;
  - their hull, `dmg2`, shadow and 16 head frames and their cards are published with the manifest,
    and their SVG frames, cards and imports are deleted.
- **Three tool changes**, each with its test:
  - **Heads in the bake.** `bake_model._parts` gave a building only `hull` and `dmg2`, and
    `BakeBuilding.build` built the hull alone. A building's `head` or `turret` is now baked from its
    own ArtModel primitives with the detail parts of that part, in every direction its sheet has,
    as a unit's head is (`test_bake_building`).
  - **Head boxes from alpha.** `ArtSheet.of` drew every directional box from the SVG polygons. A
    baked head can reach past that outline: the flak tower's d08 head starts 2 rows above its SVG
    box, so the atlas would have cut its top. A png sheet's one-frame directional boxes now come
    from the published PNG's alpha, plus `BOX_CLEAR_PX`. `test_prerender_head_boxes` holds every
    pre-rendered head box to its frame's alpha, fails on the SVG boxes, and checks that no box is
    the whole canvas. These are the tight boxes the P646b and P647b rows ask for.
  - **The head on the card.** `BakeCard` drew the shadow, hull and anim frame 0, so the turret's
    card showed no gun. It now seats the head's direction-6 frame at the mount, as `ArtIcon.card`
    does for SVG cards (`test_bake_card`).
- **Palette.** Both heads take a greyer `olive` (0.518, 0.533, 0.482). With the house olive the
  head's Signal recolour read a mean of 4.19 and 9.5 % over 12. No team part is deepened.
- **KRITISK** is measured as the shipped rule does (`DamageSupport.key_share`, the hull and its
  `dmg2` pose, never the head): turret 28.1 %, flak tower 30.5 %. With the head's ring counted
  they would read 47.5 % and 64.0 %. Whether a head counts at KRITISK is its own row (114),
  for every head building.
- **The gates:**

  | Id | SVG share | Coverage (gate) | KRITISK | Hull / `dmg2` / shadow / largest head bytes | Pair d06 / d10 | 32 px |
  | --- | --- | --- | --- | --- | --- | --- |
  | `defence_turret` | 15.37 % | 14.35 % (17.37) | 28.1 % | 18,088 / 9,021 / 823 / 7,225 | 0.796 / 0.771 | 1 piece, spread 112 to 116 |
  | `fossil_aa` | 15.97 % | 15.06 % (17.97) | 30.5 % | 15,197 / 7,200 / 884 / 10,683 | 0.649 / 0.628 | 1 piece, spread 115 to 123 |

  - Coverage is the hull with the head seated at d06.
  - The byte bound is 49,152 a frame for a 1x1.
  - The pairs are against `renew_defence` and `renew_aa`, still SVG.
  - At 32 px every one of the 16 head directions is one piece, and the barrels hold together.
- **The twin on the real bakes** (full frames; mean / p99 / share over 12; fringe at most 1, no
  clipped sentinel):

  | Id | Signal hull | Signal `dmg2` | Signal heads (worst) | Kobolt heads (worst) |
  | --- | --- | --- | --- | --- |
  | `defence_turret` | 2.75 / 11 / 0 | 2.95 / 8 / 0 | 3.35 / 11 / 0.63 % | 2.15 / 9 / 0.63 % |
  | `fossil_aa` | 2.36 / 7 / 0 | 2.45 / 6 / 0 | 3.16 / 12 / 0.79 % | 1.75 / 7 / 0.82 % |

  - The Kobolt hull and `dmg2` read at most 1.36 / 4 / 0.
  - The real-bake suite holds a hull crop and a direction-6 head crop of each building. Their
    `dmg2` patches hold under the suite's 300 team pixels, so their numbers are the full frames
    above.
- **The pages.** The PNG heads' tight boxes take rows off the pages they share:
  - the flat cross page goes from 2978 to 2974 rows, and the Derrick League's mirror page from 3016
    to 3015;
  - the mission default cross page goes from 2967 to 2965;
  - on P687d's sorted shadows, the relief pages are 3425 (cross, from 3422), 3437 (Derrick, from
    3448) and 3367 (Lumen); the worst look is the crags cross at 3464, under 3544;
  - the kit rooms are 587 (relief cross, from 590), 575 (relief Derrick, from 564) and 645 (relief
    Lumen), all at least the 532 floor;
  - the every-sheet mission class's room goes from 505 to 475, its measured floor since P687d (lead,
    2026-12-08). The head frames are keyed per player, and their boxes are already tight from alpha,
    so nothing in this row wins the rows back. The class is no shipped mission: the shipped missions
    stay held to P744's floor (`test_every_mission_page_with_its_neutral_...`). 475 is 7 rows over
    today's band, which triggers row 98's atlas trim (anim and door frames into tight boxes, a team
    copy only where there is team colour).

**Implementation note (row 98, 2026-12-08): the atlas trims the pre-rendered loops and doors frame
by frame.** This is a page lever only; no px changes, so it has no Michael gate.
- **What.** On a pre-rendered sheet, a one-view part with several frames (an `anim`, `door` or
  `door_e`) gets a box per frame, like a head (`IsoSheetDef.has_boxes`). `ArtSheet._png_boxes`
  writes it as the frame PNG's alpha bounds plus `BOX_CLEAR_PX`. The atlas crops it out of the
  untrimmed raster, as ADR 0036 §15 does for directional frames.
- **Unchanged.** The PNGs, canvases and origins are untouched; SVG sheets are unchanged and write no
  such boxes.
- **Callers.** Every live frame write already goes through `WorldSort.show_base`, which sets the
  frame's own offset. Three callers that read the offset another way now use it:
  - the gallery's `AnimPlay`;
  - the ghost's anim (`GhostLayer`);
  - a building's `rise`, which takes the highest frame of the loop.
- **Proof.** `test_prerender_head_boxes.gd` cuts every trimmed frame out at its box, as the atlas
  cuts it at bake 1.0, and puts it back at the box's corner. Each result equals its PNG byte for
  byte, and each box is smaller than its canvas. Eleven sheets get loop boxes: fossil_radar,
  fossil_space, fossil_strike, fossil_weld_shed, power_plant, refinery, vehicle_factory,
  renew_factory, renew_hq, renew_space and renew_strike.
- **Dropped.** The other lever, one copy of a part with no team colour, was measured and dropped
  (lead, 2026-12-08). Only five anims qualify, and it moved the rooms by −3 to +22 rows.
- **Pages.** The flat pages fall to 2710 (cross, from 2974), 2671 (Derrick, from 3015) and 2705
  (Lumen, from 2855). The relief pages fall to 3199, 3117 and 3191.
- **Kit rooms.** They grow to 813 (relief cross), 895 (relief Derrick) and 821 (relief Lumen). The
  every-sheet mission class grows from 475 to 733, so P744's 532 floor holds for it again, as for
  every other class.
- **Mission page.** The mission page with the captives and the main band is 3274 (from 3503).

**Implementation note (P647a, 2026-12-08): the five Facet 2x2 buildings.**
- **Approved.** Michael approved the proofs on 2026-12-08 ("P647a ja"), the dark graphite pads, the
  radar's matte team material and the drone dock's lamp housing included; the shots are on
  `claude/p645a-shots`, in `proof/p647a/`.
- **After the proof, `renew_power` gained a light titanium strip along its front edge and a titanium
  pad under each turbine.** The same-scene check had read it at value 0.447, against a 0.45 bound.
  The before/after is `proof/p647a/renew_power/before_after.png`, sent to Michael with this PR.
- `renew_barracks`, `renew_power`, `renew_engineering`, `renew_radar` and `renew_drone_dock` are pre-rendered on their `ArtModel`
  silhouettes, each with a `_detail.tres` in Facet's white ceramic, titanium, graphite and glass
  at the density of its Ironward counterpart from P646a (88 to 181 parts). `tools/artgen/owned.tres`
  lists them; their sheets are `png`, the frames (with the barracks' 2, the power plant's 6, the
  radar's 16 and the drone dock's 8 anim frames) and item cards are published with the manifest,
  and their SVG frames, cards and imports are deleted. The cards are baked with
  `prerender.sh --card`.
  - Barracks: panel joints, hex wall vents, glass mullions with ledges, a framed door with a
    canopy, roof coping, skylight and vents, rails and cell lines on the solar panels, a rotunda
    with lantern posts and a signal pole.
  - Power: bolt rings, service doors, collars, ladders and anemometer on both turbines; louvres,
    a framed door and three ceramic bushings on the transformer house; louvres and vents on the
    battery cabinets; conduits, bollards and light paving.
  - Engineering: facet joints, a roll door and ribbon posts on the 16-sided drum, a lid with
    coping, units and a lantern; rails, a carriage and a console on the bench; ring bolts and
    clamps on the lens stand; vents, coolant lines and a bottle bank.
  - Radar: facet joints, a hatch, glass posts and rails and lid coping on the hex relay house, a
    mast base with a bolt circle and a laddered lower pole, a generator, a conduit and hex
    battery pods.
  - Drone dock: a pylon with a hatch and ribs, rim ties and struts, deck rails, radial joints,
    docking pins on the seven cradles, arms and rotors on the parked drones, a charging bench with
    a console, a mast with a dish.
- **Judgement calls** (all shown in the proofs and approved):
  - Dark graphite pads (`hole`) pave the yards of the radar and the drone dock: the radar's 32 px
    spread was 75.6 to 77.8 without them and is 81.7 with them. The power plant's first bake read
    value 0.447 in the same-scene audit (bound 0.45), so it has a light titanium strip along its
    front edge and a titanium pad under each turbine (proof 0.629 pair, spread 110.8).
  - The radar's `team` material is metallic 0.35 and roughness 0.8 (the house value is 0.12 and
    0.5): its turning arrays clipped the sentinel on 1 to 192 pixels of six frames at 0.12 and 0.5,
    and on 12 at roughness 0.95 without metal; 0.35 and 0.8 leave none. The other four keep the
    house material.
  - The radar's KRITISK read 68 to 81 % because the team band survives in `dmg2` while the hull
    team is small. Its hull has an overlay in the same team material (`tbx`, two faces of the
    band, 0.004 proud) that `kritisk_char` chars at `dmg2`: the intact picture is unchanged and the
    patch loses the two faces (option A of P646a: the model's own team parts, no new panel).
    KRITISK is 43.9 %.
  - The drone dock's bench lamp (`ArtModel`) sat on the team band's edge, and its `dmg2` recolour
    error was 6 % over 12; a graphite housing over it, with the lamp on top, brings it to 0.
  - Mint is the plain lit colour (`kind` GLASS), not an emissive LAMP, as for the airfield.
- **The gates** (TEAM_SHARE against the SVG key-band share + 2; KRITISK 20-50 %; at most 81,920
  bytes a frame for a 2x2; the pair at 32 px in d06 and d10, bound 0.85; the 32 px spread, bound
  80):

  | Id | SVG share | Coverage (gate) | KRITISK | Hull / `dmg2` / shadow bytes | Pair | Spread |
  | --- | --- | --- | --- | --- | --- | --- |
  | `renew_barracks` | 11.35 % | 7.06 % (13.35) | 48.3 % | 70,725 / 31,249 / 1,366 | 0.544 | 156.7 |
  | `renew_power` | 12.00 % | 9.29 % (14.00) | 46.7 % | 54,387 / 29,710 / 2,363 | 0.629 | 110.8 |
  | `renew_engineering` | 15.19 % | 13.27 % (17.19) | 49.1 % | 44,275 / 22,286 / 1,280 | 0.818 | 110.7 |
  | `renew_radar` | 15.20 % | 7.61 % (17.20) | 43.9 % | 40,368 / 18,707 / 1,254 | 0.497 | 81.7 |
  | `renew_drone_dock` | 16.99 % | 15.41 % (18.99) | 22.4 % | 49,785 / 17,607 / 1,177 | 0.782 | 147.4 |

  The pairs are against `barracks`, `power_plant`, `fossil_engineering`, `fossil_radar` and
  `fossil_weld_shed`. Every default view is 1 piece at 32 px (the drone dock's worst anim frame 3);
  the anim frames of every loop differ by hash. The thin margins are the engineering centre's KRITISK
  (49.1 % of 50) and pair (0.818 of 0.85), and the radar's spread (81.7 of 80).
- **The twin on the real bakes** (full frames; mean / p99 / share over 12; no clipped sentinel
  and fringe at most 1 on every frame):

  | Id | Signal hull | Signal `dmg2` | Kobolt hull | Kobolt `dmg2` |
  | --- | --- | --- | --- | --- |
  | `renew_barracks` | 2.30 / 7 / 0 | 2.19 / 6 / 0 | 1.93 / 11 / 0.42 % | 2.04 / 8 / 0 |
  | `renew_power` | 2.62 / 9 / 0.20 % | 3.28 / 12 / 0.83 % | 2.15 / 9 / 0.20 % | 3.03 / 11 / 0.69 % |
  | `renew_engineering` | 2.50 / 8 / 0.06 % | 2.43 / 7 / 0 | 2.20 / 9 / 0.37 % | 2.13 / 8 / 0 |
  | `renew_radar` | 2.22 / 10 / 0 | 2.21 / 7 / 0 | 2.18 / 10 / 0.17 % | 1.93 / 7 / 0 |
  | `renew_drone_dock` | 2.71 / 10 / 0.02 % | 2.56 / 10 / 0 | 2.23 / 9 / 0 | 2.10 / 7 / 0 |

  The real-bake suite holds a hull and a `dmg2` crop of each building but the drone dock's `dmg2`,
  whose whole patch has 138 team pixels, under the 300 the suite asks for: its numbers are the
  table's. The power plant's `dmg2` crop is 96 x 96 and the engineering centre's hull crop 128 x 128, the
  windows that keep the suite's "the truth moves only the team paint" rule.
- **The pages.** The Facet 2x2 buildings move from SVG to PNG frames, which the trimmed loops and
  the per-player keying make shorter on the pages that carry the Lumen Accord. Before to after:

  | Pin | Before | After |
  | --- | --- | --- |
  | `FLAT_CROSS`, `TODAY_CROSS` | 2710 | 2632 |
  | `FLAT_MIRROR_LUMEN`, `TODAY_MIRROR_LUMEN` | 2705 | 2514 |
  | Derrick mirror (flat, relief, today) | 2671, 3117 | unchanged |
  | `RELIEF_CROSS` | 3199 | 3084 |
  | `RELIEF_MIRROR_LUMEN` | 3191 | 2994 |
  | `ROOM_RELIEF_CROSS` | 813 | 928 |
  | `ROOM_RELIEF_MIRROR_LUMEN` | 821 | 1018 |
  | `ROOM_MISSION_CROSS` | 733 | 828 |
  | `CROSS_FRAMES` | 2700 | 2623 |
  | `MISSION_PAGE_ROWS` | 3274 | 3196 |

  Every room stays at least the 532 floor, the mission cross with 828. Same scene green
  (`bash scripts/same-scene.sh`: 0 bands missed).

**Implementation note (P647b, 2026-12-09): the Facet rail cannon and flak needle, the last two
pre-rendered buildings.**
- **Approved.** Michael approved the proofs on 2026-12-08 ("Tårne ok"), the slim rail barrel
  included; the shots are in `proof/p647b/`. Nothing changed after the proofs.
- `renew_defence` (the Rail Battery) and `renew_aa` (the Sky Needle) are pre-rendered on their
  ArtModels' silhouettes and canvases, each with a `_detail.tres` in Facet's white ceramic,
  titanium, graphite and glass. `tools/artgen/owned.tres` lists them; their sheets are `png`; their
  hull, `dmg2`, shadow, 16 head frames and 16 `head_dmg2` frames and their cards are published with
  the manifest; their SVG frames, cards and imports are deleted. Every one of the 26 buildings is
  pre-rendered now.
  - Rail Battery: titanium pilasters, a service hatch, louvres and a junction box on the plinth, a
    battery cabinet on the slab's corner, solar tiles and coping on the roof; a larger faceted head
    with a glass sensor cap, yoke cheeks and a trunnion pin, a rear battery pack, and a hex-jacketed
    rail barrel with two mint-lit glass capacitor cells, titanium rings and a vented muzzle nose.
  - Sky Needle: the same plinth family on a slimmer column; a larger head with a yoke and a rear
    pack, and the leaning needle in a titanium jacket with ringed collars and mint lamps.
- **The team ring is two stacked prims (row 114, D2').** `ring_lo` and `ring_hi` are the last two
  lines of each ArtModel's `prims`, so no `broken` or `rod` seed moves, and only
  `dmg2 0 ring_hi char 100` chars at KRITISK (Michael, 2026-12-08: D2', the thin seam on the intact
  head accepted). The ring's ribs are team-coloured prims of the same groups.
  `test_artgen_plates` counts a team prim covered by the other half of a two-piece ring as covered.
- **ArtModel changes** (every edit in place, so no line index moves):
  - both heads are larger (the cannon's hexes 0.60 to 0.68, the needle's 0.50 to 0.56, with their
    ring and upper hex), and the cannon's sleeve is thicker (0.15 to 0.17);
  - the old ring line is a hidden graphite core, under the two ring prims;
  - the flak tower's `k2` team shard is a `box` (0.28 x 0.06 x 0.10), not a `broken` piece, and
    its KRITISK had read 70 % with the old shard.
- **Judgement calls:**
  - Non-team details on a team ring (posts, lips) broke the recolour (mean 4 to 5, fringe up to 9).
    The ribs are team too, and a ceramic eave covers the ring's lit top face, which was the other
    source of error pixels. The needle's ring has its ribs on the upper half only, no lower lip.
  - The head crops of the real-bake suite are direction 4, whose ring holds the fewest edge pixels:
    direction 6 left 0.5 to 0.6 % of the opaque pixels unkeyed but moved, over the suite's 0.5 %.
  - Mint is the plain lit colour (`kind` GLASS), as for the airfield.
- **The gates** (TEAM_SHARE against the SVG key-band share + 2; KRITISK 20-50 % with the head
  counted over 16 directions, the share being `(dmg2 team + head_dmg2 team) / (hull team + head
  team)`; at most 49,152 bytes a frame for a 1x1; the pair at 32 px in d06 and d10, bound 0.85;
  the 32 px spread, bound 80):

  | Id | SVG share | Coverage (gate) | KRITISK, worst of 16 (best) | Hull / `dmg2` / shadow / largest head | Pair d06 / d10 | Spread |
  | --- | --- | --- | --- | --- | --- | --- |
  | `renew_defence` | 16.97 % | 11.55 % (18.97) | 37.8 % (33.4 %) | 15,635 / 10,486 / 1,297 / 13,193 | 0.763 / 0.791 | 123 |
  | `renew_aa` | 19.63 % | 10.14 % (21.63) | 43.7 % (39.5 %) | 14,139 / 8,531 / 870 / 10,842 | 0.659 / 0.641 | 100 |

  The pairs are against `defence_turret` and `fossil_aa`. At 32 px every head direction of the
  cannon is 1 piece; the needle's is 1 to 3 (d00, d01 and d15 show it apart from its head). Both
  heads' PNG alpha boxes are larger than the old SVG boxes in all 16 directions, by at most 11 x 2
  px and 10 x 1 px, and the published boxes are the PNG alpha plus `BOX_CLEAR_PX`. With the whole
  ring charred (D2) the cannon would read 9 to 11 % on an earlier geometry.
- **The twin on the real bakes** (full frames; mean / p99 / share over 12; fringe; no clipped
  sentinel on any frame):

  | Id | Signal hull | Signal `dmg2` | Signal heads (worst) | Kobolt hull | Kobolt `dmg2` | Kobolt heads (worst) |
  | --- | --- | --- | --- | --- | --- | --- |
  | `renew_defence` | 2.44 / 8 / 0 | 2.19 / 9 / 0 | 3.27 / 13 / 1.02 %, fringe 1 | 1.99 / 9 / 0 | 3.41 / 11 / 0 | 2.84 / 12 / 0.47 % |
  | `renew_aa` | 2.45 / 8 / 0 | 3.40 / 11 / 0 | 3.15 / 12 / 0.35 % | 2.13 / 10 / 0 | 2.70 / 12 / 0 | 2.71 / 12 / 0.46 % |

  The heads include the 16 `head_dmg2` frames. The real-bake suite holds the hull and the
  direction-4 head of each tower: their `dmg2` patches (82 and 118 team pixels) are under the 300
  the suite asks for, so their numbers are the table's.
- **The pages.** The Facet towers move from SVG to PNG frames, each with a keyed `head_dmg2`, so
  the pages that carry the Lumen Accord grow. Before to after:

  | Pin | Before | After |
  | --- | --- | --- |
  | `FLAT_CROSS` | 2632 | 2732 |
  | `TODAY_CROSS` | 2632 | 2733 |
  | `FLAT_MIRROR_LUMEN`, `TODAY_MIRROR_LUMEN` | 2514 | 2710 |
  | Derrick mirror (flat, relief, today) | 2671, 3117 | unchanged |
  | `RELIEF_CROSS` | 3084 | 3226 |
  | `RELIEF_MIRROR_LUMEN` | 2994 | 3189 |
  | `ROOM_RELIEF_CROSS` | 928 | 786 |
  | `ROOM_RELIEF_MIRROR_LUMEN` | 1018 | 823 |
  | `ROOM_MISSION_CROSS` | 828 | 704 |
  | `CROSS_FRAMES` | 2623 | 2724 |
  | `MISSION_PAGE_ROWS` | 3196 | 3287 |

  Every room stays at least the 532 floor, the mission cross with 704. Same scene green
  (`bash scripts/same-scene.sh`: 0 bands missed).
- **Landed with row 114c:** the 20-50 % KRITISK rule for all 26 buildings (the next note).

**Implementation note (row 114c, 2026-12-09): a turning head counts at KRITISK; the Ironward head
towers get `head_dmg2`.**
- **Decision.** Michael chose D2' on 2026-12-08 ("1087 din anbefaling"): the upper of two stacked
  team-ring prims is charred at KRITISK, the approved `dmg2` bodies stay as they are, and the thin
  seam on the intact head is accepted. The measure is the worst of all 16 head directions (D1).
- **Ironward ArtModels.** `defence_turret` and `fossil_aa` split their head ring: the old line
  becomes the lower half (`group=ring_lo`, same line, so no index moves) and the upper half
  (`group=ring_hi`) is the last line of `prims`, so no `broken` or `rod` seed moves;
  `dmg2 0 ring_hi char 100` chars it. The head, `head_dmg2` and the card were re-baked with
  `--dirs all`, the sheets regenerated and the manifest re-listed. The approved bodies are
  byte-identical: the md5 of `defence_turret_hull`, `defence_turret_dmg2`, `fossil_aa_hull` and
  `fossil_aa_dmg2` is the same before and after.
- **The measure** (`tests/art/artgen_v5_support.gd`, `kritisk_shares`): `(body at KRITISK + head_dmg2)
  / (intact hull + head)` for each head direction, a PNG sheet on its published PNGs with
  `TeamRecolour.coverage` (the `dmg2` patch times the exact ratio of its canvas to its raster),
  an SVG sheet or a crafted model on key-band pixels. `SHARE_BANDS[1]` is 0.20 to 0.50 again
  (P647's restore). `tests/art/test_head_kritisk.gd` holds all 26 owned buildings, the 16 directions
  of the four towers, the kept fraction of the ring (0.15 to 0.70) and that `head_dmg2` differs from
  `head` only at the ring (its team px grown by 2; at most 2 % of the other px move by more than
  2/255, none by more than 24, the Facet ceramic eave being the widest).
- **Shares** (KRITISK, a head counted, worst of 16; the head left as it is would have read as the
  first column):

  | Tower | Head unchanged (min-max) | D2' (min-max) |
  | --- | --- | --- |
  | `defence_turret` | 46.8-50.4 % | 29.3-32.3 % |
  | `fossil_aa` | 62.7-63.9 % | 33.6-34.5 % |
  | `renew_defence` | 46.3-55.0 % | 33.4-37.8 % |
  | `renew_aa` | 51.4-60.8 % | 39.5-43.7 % |

  The other 22 buildings have no head: 22.4 to 49.0 % on their PNGs (`renew_drone_dock` lowest,
  `renew_engineering` highest).
- **The pages.** Each Ironward head adds 16 keyed `head_dmg2` frames. Before to after:

  | Pin | Before | After |
  | --- | --- | --- |
  | `FLAT_CROSS`, `TODAY_CROSS` | 2732, 2733 | 2784 |
  | `FLAT_MIRROR_DERRICK`, `TODAY_MIRROR_DERRICK` | 2671 | 2757 |
  | Lumen mirror (flat, relief, today) | unchanged | unchanged |
  | `RELIEF_CROSS` | 3239 | 3271 |
  | `RELIEF_MIRROR_DERRICK` | 3126 | 3210 |
  | `ROOM_RELIEF_CROSS` | 773 | 741 |
  | `ROOM_RELIEF_MIRROR_DERRICK` | 886 | 802 |
  | `ROOM_MISSION_CROSS` | 698 | 637 |
  | `CROSS_FRAMES` | 2724 | 2748 |
  | `MISSION_PAGE_ROWS` | 3293 | 3328 |

  Every room stays at least the 532 floor, the mission cross with 637 (before values with P687e).

### 9. Tests (what is proven headless, and what is not)
- **Headless (gdUnit4):**
  - The manifest and budgets (§5, §7).
  - The twin against fixtures:
    - mean error at most 3.5/255, p99 at most 40, at most 2 % of team pixels over 12/255 and at
      most 2 magenta fringe pixels a frame, against a committed ground-truth re-render in a
      target colour;
    - 0 clipped sentinel pixels;
    - `coverage` exact on crafted mixes.
  - TEAM_SHARE by coverage, 30-65 % in the default view, and KRITISK at 20-50 % of the intact
    coverage.
  - The shape pairs under 0.85 (A4) and the 32 px greyscale spread at least 80.
  - Same-scene audit green, with the frozen bands, plus the ground bands.
  - Ground: the piece-choice tables, the lip rule on every shipped map, the write bounds,
    `covers_map()` and the fallback.
  - `IsoAtlas`: a PNG sheet packs to the same regions and offsets as an SVG sheet of the same
    canvases. Under the dummy renderer the keyed frames are left in the sentinel.
  - Mesh builder: face counts and normals, and the triangle cap.
  - `scripts/prerender.sh`'s version preflight: its exit codes.
- **Render test, CI only** (like the sanitizer harness, ADR 0013 §10): `TeamRecolourPass` under
  `xvfb-run` with Compatibility (`--rendering-driver opengl3`) on the runner's Mesa. It compares
  the shader with the twin on the fixtures, to at most 1/255 per channel. P644a adds the CI step.
  A runner without xvfb is a missing tool: the row stops and says so.
- **Not headless:**
  - the look (Michael, P659);
  - the softness at zoom 2.0 (ADR 0050 §6);
  - the bake and the readback time on the phone (CI's `atlas_bake_ms`, the phone card).

## Consequences
- Terrain gets what it has never had: roads, cliffs, shores, blends and variety. Buildings get
  lit material, edge light and occlusion. Units keep the cheap SVG path and get P655's palette
  and silhouette.
- The map has two art sources: generator SVG for units and pre-rendered PNG for terrain and
  buildings. ADR 0050 §8's same-scene check is the guard against a mixed look, now with ground
  bands.
- Runtime cost is unchanged: the same page, the same quads, no material. Match start gains one
  GPU pass and readback per player. Memory is unchanged for the atlas, and the ground page grows
  by about 4 MB.
- The export grows by about 7.5 MB, and the repository by the PNGs.
- The bake needs a pinned container. A Mesa upgrade becomes a re-bake row, not a broken CI.
- Model detail is data under `assets/`, all rights reserved. The builders are MIT code.
- Two more places have to agree: the shader and its twin. A CI render test ties them together.
- `gen-art.sh` stops writing SVG for owned ids, and their SVG frames and cards are deleted when
  their PNGs land.
- The decision on 3D units waits for Michael's eye (P659). The pipeline is ready for them.

## Alternatives considered
- **Everything pre-rendered now, units included.** Rejected by Michael's answer, and by P655: at
  83 px the detail is lost, and about 35 to 50 rows of modelling would buy mostly palette and
  silhouette, which SVG can give cheaply (P658).
- **2x density.** Rejected: about 350 MB and 7 pages (§3).
- **A recolour material on the sorted world at runtime** (team index in each sprite's modulate,
  one shader for all sprites). Rejected:
  - it costs fill on every sprite pixel, every frame, on the phone, and that cost was never
    measured (rule 6);
  - it ends the sorted world's "in white" rule;
  - it conflicts with the layers that dim by modulate.
  It would save the per-player copies of the building frames. That saving is a lever only, if
  memory ever runs short.
- **A material only on building sprites.** Rejected: it breaks the sorted world's batch at every
  switch between a unit and a building.
- **A CPU recolour in GDScript at match start.** Rejected: about 3 M texels per player, seconds on
  a phone. It stays as the twin and the fallback.
- **Pre-baked PNGs per triad** (8 per keyed frame). Rejected: about 8 x 3.5 MB on disk and in the
  export.
- **Re-rendering in CI and comparing bytes.** Rejected: bytes are stable only on one Mesa build
  (§5).
- **Compatibility for the bake.** Rejected: it has no SSAO, and the occlusion is much of the gain.
- **A whole map baked as patches.** Rejected: 2.9 MB per 8 x 8 patch, 183 MB for a 64 x 64 map
  (P653).
- **Code-built meshes per building** (P655's `DetailTank.gd`). Rejected for production: art
  belongs in reserved data, and a 1,200-line file per model fails the lint and the review.

## Questions for Michael (answered 2026-11-27: "Godkend alle 7 (anbefalet)")
1. **Accept this ADR as written**: 1x only, team colour by one GPU pass at match start, a pinned
   bake container, and CI checking hashes without re-rendering. Recommended: yes.
   **Answered:** "Godkend alle 7 (anbefalet)". Accepted as written.
2. **CLAUDE.md**: allow "PNG rendered in this repo by `tools/prerender/` from our own model data" in
   Legal, add `tools/prerender/` to Layout, and note in Stack that Forward+ is used only in the bake
   tool (§6). Recommended: yes. The lead edits CLAUDE.md. **Answered:** "Godkend alle 7
   (anbefalet)". Yes; the lead edits the three lines (#686) before any PNG art merges (P656 / P644).
3. **Size**: the APK and the web build grow by about 7.5 MB, capped at 10 MB. Recommended: yes.
   **Answered:** "Godkend alle 7 (anbefalet)". Yes: about +7.5 MB, at most +10 MB.
4. **Roads**: decoration only in the map looks, with no speed change (recommended). The
   alternatives are no roads now, or later as a real terrain with a speed change (a sim and
   balance change, a later phase).
   **Answered:** "Godkend alle 7 (anbefalet)". Roads are decoration only (P656f).
5. **The Facet buildings and the small buildings wait for your look check** (P645 after P659), so
   nothing is made twice if you say no to 3D buildings. Recommended: yes.
   **Answered:** "Godkend alle 7 (anbefalet)". Yes: P645-P647 wait for P659.
6. **The SVG unit restyle toward P655** (P658, one row for all 18 detail-2 models): darker
   gunmetal bodies, team colour on the turret and the skirt or side panels, a gun 0.2 tile longer;
   Ironward first, Facet in its own white and graphite. The gate measure already passes every
   frozen same-scene band (§1), so no band moves. Recommended: yes.
   **Answered:** "Godkend alle 7 (anbefalet)". Yes: P658's steel look, as one row.
7. **The ground in the same-scene check** gets its own bands (§8): calmer than the units, at most 5
   % of it in the orange or blue hue, and no magenta. Recommended: yes. **Answered:** "Godkend alle
   7 (anbefalet)". Yes: separate, calmer ground bands in `same_scene_ground.tres`.

## The look check (P659, answered 2026-12-03)
Michael's answers, relayed by the lead on 2026-12-03, confirm his decision of 2026-11-27:
1. **Keep the pre-rendered 3D buildings:** yes. P645 starts (P645a, the Facet 3x3 part 1, first);
   P644's ids stay in `tools/prerender/owned.tres`.
2. **3D units:** not now. Units stay generator SVG with P658's look. 3D tanks may be revisited
   after Michael has seen all the buildings; until then no unit ADR or plan is opened.

## Note (2026-12-15, P699): ground looks and generated maps
§7's per-map looks (`MapDef.ground_look`) apply to fixed maps only. A generated map sets no
`ground_look` and draws the default look, so the `heron` and `crags` looks are used by Heron Fords
and Curlew Crags alone, which stay as templates, the menu fallback and CI's fixed-map controls
(ADR 0055 §13, the plan's "P699 close-out"). Moving those looks onto generated landscape types is
part of the later retirement row, if Michael asks for it; §7's budgets and the kit are unchanged.
