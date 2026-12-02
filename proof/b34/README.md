# B34 proof: Night Crew's captives in the battle view

2x crops (nearest) of the middle of a landscape 1830x824 battle view (a phone browser of 915x412 CSS
px at scale 2), zoom 1.0. The c1m2 test bot plays the Ironward side, so Night Crew (`c1m2`, seed 102)
is at tick 790, 45 ticks after the four Pump Crew come out of the Facet post.

| File | Tree |
|---|---|
| `b34_night_crew_before.png` | main (4ed81dab8): `WorldSort.bake` passes no `include`, the crew sheet is never baked and the crew are not drawn |
| `b34_night_crew_after.png` | B34 (4b6473795): the crew stand by the post, in their flare-green |

Proof only; never merged.
