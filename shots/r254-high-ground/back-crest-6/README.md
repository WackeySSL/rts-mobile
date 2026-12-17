# Row 254: re-baked back crests for depth (prototype, not for merge)

Michael on 5a to 5c: "prøv igen, jeg synes ikke rigtig der kommer dybde med den skygge". This round
re-bakes the grass crest pieces with a taller canvas, so the cast shadow can fall farther onto the
low grass without stepping at the cell joints.

Bake: `bash scripts/prerender.sh --kit --model res://assets/art/models/terrain/grass_detail.tres`.
The pinned image was installed in this session with `scripts/cloud/install-prerender.sh`, and the
preflight is OK. Only the grass crest pieces were re-baked, so sand and scrub crests still show the
old look.

Same spot as before: kestrel_flats seed 11, back crest (23, 29). Zoom 2 shows the 1080x1380 crop;
zoom 1 shows the whole portrait screen. All variants keep 5's line and lip.

| Variant | Bake (`bake_kit.gd`, `TerrainKitDef.CREST_HEAD`) | relief_look crest keys |
| --- | --- | --- |
| 5 | today: head 8, reach 0.21, black at 0.58 | gain 1.4, max 0.55, band 4 |
| 6a | head 16; shadow earth (ground x 0.42), reach 0.40, alpha 0.85, pow 1.3 | gain 1.1, max 0.60, band 16, decay 0.9 |
| 6b | head 24; earth (ground x 0.38), reach 0.56, alpha 0.90, pow 1.15 | gain 1.15, max 0.70, band 0 (the bake's shadow alone) |
| 6c | as 6b | as 6b, plus high_tint 1.20, 1.20, 1.08 |
| 6d | as 6b, plus a wider drop line, CREST_DROP 0.03 -> 0.07 (a dark foot) | as 6b |

| Sheet | What |
| --- | --- |
| `sheet_6_lit.jpg` | all five at zoom 2 |
| `sheet_6_detail.jpg` | all five around the squads, 1:1 phone px |
| `sheet_6_zoom1.jpg` | all five at zoom 1, the whole screen |
| `sheet_6_dim.jpg` | 5 vs 6d, under the fog's dim state |

`prototype_bake.diff` is the throwaway prototype, with its values read from environment variables.
