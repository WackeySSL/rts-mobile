# P762 proof: the smoke, soot and dust flipbooks

These are for Michael's gate on plan row P762, the rest of it. The code is on branch
`claude/p762-smoke-soot-dust`. No PR is opened before Michael's yes.

These are the realistic smoke, soot and dust Michael chose on 2026-11-29 ("the mix": baked
flipbooks for smoke, soot and dust). Each one is toned to its row of the FX1 spike. Once P764 and
P765 wire them in, they replace the drawn puffs:

- smoke from damaged buildings and stacks;
- soot over burning points;
- dust from collapses and shell hits.

## The flipbooks

There are three strips. Each is 16 frames of 96 x 96 px in one 1536 x 96 PNG and 576 KiB raw.
Together with the approved `explosion_smoke` (#918) they come to 2.25 MiB, out of a 3.4 MiB budget.
Each strip is baked by `scripts/prerender.sh --fx` from our own model in `assets/art/models/fx/`.

| Strip | Colour | Mean of opaque texels | FX1 row |
| --- | --- | --- | --- |
| `smoke` | light warm grey, soft, growing and rising | #A19B93 | (148, 147, 145) |
| `soot` | near-black, dense, rising | #151312 | (23, 21, 19) |
| `dust` | tan, low, spreading wide | #9D8561 | (152, 130, 97) |

None of them is blue-grey.

## Files

- `p762-strips-1x-4x.png`: the three new strips at 1x (with `explosion_smoke` for the full set),
  then each at 4x (frames 0, 5, 10 and 15) on grass.
- `p762-vs-fx1-on-grass-sand-rock.png`: each new strip under its FX1 row. The FX1 cells are
  64 px, scaled to 96 here. They are shown on grass, sand and the plateau's dark rock.

The backgrounds are our own terrain kit's base tiles. These sheets are put together from the
shipped PNGs and are not in-game captures. In-game shots come at the gates of P764 and P765.

## A or B (2026-12-01): Michael picks one; the other branch is dropped

`p762-A-vs-B.png` puts each strip's variant A over its variant B. The strips are shown on grass,
sand and the plateau's dark rock, then at 4x (frames 0, 5, 10 and 15).

- **A** (branch `claude/p762-smoke-soot-dust`) is the bake above, unchanged. In its late frames the
  top grows a pointed tip and the bottom right a hard diagonal tail. Its smoke's shadow side is a
  little cool.
- **B** (branch `claude/p762-smoke-soot-dust-b`) has rounder late frames: two or three lobes on top,
  no single tip, and a softened tail. Frame 0's size and the growth are the same as A. The smoke's
  shadow side is warmed. Only the fill light on the smoke is tinted; the sun-lit side keeps the rig's
  light.

Measures over the opaque texels (alpha above 128):

| Strip | Variant | Mean | Darkest quarter | Share with B > R + 3 |
| --- | --- | --- | --- | --- |
| smoke | A | (161, 155, 147) | (116, 117, 118) | 10.3 % |
| smoke | B | (167, 156, 139) | (124, 117, 107) | 0.0 % |
| soot | A | (21, 19, 18) | (11, 11, 12) | 0.0 % |
| soot | B | (21, 20, 18) | (12, 11, 12) | 0.0 % |
| dust | A | (157, 133, 97) | (114, 100, 77) | 0.0 % |
| dust | B | (158, 134, 98) | (115, 101, 78) | 0.0 % |
