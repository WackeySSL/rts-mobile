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

## The 32 all-in sides: why no regular wave before t8100 (probe run 48299780659, branch claude/row93-wave-probe 85e58d505)

Probe columns, per side, read-only (no behaviour change; same seeds, the same results as run 48280753039 where checked below): ready-army value and army value at 7500, harvest at 7500, the most ready value before the all-in, and the thinks from `wave_first_tick` to t8100 a base threat held the launch (and how many of those with the ready value at 4000 or more), plus thinks with no staging point or no base estimate.

Buckets: (a) the ready army never reached `wave_first_strength` 4000 before t8100; (b) it did, and a threat held the launch at a think where it stood at 4000 or more; (c) other.

| Type | Seed | Side | Harvest @7500 | Army @7500 | Ready @7500 | Max ready < 8100 | Threat thinks (at ≥ 4000) | No staging / no base | Bucket |
|---|---|---|---|---|---|---|---|---|---|
| kestrel_flats | 2 | P1 | 12600 | 1600 | 1600 | 3000 | 0 (0) | 0 / 0 | a |
| kestrel_flats | 2 | P2 | 9000 | 1000 | 1000 | 1400 | 6 (0) | 0 / 0 | a |
| kestrel_flats | 3 | P1 | 14875 | 2100 | 2100 | 3800 | 23 (0) | 0 / 0 | a |
| kestrel_flats | 7 | P1 | 17000 | 3700 | 3700 | 5900 | 53 (33) | 0 / 0 | b |
| kestrel_flats | 13 | P1 | 14000 | 2040 | 2040 | 2085 | 60 (0) | 0 / 0 | a |
| kestrel_flats | 16 | P2 | 15500 | 3100 | 3100 | 4340 | 54 (10) | 0 / 0 | b |
| kestrel_flats | 24 | P1 | 1800 | 200 | 200 | 200 | 0 (0) | 0 / 0 | a |
| kestrel_flats | 24 | P2 | 2000 | 200 | 200 | 200 | 0 (0) | 0 / 0 | a |
| kestrel_flats | 25 | P1 | 8000 | 300 | 300 | 400 | 0 (0) | 0 / 0 | a |
| kestrel_flats | 25 | P2 | 9525 | 600 | 600 | 1200 | 0 (0) | 0 / 0 | a |
| kestrel_flats | 28 | P2 | 22000 | 1800 | 1800 | 3270 | 129 (0) | 0 / 0 | a |
| map_2 | 1 | P1 | 17500 | 3900 | 3900 | 4000 | 39 (5) | 0 / 0 | b |
| map_2 | 9 | P1 | 15000 | 2300 | 2300 | 3700 | 16 (0) | 0 / 0 | a |
| map_2 | 18 | P2 | 14000 | 2500 | 2500 | 2785 | 36 (0) | 0 / 0 | a |
| map_2 | 21 | P1 | 15500 | 2500 | 2500 | 4265 | 55 (2) | 0 / 0 | b |
| map_2 | 22 | P2 | 19000 | 1800 | 1800 | 4210 | 86 (2) | 0 / 0 | b |
| map_2 | 23 | P1 | 13000 | 1700 | 1700 | 2500 | 0 (0) | 0 / 0 | a |
| map_3 | 4 | P1 | 10350 | 1300 | 1300 | 1600 | 0 (0) | 0 / 0 | a |
| map_3 | 4 | P2 | 8000 | 600 | 600 | 800 | 0 (0) | 0 / 0 | a |
| map_3 | 6 | P2 | 14500 | 3300 | 3300 | 3500 | 34 (0) | 0 / 0 | a |
| map_3 | 10 | P2 | 10500 | 1000 | 1000 | 1500 | 9 (0) | 0 / 0 | a |
| map_3 | 12 | P2 | 20650 | 2000 | 2000 | 4600 | 87 (10) | 0 / 0 | b |
| map_3 | 13 | P1 | 15500 | 2800 | 2800 | 3216 | 64 (0) | 0 / 0 | a |
| map_3 | 19 | P2 | 15025 | 3300 | 3300 | 3600 | 4 (0) | 0 / 0 | a |
| map_3 | 21 | P1 | 19000 | 2104 | 2104 | 4900 | 80 (7) | 0 / 0 | b |
| map_3 | 24 | P2 | 15000 | 3500 | 3500 | 3800 | 7 (0) | 0 / 0 | a |
| map_3 | 27 | P1 | 2500 | 200 | 200 | 200 | 0 (0) | 0 / 0 | a |
| map_3 | 27 | P2 | 3150 | 200 | 200 | 200 | 0 (0) | 0 / 0 | a |
| map_3 | 28 | P1 | 11250 | 1400 | 1400 | 2000 | 0 (0) | 0 / 0 | a |
| map_3 | 28 | P2 | 10000 | 1000 | 1000 | 1200 | 0 (0) | 0 / 0 | a |
| map_3 | 29 | P1 | 10500 | 1000 | 1000 | 1400 | 0 (0) | 0 / 0 | a |
| map_3 | 29 | P2 | 12150 | 1600 | 1600 | 2400 | 0 (0) | 0 / 0 | a |

| Type | (a) never 4000 | (b) threat at ≥ 4000 | (c) other |
|---|---|---|---|
| kestrel_flats | 9 | 2 | 0 |
| map_2 | 3 | 3 | 0 |
| map_3 | 13 | 2 | 0 |
| all | 25 | 7 | 0 |

Probe run vs #1111 run 48280753039, per side (first wave, harvest at 9000): 180 identical, 0 different.

Reading: in 25 of the 32 all-in sides the ready army never stood at 4000 before t8100: the most it reached was 200 to 3800 (12 of them under 2400). In the other 7 it did reach 4000 (most 4000 to 5900), but each time a threat stood at the base, so the launch waited; their thinks with a threat were 39 to 87 of the thinks from `wave_first_tick` to t8100. No side lost thinks to a missing staging point or base estimate (bucket c is empty).
