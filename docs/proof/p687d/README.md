# P687d proof: a lifted rig's shadow from the sorted page

Highland showcase, one light tank on the plateau cell nearest the map's centre, fog off, the match paused.
Each sheet has four crops (480 x 360 window px of a 1920 x 1080 window):

| | before (unsorted 16-direction shadow) | after (sorted copy, factor 0.375, 8 directions) |
|---|---|---|
| top row | facing `d06` | facing `d06` |
| bottom row | facing `d07` (an in-between heading), its own shadow | facing `d07`, the nearest sorted direction (`d08`) |

- `p687d-shadow-z1.png`: zoom 1.
- `p687d-shadow-z2.png`: zoom 2.

Measured on the raw crops (grey levels, 0-255):

| Zoom | Heading | Most a pixel differs | Pixels off by more than 8 |
|---|---|---|---|
| 1 | `d06` | 21 | 24 |
| 2 | `d06` | 25 | 104 |
| 1 | `d07` | 35 | 1582 |
| 2 | `d07` | 36 | 6427 |

- At the same direction the copy only softens the edge.
- At an in-between heading the shadow is that of the neighbouring direction: the cost of 8 directions.
- With the factor at 1.0, before and after are the same to the pixel, so the drawing path changes nothing.

The PNGs are lossless (not quantized): a 256-colour palette bands the soft shadow, which is what is being judged.

Reproduce (after the code branch's build):

```
xvfb-run -a -s "-screen 0 2000x2000x24" godot --rendering-driver opengl3 --resolution 1920x1080 \
  --path . res://tools/capture/sorted_shadow_capture.tscn -- --out=<dir> --zoom=1
```

## Shadow only (`--bare`): footprint and darkness

`--bare` hides the hull and turret, and a fifth shot ("bg") hides the shadow too. The shadow's
darkening is the background minus the shot (grey levels). At zoom 2, d06:

| | bbox (darkening > 1) | summed darkening | peak | px > 20 | px > 40 |
|---|---|---|---|---|---|
| before | 118-360 x 118-240 | 668378 | 69 | 14950 | 7479 |
| after, 0.375 | 116-362 x 118-241 | 667477 | 55 | 14964 | 7610 |
| after, 0.5 (for comparison) | - | 667679 | 55 | 14958 | 7592 |

At zoom 1, d06: bbox 179-299 x 149-209 before, 178-300 x 149-210 after; sums 167103 and 166953.

So the footprint and the total darkness are the same. Only the peak drops, from 69 to 55: the
before shadow's hard steps and its thin dark outline are averaged by the downscale. 0.5 gives the
same peak, so the factor does not decide it.

`p687d-shadow-masks-z2.png` shows the masks, darkening times 3 (darker = more shadow). Left to
right: before d06, after d06 at 0.375, after d06 at 0.5, before d07, after d07 (0.375, the d08
shadow).
