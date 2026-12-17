# Row 254: variant 5 with a soft shadow on the low grass (not for merge)

Michael picked variant 5 ("Kant 5") and asked: "kan vi prøve at lave lidt skygge nede på græsset?"

Same spot as `../back-crest/`: kestrel_flats seed 11, back crest (23, 29), zoom 2, the 1080x1380
crop above the nearest face. All four are on the #1286 head with the high-ground tint on, and all
keep 5's line: crest_shadow (0.30, 0.30, 0.18), line +1, lip 6 px at 0.9.

| Variant | relief_look crest keys |
| --- | --- |
| 5 | gain 1.4, max 0.55, band 4, decay 0 |
| 5a light | gain 1.6, max 0.40, band 8, decay 0.80 |
| 5b medium | gain 1.6, max 0.45, band 12, decay 0.85 |
| 5c strong | gain 1.6, max 0.50, band 16, decay 0.88 |

| Sheet | What |
| --- | --- |
| `sheet_5_lit.jpg` | 5, 5a, 5b and 5c, in sight |
| `sheet_5_detail.jpg` | the four around the squads, 1:1 phone px |
| `sheet_5_dim.jpg` | the four under the fog's dim state |

In 5b and 5c the band runs into the top of the crest piece's canvas. That canvas has only
CREST_HEAD rows over the top, and CrestBoost fades the band out there, so the shadow steps at each
cell joint. 5a stays inside the canvas and has no steps.
