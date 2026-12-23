# The map decides the side in AI against AI (row 281), 2026-12-23

Findings only; nothing was tuned. Row 280 found that `hold_order_only` 1 on Normal moved Normal against
Normal on Kestrel Flats from 108 to 83 for the Derrick League to 191 to 2. The question was whether a
side is broken. It is not: which side wins depends on the map, and the gate plays one map.

## By map

GitHub Actions run 51423750668: the same level on both sides, native sim, 30-minute cap, seeds
2201-2216, both factions from both starts, and 0, 50, 100 or 150 extra start credits for both sides. 128
matches a map and level. Wins League / Accord:

| Map | Normal | Hard |
| --- | --- | --- |
| Kestrel Flats | 62 / 64 | 108 / 20 |
| Heron Fords | 41 / 86 | 11 / 117 |
| Curlew Crags | 27 / 101 | 26 / 100 |
| Highland (template) | 37 / 91 | 24 / 102 |
| All four | 167 / 342 | 169 / 339 |

The rest is unfinished. The scene repeats the balance runs: of 16 shared matches in each of three cells,
14, 14 and 15 have the same winner and end tick.

## Not the start position

Hard against Hard, `balance.yml` custom, cross, 200 matches, seeds 2201-2400:

| Map (run) | Winning side | From the top | From the bottom |
| --- | --- | --- | --- |
| Kestrel Flats (51420155267) | League, 173 to 14 | 87 of 100 | 86 of 100 |
| Heron Fords (51420161724) | Accord, 174 to 12 | 91 of 100 | 83 of 100 |

## Why one win share says little

- **The matches are near copies.** On Kestrel Flats, Hard, 16 seeds give one pair of armies at 4:00 and
  at 5:00, and 6 at 6:00 (Heron Fords: 1, 2 and 10). 200 seeds are not 200 independent matches.
- **A change that favours nobody moves it.** With 0, 50, 100 and 150 extra credits for both, the League
  wins 18, 14, 17 and 13 of 32 on Kestrel Flats (Normal) and 15, 10, 4 and 12 on Heron Fords.
- **The opening does not decide it.** The Accord has more army at 6:00 on every map. On Kestrel Flats
  (Hard) the League wins 79 to 88 % whatever that lead is. The first big fight, at about 8 to 10
  minutes, decides: by 10:00 the League has lost 34 units there and the Accord 51; elsewhere they are
  nearly level (43/43, 45/52, 38/41).

Not known: why that fight goes the League's way on Kestrel Flats. It is the largest of the four maps;
that distance is the reason is an untested guess.

## What it means for the gate

The gate and its rerun (ADR 0031 section 6) play Kestrel Flats only. The last gate's 648 per mille for
the League is a figure for that map; why it was 648 on that commit is not known. It is no evidence that
the League's units are too strong: over four maps the Accord wins about two of three. **No unit is
tuned after it.**

**Proposed, declined by Michael on 2026-12-23:** the same number of matches spread over the four maps,
with a small neutral difference in start credits per seed, judged on the average. The gate stays on
Kestrel Flats, and ADR 0031 and the workflow do not change. The gate's faction figure is therefore a
figure for Kestrel Flats alone.

## Hard against a person

Not broken on either side. Scripted players against Hard, 32 matches a cell, seeds 2209-2224, Kestrel
Flats and Highland (run 51420167334, played without the game's Command lag); player's wins / defeats:

| Hard plays | rush | mid | strong |
| --- | --- | --- | --- |
| Lumen Accord | 23 / 6 | 3 / 29 | 32 / 0 |
| Derrick League | 24 / 0 | 2 / 27 | 32 / 0 |

## Limits

AI against AI says nothing of felt difficulty. Highland is the template, not a generated map as the menu
makes. The scene is on `claude/r281-peer` (3950ba4), never merged.
