# Row 254 follow-up: impassable rock, look study (not for merge)

Michael: "der bliver tegnet sådan noget mærkeligt grå noget her hvor man ikke kan gå, det giver ikke
rigtig mening, en skov havde givet mere mening".

The spot is kestrel_flats seed 12345 around (30, 38): a LOW rock pocket, with a pit of water, north of
a grass plateau. Portrait, on #1286 3393f9e plus a throwaway prototype (environment variables).

| Sheet | What |
| --- | --- |
| `sheet_z20_lit.jpg` | R0, R3 and R2 at zoom 2, lit |
| `sheet_z20_dim.jpg` | the same under the fog's dim state |
| `sheet_z10_lit.jpg` | the same at zoom 1 |

- R0 today: LOW rock is drawn as raised rock-wall tops (flat grey), with faces at its front edges.
- R3 rocky ground: LOW rock is not drawn as walls, so the ground layer's existing `rock_base` pieces
  show (boulders on every tile). The crest shadow falls on it again.
- R2 dense forest: LOW rock drawn as woods props, three times the trees and darkened. A prototype
  only; it reuses the tree art.
- R1 rock outcrop (boulders and cracks on a raised rock mass) is not rendered: it needs new geometry
  in `rock_detail.tres` and a re-bake of the rock tops.
