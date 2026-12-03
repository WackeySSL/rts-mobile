# P645a proof: Facet headquarters (`renew_hq`) pre-rendered, beside Ironward's `headquarters`

Captures of `scenes/main.tscn` (fog and HUD off): Ironward HQ (Signal) left, Facet HQ (Kobolt) right.

- `sheet_land.png`: landscape (1600x900 captures). `sheet_port.png`: portrait (900x1600 captures).
  In each, grass is the top row and sand the bottom; zoom 0.75, 1.0 and 1.5 run left to right.
- `full/`: the twelve full captures, `{land,port}_{grass,sand}_z{075,10,15}.png`.
- `v_hull.png`, `v_dmg2.png`: the baked hull and damage stage at 2x, in the sentinel key colour.
- `same_scene.png`: the same-scene sheet. It draws a fixed scene (`tools/artgen/same_scene.tres`'s
  `scene`: `heavy_tank`, `headquarters`, `renew_tank`, `renew_hq`), so it shows the HQ pair only.
  The audit behind it (`bash scripts/same-scene.sh`, frozen bands and ground bands: 0 missed) measures
  every `roster` sprite at zoom 1.0, and the roster includes `renew_refinery` and `renew_factory`.

Branch for review only; never merged.

## `refinery/`: the Facet refinery (`renew_refinery`, Salt Hall) beside Ironward's `refinery`
The same layout as above: Ironward left (Signal), Facet right (Kobolt). The orange marker over the
Ironward refinery is the game's low-power marker: the capture scene has no power plant. No
`same_scene.png` here: the sheet's fixed scene has no refinery (see above); the audit's roster
measured `renew_refinery` with 0 bands missed.

## `factory/`: the Facet factory (`renew_factory`, Assembly Hall) beside Ironward's `vehicle_factory`
The same layout: Ironward left (Signal), Facet right (Kobolt); the orange marker is the low-power
marker (no power plant in the scene). Both doors (`door` on +y, `door_e` on +x) are shut, as the
hull bakes them. The flat roof is dark against the white walls; its tones are set inside the frozen
value band (ADR 0053's P645a note).
