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
