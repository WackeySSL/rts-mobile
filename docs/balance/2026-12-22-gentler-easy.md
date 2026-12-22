# A gentler Easy (row 268), 2026-12-22

Michael won an Easy match on the 5238a8b27 build (Derrick League against Lumen Accord, 19:23) and
said Easy is at Normal's level. They built 91 units against 55, lost 60 against 51, lost 0 buildings
against 7 and harvested 63,500 against 15,300. Michael approved the three numbers below the same day.

| Easy (`data/ai/difficulty/easy.tres`) | Before | Now |
| --- | --- | --- |
| E1 `adapt_army_percent`: the share of the player's army it may match | 70 | 40 |
| E2 `adapt_defence_percent`: the share of the player's armed buildings counted | 50 | 0 |
| E3 `wave_max_value`: the most one wave takes | 5000 | 2500 |

## The run

GitHub Actions run 51005712649: 80 matches of a scripted player against Easy, native sim, Kestrel
Flats, 30-minute cap, main 0443370e. The player builds up, attacks from about 14:00 and is the side
Easy adapts to. Four seeds (3-6), both factions, two incomes and five settings. "Full income" is a
strong player, "35 %" a weak one. Averages per match, 8 matches a row.

**Player at full income**

| Easy | Won in 30 min | Units lost, player / Easy | Easy's army 6:00 / 12:00 / 15:00 | Waves | Average wave |
| --- | --- | --- | --- | --- | --- |
| before | 5 of 8 | 107 / 119 | 3,560 / 16,500 / 12,900 | 3.0 | 4,600 |
| E1 | 8 of 8 | 37 / 81 | 2,050 / 10,100 / 7,500 | 1.0 | 5,000 |
| E2 | 8 of 8 | 91 / 131 | 2,950 / 16,800 / 13,000 | 2.8 | 4,300 |
| E3 | 5 of 8 | 138 / 140 | 3,560 / 16,500 / 13,400 | 3.9 | 2,300 |
| **all three** | 8 of 8 | 33 / 76 | 1,650 / 9,600 / 6,900 | 1.1 | 2,400 |

**Player at 35 % income**

| Easy | Won in 30 min | Units lost, player / Easy | Easy's army 12:00 / 15:00 |
| --- | --- | --- | --- |
| before | 0 of 8 | 146 / 119 | 1,150 / 2,940 |
| E1 | 4 of 8 | 99 / 90 | 650 / 1,390 |
| E2 | 2 of 8 | 137 / 121 | 600 / 2,070 |
| E3 | 0 of 8 | 149 / 120 | 1,150 / 2,790 |
| **all three** | 4 of 8 | 104 / 90 | 500 / 930 |

- E1 carries the effect: Easy answered every unit the player built. E2 stops the player's defences from raising
  Easy's army. E3 alone makes a match longer, because the army stays home; with E1 it halves the
  wave the player meets.
- Easy still attacks: the first wave leaves between 12:02 and 15:33 with every setting. In 1 of 8
  matches the strong player won before it came.
- No match was lost to Easy.

## How far to trust it

Trust the direction, not the figures. The player is a script, the map is one, and the seeds are few
and from the tuning range (1-100), not the candidate range (2001-2200). The script out-harvests Easy about 2
to 1, where Michael did 4 to 1, and loses fewer units than Easy, where Michael lost more. Felt
difficulty is Michael's playtest.

## Open

- **The weak Lumen player never won**, with any setting; all wins at 35 % income are the Derrick
  League's. It fits the gate, where the League wins 64.8 % of 200 matches. Not tuned here.
- **Normal, the next step:** only its five `adapt_*` values act against a human alone. AI-vs-AI runs
  set no `adapt_target`, so the gate does not see them. The first two to try are the army share (85)
  and the defence share (50). The first wave (4:30), the all-in (9:00) and the growth (25 %) move the
  gate too.
