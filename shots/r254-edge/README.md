# Row 254: how the high ground can read better (look study, not for merge)

Michael, 2026-12-17: "Lav en undersøgelse på hvordan vi kan lave kanten bedre, måske græsset skal
have en anden farve når det er et niveau oppe."

Generated map kestrel_flats, seed 12345, zoom 1.5. Portrait 1080x2424 and landscape 2424x1080.
In view:
- a grass plateau, with cliff faces toward the camera (left) and its back crest against low gravel
  (the zigzag);
- the low grass below.

`lit` = in sight. `dim` = explored but out of sight (the fog's dim state).

| Sheet | What |
| --- | --- |
| `sheet_1080x2424_lit.jpg` | portrait, in sight: before, A, B, C |
| `sheet_1080x2424_dim.jpg` | portrait, under the fog's dim |
| `sheet_2424x1080_lit.jpg` | landscape, in sight |
| `sheet_2424x1080_dim.jpg` | landscape, under the fog's dim |
| `sheet_crest_zoom.jpg` | the back crest (zigzag) up close, all four |

The full crops (1000x1000 px of the phone screen) are in `before/`, `optA/`, `optB/` and `optC/`.
`full_1080x2424_lit.jpg` is the whole portrait screen, before and C.

- **A, tint:** high-ground pieces are drawn 14 % lighter (colour x1.14, 1.14, 1.04).
- **B, lip:** a light 9 px lip on the plateau side of every back crest.
- **C:** A + B.

`prototype.diff` is the throwaway prototype that made the shots. It reads environment variables
and is not the code that would ship.
