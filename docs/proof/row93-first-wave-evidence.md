# Row 93 item 2: first-wave deadline evidence (read-only)

Source: ai-maps run 48280753039 (#1111 head cfd5acd66, row 104 + row 106) and, for comparison, run 48280764162 (main 2e0d2dc30). Seeds 1-30, size 56, 9000 ticks, Normal vs Normal, bar tick 7500.

**Limit of this table:** the ai-maps report keeps first-event ticks and end-of-match totals only. Army value and harvest *at 7500* are not recorded; the columns below give harvest, units alive and buildings at the match end (tick 9000) instead. A measurement-only probe run would be needed for values at 7500.


## What the launch rule does (Normal, data/ai/difficulty/normal.tres; `AiArmy._launch`)
- A wave launches when its drawn start tick has come (`wave_first_tick` 4050 + up to `wave_jitter_ticks` 300), no threat stands at the base, and the ready home squad's value reaches `wave_first_strength` 4000 (later waves +`wave_growth_percent` 25).
- From `all_in_tick` 8100 the all-in ignores the strength, the tick and a standing threat; the next think launches it, so an all-in shows as a first wave at **t8115**.

## Late first waves on the #1111 head, by when they came

| Type | Late sides | All-in at t8115 | Strength reached between 7500 and 8100 | Never |
|---|---|---|---|---|
| kestrel_flats | 15 | 11 | 4 | 0 |
| map_2 | 10 | 6 | 4 | 0 |
| map_3 | 22 | 15 | 7 | 0 |

So 32 of the 47 late sides never launched a regular wave before the all-in: by t8100 either their ready army never reached 4000, or a threat stood at their base each time it did. The other 15 reached the strength a little after the bar. Of the 47, 40 had both refineries by 7500 (table below), so they are not short of refineries; whether they were short of army value or held home by a threat needs the values at 7500 (see the limit above).

On the authored control maps (60 sides) every first wave came by 7500, on main and on the #1111 head.

## kestrel_flats: 15 sides with no wave by 7500 (#1111 head)

| Seed | Side | Faction | First wave | 2nd refinery | Harvest @9000 | Units @9000 | Buildings @9000 | First kill | main: first wave | main: 2nd refinery |
|---|---|---|---|---|---|---|---|---|---|---|
| 2 | P1 | renew | 8115 | 7065 | 20700 | 38 | 12 | never | 8115 | 7650 |
| 2 | P2 | fossil | 8115 | 7665 | 18000 | 27 | 12 | never | 8115 | 8250 |
| 3 | P1 | fossil | 8115 | 6270 | 21000 | 10 | 12 | 8295 | 8115 | 7830 |
| 3 | P2 | renew | 7695 | 5970 | 21600 | 26 | 12 | 8205 | 7485 | never |
| 4 | P2 | fossil | 7920 | 6045 | 20500 | 26 | 11 | 7710 | 7920 | 6045 |
| 7 | P1 | fossil | 8115 | 5700 | 23000 | 13 | 12 | 7770 | 8115 | 5700 |
| 13 | P1 | fossil | 8115 | 5970 | 15000 | 3 | 9 | 7680 | 8115 | 6210 |
| 14 | P2 | fossil | 7515 | 5235 | 26000 | 11 | 12 | 7215 | 7515 | 5235 |
| 16 | P2 | fossil | 8115 | 5025 | 18000 | 28 | 12 | 7410 | 8115 | 5025 |
| 24 | P1 | renew | 8115 | never | 1800 | 1 | 5 | 8610 | 8115 | never |
| 24 | P2 | fossil | 8115 | never | 2000 | 2 | 5 | 8595 | 8115 | never |
| 25 | P1 | fossil | 8115 | 7695 | 12500 | 12 | 12 | 8520 | 8115 | 7695 |
| 25 | P2 | renew | 8115 | 7215 | 14850 | 20 | 12 | 8535 | 8115 | 7215 |
| 27 | P1 | fossil | 7905 | 5565 | 21150 | 14 | 12 | 7350 | 7905 | 5565 |
| 28 | P2 | fossil | 8115 | 5220 | 29400 | 7 | 12 | 6765 | 8115 | 5220 |

## map_2: 10 sides with no wave by 7500 (#1111 head)

| Seed | Side | Faction | First wave | 2nd refinery | Harvest @9000 | Units @9000 | Buildings @9000 | First kill | main: first wave | main: 2nd refinery |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | P1 | fossil | 8115 | 5385 | 23500 | 23 | 12 | 7470 | 8115 | 5385 |
| 5 | P2 | renew | 7650 | 5070 | 20250 | 17 | 12 | 7080 | 7650 | 5070 |
| 9 | P1 | fossil | 8115 | 5730 | 20000 | 30 | 12 | 8370 | 8115 | 5730 |
| 9 | P2 | renew | 7590 | 5475 | 21600 | 44 | 12 | 8400 | 7590 | 5475 |
| 18 | P2 | fossil | 8115 | 5760 | 18500 | 26 | 12 | 7380 | 8115 | 5895 |
| 21 | P1 | fossil | 8115 | 5970 | 22500 | 14 | 12 | 7800 | 8115 | 5970 |
| 22 | P2 | fossil | 8115 | 5790 | 24325 | 4 | 11 | 7095 | 7875 | 6240 |
| 23 | P1 | fossil | 8115 | 6045 | 17500 | 34 | 12 | 8775 | 8115 | 6045 |
| 23 | P2 | renew | 8085 | 5805 | 19350 | 41 | 12 | 8790 | 8085 | 5805 |
| 24 | P2 | fossil | 7695 | 5895 | 23500 | 32 | 12 | 8085 | 7695 | 5895 |

## map_3: 22 sides with no wave by 7500 (#1111 head)

| Seed | Side | Faction | First wave | 2nd refinery | Harvest @9000 | Units @9000 | Buildings @9000 | First kill | main: first wave | main: 2nd refinery |
|---|---|---|---|---|---|---|---|---|---|---|
| 4 | P1 | renew | 8115 | 7395 | 19350 | 25 | 12 | 8685 | 8115 | 7395 |
| 4 | P2 | fossil | 8115 | 8100 | 12750 | 8 | 12 | 8700 | 8115 | 8100 |
| 5 | P1 | fossil | 8085 | 5280 | 24625 | 21 | 12 | 6750 | 8085 | 5280 |
| 6 | P2 | fossil | 8115 | 5625 | 19000 | 33 | 12 | 7605 | 8115 | 5625 |
| 9 | P1 | fossil | 7800 | 6750 | 26500 | 22 | 12 | 7470 | 7515 | 7740 |
| 10 | P1 | renew | 8085 | 6660 | 22950 | 36 | 12 | 8550 | 8115 | 7200 |
| 10 | P2 | fossil | 8115 | 7215 | 15500 | 12 | 12 | 8610 | 8115 | 7215 |
| 11 | P1 | fossil | 7605 | 5430 | 22750 | 20 | 12 | 7380 | 7605 | 5430 |
| 12 | P2 | fossil | 8115 | 5610 | 28500 | 8 | 12 | 6900 | 8115 | 5610 |
| 13 | P1 | fossil | 8115 | 5790 | 20500 | 24 | 11 | 7515 | 8115 | 6105 |
| 18 | P2 | fossil | 7785 | 5685 | 21000 | 10 | 12 | 7020 | 7785 | 5685 |
| 19 | P1 | fossil | 7605 | 5520 | 20000 | 11 | 12 | 6510 | 7605 | 5520 |
| 19 | P2 | renew | 8115 | 5805 | 19800 | 45 | 12 | 6510 | 8115 | 5805 |
| 21 | P1 | fossil | 8115 | 4650 | 23000 | 6 | 12 | 7080 | 8115 | 4650 |
| 24 | P2 | fossil | 8115 | 6630 | 21675 | 11 | 12 | 6255 | 8115 | 7155 |
| 27 | P1 | fossil | 8115 | never | 3000 | 2 | 5 | 8655 | 8115 | never |
| 27 | P2 | renew | 8115 | never | 3600 | 2 | 6 | 8655 | 8115 | never |
| 28 | P1 | renew | 8115 | 6840 | 16650 | 25 | 12 | 8580 | 8115 | 6840 |
| 28 | P2 | fossil | 8115 | 7305 | 14025 | 9 | 12 | 8565 | 8115 | 7305 |
| 29 | P1 | fossil | 8115 | 7035 | 16000 | 25 | 12 | 8325 | 8115 | 7035 |
| 29 | P2 | renew | 8115 | 6645 | 19350 | 37 | 12 | 8295 | 8115 | 6645 |
| 30 | P2 | fossil | 7785 | 6675 | 24500 | 40 | 12 | 5925 | 8115 | 7485 |

## Summary (#1111 head)

| Type | No-wave sides | With 2 refineries by 7500 | Without | Wave later (range) | Never |
|---|---|---|---|---|---|
| kestrel_flats | 15 | 11 | 4 | 15 (7515-8115) | 0 |
| map_2 | 10 | 10 | 0 | 10 (7590-8115) | 0 |
| map_3 | 22 | 19 | 3 | 22 (7605-8115) | 0 |
