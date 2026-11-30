# P762e proof: the explosion smoke flipbook (smoke only; the fireball comes in P773)

For Michael's gate of plan row P762, limited to the one flipbook that the bursts need first. Code
branch `claude/p762-explosion-smoke` at 328c23b4d, stacked on P760 (#819). No merge before
Michael's yes.

**Smoke only; the fireball comes in P773.** This strip is the dark cloud a blast leaves. The hot
core (white, then orange, then red) is the fireball shader of plan row P773, drawn over this
smoke. Judge the smoke here, not a missing fire.

It is the realistic look Michael asked for on 2026-11-30 ("too cartoon-like; like fire and smoke it
must be made more realistic"). Once P765 wires it in, every blast takes it: the artillery splash,
the mine blast, the Deep Bore rupture, vehicle deaths and flyer crashes.

## The flipbook

`assets/art/fx/explosion_smoke.png`: 16 frames of 96 x 96 px in one strip (1536 x 96, 78 KB PNG,
576 KiB raw, 17 % of the flipbooks' 3.4 MiB budget). It is baked by `scripts/prerender.sh --fx`
from our own model `assets/art/models/fx/explosion_smoke_fx.tres`: raymarched noise lit by the
buildings' sun, on the pinned bake image. The colour is a warm dark grey (about #2D2520 over its
opaque texels), in the tone of the FX1 spike's blast smoke, not blue-grey. It is dense at birth,
grows and thins as it rises, and its base sits on the ground point of the blast.

## Files

- `p762e-strip-1x-4x.png`: the shipped strip at 1x, and at 4x (nearest), on grass.
- `p762e-vs-fx1-smoke-soot-on-grass-sand-rock.png`: the new strip (bottom row of each band) next to
  the FX1 spike's smoke, soot and blast rows, the look Michael chose on 2026-11-29 ("the mix"). The
  spike's rows are 64 px, scaled to 96 px here. Shown on grass, sand and the plateau's dark rock.
  The spike's blast row shows its fire because the spike baked it in. Here that fire is P773's
  shader.
- `p762e-at-splash-size-zoom2.png`: frames 1, 4, 8, 12 and 15, drawn at the size a splash burst
  takes at camera zoom 2 (r 1000 = 181 px, r 1500 = 272 px, the whole damage circle), on grass and
  on dark rock. The red dot is the ground point of the blast.

The backgrounds are our own terrain kit's base tiles. The sheets are composed in Python from the
shipped PNG and are not in-game captures. The in-game shots come at P765's gate, when the bursts
draw this strip.
