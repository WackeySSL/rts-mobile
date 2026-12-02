# P731 proof (in progress): the Bore Rig is not drawn

2x crops (nearest) of a landscape 1830x824 battle view at zoom 1.0; Salvage (`c2m4`, seed 204), the
c2m4 test bot on player 1 (Facet).

| File | Moment |
|---|---|
| `crop_p731_rig_reached.png` | Tick 226: the force in the rig's clearing (the `rig` area's outline), the claim ring filling; the neutral rig at its centre is not drawn |
| `crop_p731_rig_claimed.png` | Tick 336: the claim done, the rig now the Facet player's; still not drawn |

The rig wears Ironward's Spudder art (`art_type_id`); `IsoAtlas._collect` bakes a sheet only for
players of the sheet's faction, and the neutral player wears player 1's (Facet) art, so no frame of
it is baked. Waiting for the lead's call (a view row, or Facet art).

Proof only; never merged.
