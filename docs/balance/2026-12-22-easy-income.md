# Easy earns a quarter (row 276), 2026-12-22

Michael won on the gentler Easy of row 268 (main 46680428f, Derrick League against Lumen Accord) at
24:18 and said "Easy er stadig alt for svært". They built 152 units against 153, lost 127 against
141, lost 0 buildings against 12 and harvested 58,500 against 40,825.

| Easy (`data/ai/difficulty/easy.tres`) | Before | Now |
| --- | --- | --- |
| `income_percent`: the share of the unloaded credits it gets | 100 | 25 |
| `adapt_army_percent`: the share of the player's army it may match | 40 | 25 |

Michael approved both on 2026-12-22, knowing the price: a player who attacks from about 8 to 9
minutes on meets an Easy that has not attacked. They had first approved 40 and 25; the measurement
below shows why that was not used.

## The run

GitHub Actions run 51175381388: 768 matches of a scripted player against Easy, native sim, Kestrel
Flats, 30-minute cap, main 46680428f, seeds 2101-2116, both factions, 32 matches a cell. Players:

- **card, card2:** made to resemble the result card. Mostly infantry, head-on attacks, no retreat.
  "card" reaches Easy's base at about 10:40, "card2" at about 8:45 with smaller groups.
- **strong:** row 268's script. It builds up and attacks from about 14:00.
- **weak:** the same at 35 % income.

Each cell: matches won, mean length, units Easy built (most in one match).

| Income / army share | card | card2 | strong | weak |
| --- | --- | --- | --- | --- |
| 100 / 40 (before) | 0, 30:00, 203 (227) | 0, 30:00, 208 (224) | 32, 16:29, 80 (111) | 21, 25:06, 93 (134) |
| 30 / 25 | 32, 15:54, 48 (74) | 32, 17:13, 52 (89) | 32, 16:02, 56 (62) | 32, 20:47, 50 (68) |
| 25 / 40 | as 25 / 25 | as 25 / 25 | as 25 / 25 | 32, 19:38, 42 (50) |
| **25 / 25 (now)** | 32, 14:34, 35 (52) | 32, 15:58, 33 (61) | 32, 15:59, 45 (49) | 32, 20:28, 42 (53) |
| 20 / 25 | 32, 14:04, 23 (37) | 32, 14:46, 20 (33) | 32, 15:57, 34 (37) | 32, 19:05, 33 (42) |

- **The bank:** before, Easy held 7,700 to 10,300 credits at 12:00 against card, card2 and strong
  and about 18,500 against weak. At 25 % it holds about 100 to 300, and about 2,100 against weak.
- **The income does the work.** At 25 % income, the smaller army share or a wave cap of 1,500 changes
  almost nothing. The smaller share alone (100 / 25) helped card to 1 win in 16.
- **Weak, by faction:** before, 16 of 16 as the League and 5 of 16 as the Lumen Accord. Now 16 and
  16.
- **Easy's base** of seven buildings stands at about 6:30 to 7:15 (before: about 2:30).
- **Attacks:** the first wave leaves at about 13:15 as before, 1.1 to 2.3 a match. Against card and
  card2 none comes, because Easy is already defending its base (before: about 7).

## Why not 40 / 25

The pair approved first, from run 51173106328 (seeds 2001-2008, 8 matches a cell; wins, mean length
of the wins, units Easy built). The player's side is named:

| 40 / 25 | card | card2 | strong | weak |
| --- | --- | --- | --- | --- |
| Derrick League | 8, 21:11, 117 | **0**, none, 181 | 8, 15:53, 66 | 8, 21:59, 65 |
| Lumen Accord | 8, 14:50, 67 | 8, 16:02, 69 | 8, 15:43, 73 | 7, 24:04, 74 |

The bank is gone at 40 % income too, but the steady income still replaces losses. As the League, the
side Michael plays, card met 117 units and card2 never won.

A least time between Easy's army units was also tried (temporary code, run 51174119066). It works
together with a lower income, but needs a new field and gives nothing that 25 % does not.

## How far to trust it

Trust the direction, not the figures: scripts, one map. The card scripts harvest about twice Easy's
ore and lose no building, and against the Easy before this row they do worse than Michael did. Felt
difficulty is Michael's playtest.

**Checked again with the game's Command lag, 2026-12-23.** The scene above let the computers act in the
tick they think; the game holds their Commands back a tick or more. With the lag (run 51428016374, seeds
2101-2116, Kestrel Flats, 32 a cell) nothing changes: 25 / 25 is won in 32 of 32 by every player (card
14:30, card2 15:43, strong 15:59, weak 20:01; units Easy built 31, 32, 44, 41), and 100 / 40 by card 0,
card2 0, strong 32 and weak 22. The scene with the lag is on `claude/r278-measure`.

## Known gaps

- **Easy stops for good if it loses its only tanker while poor.** A new one costs 1,200, Easy holds
  a few hundred at most, and production waits for the tanker's price. At 100 % the bank paid for the
  replacement. Counted in run 51181134369 (income 25, share 25, 128 matches, all won): Easy lost its
  tanker in 94 and never bought it back. Mostly that is the final assault, half a minute before the
  end (median); in 9 matches it stood without one for over 3 minutes, at most 7.9. A player who
  hunts the tanker early gets a base that builds nothing more.
  - *Accepted (the lead, 2026-12-22):* a raid that decides the match is a fair reward on Easy.
  - *Tried and dropped:* a reserve, unit production leaving one tanker's price unspent (same run). It
    paid for a replacement only when the tanker died at 10:00, not at 6:00 or 8:00, and Easy built 28
    units a match instead of 40 even when nobody touched the tanker.
  - *Left open,* if Easy turns out to just stand there: a rescue price for the last tanker, like the
    human's refinery rescue (row 238).
- The result card's "Credits harvested" counts the ore before the percent, so Easy's figure there
  does not fall with its income.
