# The balance between the two sides (row 262), 2026-12-25

On the maps Skirmish makes, two equal computers give the Lumen Accord 56 % and the Derrick League 44 %.
A slower Brine Runner (speed 93 to 88) makes it 52 to 48. **The four fixed maps stay uneven either
way.** Michael chose 88 on 2026-12-25; the change ships with this report. "Today" below is 93.

All matches ran in GitHub Actions (native sim, both sides on the same level, 30-minute cap). Shares are
the League's; an undecided match counts half. Ranges are 95 %, drawn over map pairs: seeds 2k-1 and 2k
are one map from both seats. The matches ran on 369e00cb plus the tank crush of row 255 before it merged
(#1339): tanks 20, harvesters 0. On main a harvester crushes too, but only on its owner's move order.
Switched off (run 51767828237), the crush changed the share by -1.2 points on Normal (-3.6 to +1.1) and
+0.2 on Hard (-2.3 to +2.8), so no effect is shown.

## 1. The unchanged game on generated maps

Skirmish plays a generated map: three landscapes, sizes 48, 56 and 64. 4 680 matches, seeds 2041-2200
and 3001-3100:

| | Normal | Hard |
| --- | --- | --- |
| Open Plains | 40.9 (37-44) | 43.6 (40-47) |
| River Valley | 41.5 (38-45) | 43.1 (39-47) |
| High Ground | 46.0 (42-50) | 46.9 (43-51) |
| The default map (Open Plains 56) | 43.7 (38-50) | 46.2 (39-53) |
| All | 42.8 (41-45) | 44.5 (42-47) |

- Together 43.7 % (42.1-45.3): the Accord leads, inside the 40-60 % rule.
- The verdict set beforehand was read on seeds 2041-2200 alone and is OPEN, not level: Open Plains on
  Normal had 39.2 % (35-44) there, and the default map 37.2 % (29-45). On the fresh seeds the default
  map had 54 %, so that low figure was largely chance.

## 2. Why the Accord leads

The Brine Runner drove 1.4 tiles/s against the Tanker's 1.1 and carries 450 against 500. By 9:00 the
Accord has harvested 9 % more and has 28 % more army. Four single changes were tried:

| Change | Seeds | League | Paired change | Accord's extra harvest at 9:00 |
| --- | --- | --- | --- | --- |
| Wind Park cost 250 to 300 | 2141-2200 | 43.7 | +0.2 (-3.3 to +3.8) | - |
| Brine Runner load 450 to 425 | 2141-2200 | 45.6 | +2.1 (-1.6 to +6.0) | 7 % |
| Brine Runner speed 93 to 83 | 2141-2200 | 52.7 | +9.3 (+5.4 to +13.2) | 3 to 4 % |
| Brine Runner speed 93 to 83 | 3001-3100 | 51.8 | +8.0 (+5.1 to +10.9) | 3 % |
| Brine Runner speed 93 to 88 | 3001-3100 | 48.2 | +4.4 (+1.4 to +7.4) | 6 % |

Both speeds keep every landscape and level inside 40-60 % on the fresh seeds. 88 is the smaller change
and takes less from the Accord, so it was the candidate. It leaves River Valley on Normal at 42.2 %.

## 3. What a player meets

Scripted players (rush, mid, strong, weak) on generated maps of size 56, 480 matches a cell, seeds
3201-3240. The player's score in %, undecided counted as half:

| Level | Player against computer | Today | Speed 88 | Paired change |
| --- | --- | --- | --- | --- |
| Normal | League against Accord | 69.9 | 70.7 | +0.8 (-1.6 to +3.2) |
| Normal | Accord against League | 75.7 | 72.6 | -3.1 (-5.3 to -1.1) |
| Easy | League against Accord | 92.9 | 93.5 | +0.6 (-0.5 to +1.9) |
| Easy | Accord against League | 94.9 | 93.6 | -1.2 (-2.4 to -0.1) |

On Normal the two sides come 6 points apart today and 2 with 88. The weak player as the League goes
from 18 to 24 % on Normal (+0.8 to +11.2 points); no other player as the League shows a change.

## 4. The four fixed maps stay uneven

100 matches a cell, seeds 3201-3300, so each figure is good to about 10 points:

| Map | Normal today | Normal 88 | Hard today | Hard 88 |
| --- | --- | --- | --- | --- |
| Kestrel Flats | 38 | 44 | 65 | 67 |
| Heron Fords | 30 | 21 | 10 | 10 |
| Curlew Crags | 23 | 51 | 20 | 18 |
| Highland (template) | 31 | 37 | 31 | 38 |

- 88 does not bring Kestrel Flats and the others into 40-60 % together. On Hard they lie on opposite
  sides, so a number that helps one side on every map cannot do it. No set of two or three numbers that
  could was found; that none exists is not proven.
- Skirmish does not play these maps, so no unit is tuned after them. Making them even means changing
  the maps.

## 5. How to read the gate's faction figure

The gate plays Kestrel Flats, Normal against Normal, and does not change (Michael, 2026-12-23). Read its
faction figure as "has the balance on Kestrel Flats moved since the last gate", not as "are the sides
even in the game". The gate's seeds (1001-1200) were not played here.

## Limits

- Computers and scripted players say nothing of how a match feels.
- The three generated landscapes were judged on Normal and Hard; Easy only with the scripted players.

Runs: 51767828237, 51773533988, 51776762785 (generated maps), 51781365712 (scripted players),
51785079440 (fixed maps). The scenes are on `claude/r262-measure`, never merged.
