# Row 254: before and after (option C), not for merge

Generated map kestrel_flats, seed 12345, zoom 1.5. Portrait 1080x2424 and landscape 2424x1080.

- `lit`: in sight.
- `dim`: explored but out of sight (the fog's dim state).
- `base`: a power plant and two squads of each faction, placed on the plateau by the shot script.
  No start base stands on high ground on any shipped map or seed tried.

Before is main's look: no tint and no lip. After is `data/relief_look.tres`:
- `high_tint` is 1.14, 1.14, 1.04;
- `lip_px` is 9, `lip_alpha` 0.8, `lip_colour` warm light.

| Sheet (before, then after) | What |
| --- | --- |
| `lit_1080x2424.jpg`, `lit_2424x1080.jpg` | the study's spot, in sight |
| `dim_1080x2424.jpg`, `dim_2424x1080.jpg` | the same spot under the fog's dim state |
| `base_1080x2424.jpg`, `base_2424x1080.jpg` | both factions' colours on the high ground |

The full 1000 px crops are in `before/` and `after/`.
