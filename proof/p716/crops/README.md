# P716: Facet buildings on the plateau, 2x crops

Michael (2026-12-02), on `p716_treadline_facet_z075` / `_z1`: "it looks odd with terrain and houses,
as if the terrain goes in over the house". Crops at zoom 1, each centred on one building, the
middle 440x340 px of a 1830x824 shot shown at twice the size (nearest neighbour).

| File | Building | Ground |
|---|---|---|
| `crop_grid_hub.png` | Grid Hub (renew_hq, 3x3 at 46,6) and the Crew Hall below it | plateau (high) |
| `crop_salt_hall.png` | Salt Hall (renew_refinery, 3x3 at 41,15) and the west Rail Battery | plateau (high) |
| `crop_crew_hall.png` | Crew Hall (renew_barracks, 2x2 at 50,11) | plateau (high) |
| `crop_motor_hall.png` | Motor Hall (renew_factory, 3x3 at 45,13) | plateau (high) |
| `crop_wind_park_w.png`, `crop_wind_park_e.png` | Wind Parks (2x2 at 41,3 and 51,3) | plateau (high) |
| `crop_rail_battery_w.png`, `crop_rail_battery_s.png` | Rail Batteries (39,9 and 46,18) | plateau (high) |
| `crop_low_motor_yard.png`, `crop_low_oil_works.png` | Ironward's Motor Yard and Oil Works, for comparison | low ground |

What they show: every building on high ground loses the front of its base plate: the plateau's
ground surface in front of the building is drawn over its lower front edge (a notch along the
front, most visible on the Salt Hall, the Crew Hall and the Grid Hub). Buildings on low ground keep
their whole plate. The data is clean: every Facet footprint lies wholly on one level (high), on no
ramp, and at least 3 tiles from any rim, ramp or cliff cell; the mission data test now checks that
for every mission building. So it is a view issue (the lifted ground over lifted buildings), not
a placement one, and it is not fixed in P716.
