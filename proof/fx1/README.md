# FX1 look spike: realistic fire, smoke, impacts and craters

Throwaway spike, not for merge. Code: branch `claude/fx1-spike`. Proof: this branch.

Every picture and clip is the real game (`scenes/main.tscn` on `dev_strikes`, fog and HUD off),
recorded with the movie maker (`--fixed-fps 30`) on the Compatibility renderer (opengl3), by
`scenes/dev/fx1_capture.tscn`. The sim, the rings, the births and the LifeClock timing are untouched.
Only how a puff is drawn changes (`FxLook.route`: `before`, `a`, `b`).

## Files

- `sheets/sN_<scene>.png`: a contact sheet per scene, columns **before | A (shaders) | B (baked)**,
  rows zoom 2 and zoom 1 (scenes 4 and 5 also show the moment of the blast or the collapse).
- `clips/sN_<scene>.mp4`: 10 s per scene at 30 fps, H.264, the three looks stacked
  (before on top, A in the middle, B at the bottom), zoom 2, made for a phone held upright.
- `bake/`: route B's baked flipbook atlas and the crater and scorch decals, as shipped in the spike.

Scenes: 1 two power plants at SKADET (left) and KRITISK (right); 2 a light tank at KRITISK
(burning) beside one at SKADET; 3 two tanks shelling a rifle squad on open ground (impacts and
the scorch marks they leave); 4 a Deep Bore rupture: the blast, its smoke and the crater;
5 a barracks that collapses, its crater and the crater smoke.

## What each route is

**A, code only.** Two canvas_item shaders (`game/view/fx1_smoke.gdshader`,
`game/view/fx1_fire.gdshader`). Smoke, soot, dust and steam: a domain-warped value-noise puff whose
edge erodes as it ages, shaded from the sun of the baked buildings (upper right) with a fake normal
from the puff's sphere and the noise gradient. Fire: domain-warped noise rising on match time
through a blackbody ramp (white-yellow core, orange, deep red, gone), drawn additive; the glow and
the blast's fireball the same way. The quad's code, age, look seed and alpha ride in its vertex
colour, so one material draws every puff of a layer in one batch. No texture is read.

**B, baked flipbooks.** `tools/prerender/bake_fx1.gd` renders, on the bake's own rig (Forward+
over lavapipe under xvfb, the buildings' orthographic iso camera and their sun direction, colour
and energy), a raymarched noise volume (`tools/prerender/fx1_volume.gdshader`) with a shadow march
towards the sun: 16 frames each of smoke, soot, dust, fire (a loop), glow and a blast, 64 px cells,
one 1024 x 384 atlas. In the game a puff shows the frame of its age (a fire loops on match time);
no shader, an additive CanvasItemMaterial for fire and glow.

**Craters and impact marks (both A and B).** The same bake renders a heightfield crater mesh
(a bowl, a rim of thrown earth, scorched pit, 22 debris blocks) lit and shadowed by the rig's sun,
and a small scorch for a shell's hit. A and B both use them (they are not part of the fire
question), in place of `decals/crater.svg`; shells leave a scorch (today they leave nothing).

## Cost, from counts (no timing runs)

Worst case asked for: 8 buildings at KRITISK, all on screen (zoom 1; at zoom 2 only about two of
them fit, so zoom 1 is the worse case). Each burns 3 points: about 5 soot puffs (2000 ms life,
born every 400 ms), 1 to 2 flames and a glow per point, which overflows the damage ring: the ring
holds 80 slots and caps smoke at 30, so the frame has at most about 30 soot, 26 flames and 24 glows.
Areas in world px (1 world px = 1 canvas px at zoom 1); a phone of 2400 x 1080 draws 2.25 device
px per world px.

| | today (SVG atlas) | A (shaders) | B (flipbooks) |
| --- | --- | --- | --- |
| soot puff, mean | 2,700 px | 7,800 px | 12,200 px |
| flame (KRITISK size) | 2,300 px | 3,500 px | 9,100 px |
| glow | 3,100 px | 3,100 px | 5,300 px |
| covered at KRITISK x 8, device px | 0.48 M (0.19 screens) | 0.90 M (0.35 screens) | 1.64 M (0.63 screens) |
| work per covered px | 1 atlas fetch | about 12 value-noise lookups (48 integer hashes), about 700 ALU ops; no fetch | 1 atlas fetch |
| per frame at that worst case | 0.48 M fetches | about 0.63 G ALU ops (38 G/s at 60 fps) | 1.64 M fetches (98 M/s) |
| texture bytes | life atlas (unchanged) | a 4 x 4 white texture (64 B) | atlas 1024 x 384 RGBA8: 1.5 MiB raw, 2.0 MiB with mipmaps, about 0.39 MiB as ASTC 4x4 / ETC2; 387 KB PNG |
| crater / scorch | crater.svg | 192 x 112 + 64 x 40 RGBA8: 86 KB + 10 KB raw (25 KB + 3.5 KB PNG), same in A and B | same |
| draw calls added | 0 | +2 per host (AirFx, EffectsLayer): +4 | +2 per host: +4 |

Batching: today every puff of AirFx is one canvas item from one atlas, so its quads batch into one
call (split only where a mirrored flame sets a transform). Both routes take the converted kinds
out of that batch into two child items: `mix` (smoke, soot, dust) and `add` (fire, glow). In A
each item has its own ShaderMaterial, and every quad in it shares that material and the white
texture, so each item is one call: the material breaks the atlas batch by exactly +1 call per item,
+2 per host. The per-quad data rides in the vertex colour, which does not split a batch. In B the
`mix` item differs from the atlas by its texture and the `add` item by its CanvasItemMaterial:
again +2 per host. Both routes would be +2 in total if AirFx and EffectsLayer shared one painter,
and the scorches add one sprite batch. CPU: unchanged. The rings plan as before; the painter
makes one RenderingServer call per quad where the old path made one draw call, and allocates nothing.

What this means for the budget (150 units at 60 fps on a mid-range 2021 phone): B costs fill rate
only. 98 M blended px/s is a few percent of an Adreno 619 / Mali-G57 class GPU. A costs ALU: 38 G
integer and float ops/s is roughly 10 to 30 % of such a GPU (integer multiplies often run at half
rate on them) for the smoke alone in the worst case, and it grows with zoom and with a larger
cloud. A can be made cheaper (2 octaves, or a noise texture of our own generated in-repo, about 4
fetches per px), but then it loses part of what makes it look good.

GLES3 / WebGL2: both A shaders compile and ran on the Compatibility renderer (opengl3) in every
recording. They use `uint` arithmetic, which GLSL ES 3.00 has (highp is required in fragment
shaders on ES 3.0). B needs no shader in the game.
