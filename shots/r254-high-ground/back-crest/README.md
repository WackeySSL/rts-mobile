# Row 254: the back crest alone, grass over grass, and crest-line variants (not for merge)

Michael asked for "et billede af højlandet hvor man ikke kan se front kanten men kun den bagerste
kant", and said "Den sorte kant får det til at se meget unaturligt ud".

The spot is kestrel_flats seed 11, back crest at cell (23, 29), portrait 1080x2424, zoom 2 (the
closest level). It is high grass over low grass, with three rifle squads (placed by the shot
script) at the crest.
- A whole 1080x2424 portrait screen always shows a front face somewhere: at zoom 2 it spans about
  50 diagonals of the map, and no generated map tried (3 maps x 12 seeds) has that much room. So
  the sheets use the frame above the nearest face, a 1080x1380 crop.
- `full_*` is the whole screen, with the face at its foot.
- Variants 1 to 5 are all on the #1286 head, with the high-ground tint and the lip on. Only the
  crest keys of `data/relief_look.tres` change.

| Variant | relief_look keys | Kind |
| --- | --- | --- |
| 0 before | main: no tint, no lip | - |
| 1 #1286 as is | crest_shadow (0.08, 0.08, 0.06), gain 2.2, max 0.8, band 8 px, line +2 px | - |
| 2 earth line | crest_shadow = dark earth (0.27, 0.25, 0.16) | data only |
| 3 thinner earth line | as 2, band 3 px, max 0.65, line +1 px | data only |
| 4 no hard line | as 2, gain 1.0, max 0.45, decay 0.8, band 6 px, line +0 | data only* |
| 5 darker grass band + rim light | crest_shadow (0.30, 0.30, 0.18), gain 1.4, max 0.55, band 4 px, line +1, lip 6 px at 0.9 | data only |

\* The bake's own drop line, `tools/prerender/bake_kit.gd` CREST_DROP 0.03 tile at CREST_DROP_TONE
0.30 of the ground colour, is opaque, so CrestBoost's band leaves it. A thin dark line stays in every
variant. Removing it needs code (CrestBoost lightening the opaque dark texels) or a re-bake
(CREST_DROP_TONE nearer 0.5, or no drop line).

| Sheet | What |
| --- | --- |
| `sheet_variants_lit.jpg` | all six, the crop scaled down |
| `sheet_variants_detail.jpg` | all six around the squads, 1:1 phone px |
| `sheet_dim.jpg` | before and #1286 as is, under the fog's dim state |
| `crop_*` | each crop at full size |
