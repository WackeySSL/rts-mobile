## Balance summary

Commit `abc123`, impl `native`, levels `normal,normal`, scenarios `cross`, at most 18000 ticks a match, seeds 1001-1004.

| Matches | Victories | Draws | Timeouts | Dropped | Expired | Stale | Flow full (total, most) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 4 | 4 | 0 | 0 | 0 | 0 | 0 | 1, 1 |

### Win shares (per-mille; a draw or a timeout counts half to each side)

| Group | Value | Share |
| --- | --- | --- |
| faction | fossil | 500 |
| faction | renew | 500 |
| seat | bottom | 500 |
| seat | top | 500 |

### Match length

Median 8.9 min, 90th percentile 8.9 min, longest 8.9 min (8000, 8000 and 8000 ticks).

| Map | Matches | Median | 90th percentile |
| --- | --- | --- | --- |
| kestrel | 4 | 8.9 min | 8.9 min |
| all maps | 4 | 8.9 min | 8.9 min |

### Unit types

| Faction | Type | Produced | Share | Kills per 1 000 credits | Survival | Built in | Healed per 1 000 credits | Mine kills |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| fossil | artillery | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | fossil_bomber | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | fossil_bunk_wagon | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | fossil_drone | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | fossil_fighter | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | fossil_hq_vehicle | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | fossil_patchers | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | fossil_shot_truck | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | fossil_transport | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | harvester | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | heavy_tank | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | light_tank | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | rifle_squad | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| fossil | rocket_squad | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_artillery | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_bomber | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_drone | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_fighter | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_hq_vehicle | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_linecar | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_menders | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_rifle | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_rocket | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_scout | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_seeder | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_tank | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_tanker | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |
| renew | renew_transport | 4 | 71 | 0.00 | 1000 | 4 | 0.00 | 0 |

Share and survival are per-mille, rounded half up; a type that never occurred shows 0.
Kills are an estimate, credited in this order: a shot at the row in the tick it died; else an enemy rupture landing in that tick within its radius (to the strike building's type); else a mine blast of that tick within its radius (to the mine layer's type, also counted as Mine kills); else the row's last shooter; else nobody. Healed is the hp that the type's repairs gave, per 1 000 credits spent on it. Kills by structures (turrets, strike buildings) are not in the unit rows; a cancelled site is neither a loss nor a kill. Kills by free rows (the scenario's units, a refinery's tanker) count, while the credits spent count produced rows only.

### Air and tech

| Reveals | Player-matches that revealed | Kills: ground | air | low air |
| --- | --- | --- | --- | --- |
| 0 | 0 | 0 | 0 | 0 |

Upgrades owned at the end (player-matches): none.
Kills by layer are all credited kills, structures included, by the dead row's layer.


### Timeouts by class

Ended by 15:00 (tick 13500): 4 of 4; by the cap (tick 18000): 4 of 4.

0 timeouts at the cap classed: 0 starved, 0 unfinished, 0 stalemate.

Starved: neither side had a second refinery by tick 8000. Unfinished: one side's army is 3x the other's and at least 3000, or its base plus army 3x. Stalemate: the rest. The gate judges starved and stalemate (check 3a).

### Flags

- the flow cache was full in 1 ticks

Distinct final hashes: 4.

### Gate: FAIL

| Check | What | Value | Limit | Verdict | Detail |
| --- | --- | --- | --- | --- | --- |
| set | a gate set | 0 | 1-1 | fail | 4 matches are not seeds 1001-1100 or 1001-1200 |
| 1 | faction win share | 500 | 400-600 | pass | fossil 500, renew 500 |
| 2 | top seat win share | 500 | 400-600 | pass | top 500 |
| 3a | undecided timeouts | 0 | 0-0 | pass | 0 timeouts: 0 starved, 0 stalemate, 0 unfinished (not judged) |
| 3b | longest match (ticks) | 8000 | 0-18000 | pass |  |
| 4 | least built unit type (matches) | 4 | 2-4 | pass | artillery in 4 of 4 |
| 5 | matches over the stale-drop bound | 0 | 0-0 | pass |  |
| 6 | distinct final hashes | 4 | 4-4 | pass |  |
| 7 | impl is native | 1 | 1-1 | pass | impl native |
