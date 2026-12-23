# Normal at 60 % and a recovery from a raid (row 278), 2026-12-23

Michael won two Skirmish matches as the Derrick League against the Lumen Accord: Easy at 6:31, and
Normal at 8:38. On Normal they built 55 units against 17, lost 2 against 8 and harvested 27,450
against 8,100. They asked for a slightly harder Normal, but with an army of at most 60 % of theirs:
a computer steers every unit by itself, a person does not.

| Normal (`data/ai/difficulty/normal.tres`) | Before | Now |
| --- | --- | --- |
| `adapt_army_percent`: the share of the player's strength its army may reach | 85 | 60 (70 since row 280, below) |
| `adapt_counter_percent` (new): the counter share while the cap is above its floor | (30) | 60 |
| `raid_recovery` (new): `AiRecover` | none | 1 |

Easy, Hard, the campaign and the frozen perf files keep their values.

## What held Normal back

Undisturbed it harvests about 26,000 and builds about 53 units by 8:38, three times Michael's card.
With all its harvesters dead at 3:40 to 5:00 it often froze for good: a new one costs 1,200 and it
had a few hundred. Frozen matches show 6,500 to 10,000 harvested and 11 to 22 built at 8:38, like
the card. That this happened to Michael is inferred, not known.

## The players

Scripts, 30-minute cap, native sim, Kestrel Flats and Highland, both factions. **rush:** infantry
from 3:20 that hunts harvesters, the closest to Michael. **mid:** attacks from about 14:00 at 67 %
income. **strong:** the same at full income. **weak:** at 35 %. **home:** 35 %, never attacks.

## Without a raid: as hard as before

GitHub Actions run 51356609320, seeds 2209-2224, 64 matches a cell. The difference is paired, match by
match, with its 95 % range.

| Player | Length, before / now | Units lost, before / now | Difference in units lost | Defeats, before / now |
| --- | --- | --- | --- | --- |
| rush | 18:22 / 17:56 | 106 / 106 | -0.8 (-13.3 to 12.0) | 2 / 1 |
| mid | 19:58 / 19:30 | 84 / 80 | -3.5 (-12.5 to 5.2) | 2 / 0 |
| strong | 16:23 / 16:22 | 63 / 65 | +1.5 (-1.9 to 4.9) | 0 / 0 |
| weak | 22:29 / 22:32 | 74 / 76 | +1.9 (-1.5 to 5.1) | 28 / 27 |
| home | 26:05 / 26:09 | 85 / 79 | -5.8 (-8.2 to -3.5) | 23 / 21 |

No player who attacks meets a clearly easier or harder Normal. The lower share alone made it easier:
in run 51349785408 (seeds 2217-2224, 32 a cell) mid went from 20:00 and 84 lost to 18:27 and 71.

## After a raid: it comes back

Every harvester removed once at the time given, at 4:20 the refinery too; 32 matches a cell, seeds
2217-2224. "Without" is 60 % alone (run 51349785408), "with" is the shipped version (51356609320). Each
cell: player's wins, mean length, player's units lost, matches Normal spent over 4 minutes with no
harvester.

| Player, raid | Without | With |
| --- | --- | --- |
| rush, 3:40 | 32, 6:53, 4, 6 | 32, 6:53, 3, 5 |
| rush, 4:20 | 29, 12:06, 30, 23 | 32, 11:24, 48, 6 |
| rush, 5:00 | 28, 16:20, 78, 20 | 30, 15:26, 83, 9 |
| mid, 3:40 | 32, 16:08, 0, 32 | 32, 17:49, 68, 0 |
| mid, 4:20 | 32, 16:06, 3, 32 | 32, 17:23, 63, 0 |
| mid, 5:00 | 32, 16:41, 26, 22 | 32, 17:21, 59, 0 |
| strong, 3:40 | 32, 15:59, 0, 32 | 32, 16:20, 55, 0 |
| strong, 4:20 | 32, 15:59, 4, 32 | 32, 16:17, 50, 0 |
| strong, 5:00 | 32, 16:07, 29, 16 | 32, 16:21, 51, 0 |
| weak, 3:40 | 32, 17:52, 3, 32 | 0, 29:49, 111, 0 |
| weak, 4:20 | 32, 18:42, 16, 32 | 0, 27:51, 86, 0 |
| weak, 5:00 | 16, 21:41, 37, 16 | 0, 26:50, 92, 0 |

## The price

- **A rush that keeps up the pressure still wins as fast.** The rule costs the rush player more units
  at 4:20, not more time, and at 3:40 it changes nothing.
- **A weak player loses a shortcut:** a complete raid no longer decides the match for them.
- Without a raid Normal is about as hard as before, not harder.

## Tried and dropped

- Units before the next building: weak lost 9 of 16 instead of 4.
- A defence right after the barracks, `defences_max` 3, `adapt_wave_percent` 60: no clear gain.
- The counter share at 60 under the floor too: home had 305 less army at 15:00 (64 matches, 95 %
  range -489 to -126), and at 45 still 177 less (-338 to -34). Above the floor only, it has 39 more
  (5 to 86).

## Not affected

Normal against Normal, 40 matches, seeds 2201-2240: main 85c087856 (run 51348974125) and the branch
(51349817671) gave the same report field by field, state hashes included (at 9bf4f16b6; the later changes act only against a human). Both new fields need a
human to adapt to. No mission loads `normal.tres`.

## How far to trust it

The direction, not the figures. The raids are forced by the harness and take every harvester at once;
the rush script loses about 100 units where Michael lost 2; the menu's Highland is generated, this
one is the template. Felt difficulty is Michael's playtest.

**Checked again with the game's Command lag (row 280).** The scene behind the tables above let the
computers act in the tick they think; the game and `balance.yml` hold their Commands back a tick or
more. With the lag (run 51423713629, seeds 2209-2224, 64 a cell) the findings stand. Player's units
lost, no raid, before row 278 / at 60: rush 112 / 108, mid 72 / 72, strong 59 / 62, weak 79 / 85, home
78 / 72; weak and home are defeated no more often. After the 4:20 raid, matches frozen over 4 minutes,
without the rule / with it: mid, strong, weak and home 64 / 0, but **rush 51 / 25**: against steady
pressure the recovery fails more often than the table above says. **Open:** after a raid by a fast
player 25 of 64 still stand still for more than 4 minutes; it is the first thing to look at if Michael
finds Normal too easy. Row 279's attack rule changes Normal's
difficulty nowhere clearly (run 51424060585). The scene with the lag is on `claude/r278-measure`.

## Row 280, the same day: 60 to 70 %

Michael played the merged row 278 on Normal and won in 7:59. They and the computer built 43 units
each; they lost 17, the computer 35 and 10 buildings; harvested 27,500 against 19,800. The recovery
does its job. They asked for "Måske 70%" and approved the value
with the figures below (Michael, 2026-12-23): `adapt_army_percent` goes from 60 to 70.

GitHub Actions run 51412647496, seeds 2209-2224, 64 matches a cell, row 279 included. Each cell:
player's wins, mean length, player's units lost.

| Player, no raid | 60 | 70 (now) | 80 |
| --- | --- | --- | --- |
| rush | 58, 16:43, 100 | 56, 17:20, 102 | 54, 17:36, 109 |
| mid | 63, 18:52, 76 | 63, 19:13, 79 | 63, 19:26, 81 |
| strong | 64, 16:14, 59 | 64, 16:19, 61 | 64, 16:16, 62 |
| weak | 0, 22:43, 73 | 0, 22:43, 74 | 0, 22:43, 72 |
| home | 0, 26:09, 79 | 0, 26:09, 83 | 0, 26:09, 86 |

- **70 is a small step.** For the attacking players the paired difference to 60 is not clear in any
  case (strong +2.1 units lost, 95 % range -0.4 to 4.5). weak and home lose no more matches.
- **Until about 5:00 the cap binds for nobody.** Normal keeps its credits for the next building, so
  the infantry queue stands idle 72 % of the time against rush and 48 % against strong.
- **At 7:00** against strong the cap alone stops the vehicle queue 50 % of the time at 60 and 26 % at
  70: Normal has 5,174 army instead of 4,756.
- After the 4:20 raid the three values play almost alike.

**With the game's lag** (run 51423713629, same seeds, 64 a cell) the answer is the same. Player's
units lost, 60 / 70: rush 108 / 115, mid 72 / 73, strong 62 / 62, weak 85 / 83, home 72 / 76. Paired
difference for strong +0.2 (95 % range -2.4 to 2.6), for rush +6.8 (-4.3 to 17.3). Normal's army against
strong at 7:00: 51 % of the player's at 60, 53 % at 70.

### Three other values, tried at 70 and dropped

Run 51415664216, seeds 2209-2224, 64 matches a cell, no raid, played without the lag.

| At 70 % | nothing else | `hold_order_only` 1 | `factories_max` 2 | `defences_max` 3 |
| --- | --- | --- | --- | --- |
| strong, 5:00: army, Normal / player | 1,247 / 1,267 | 1,787 / 1,288 | 998 / 1,267 | 1,084 / 1,277 |
| strong, 7:00 | 5,174 / 9,361 | 5,468 / 9,381 | 4,401 / 9,434 | 4,830 / 9,371 |
| rush, 5:00 | 574 / 2,610 | 864 / 2,445 | 496 / 2,750 | 552 / 2,724 |
| rush, 7:00 | 1,455 / 2,598 | 1,260 / 2,116 | 1,120 / 3,001 | 1,382 / 2,660 |
| rush: length, units lost | 17:20, 102 | 16:41, 100 | 16:13, 85 | 16:40, 101 |
| mid | 19:13, 79 | 19:26, 81 | 19:48, 75 | 19:38, 84 |
| strong | 16:19, 61 | 16:16, 58 | 16:27, 58 | 16:23, 62 |
| weak: defeats | 27 | 29 | 26 | 27 |
| home: defeats | 21 | 12 | 14 | 23 |
| strong: 1st attack, start and army value | 6:24, 3,542 | 5:38, 2,592 | 7:00, 4,400 | 6:39, 3,927 |
| strong: 2nd attack | 8:26, 9,046 | 7:58, 7,291 | 8:56, 9,757 | 8:41, 9,514 |
| weak: 1st attack | 5:23, 1,266 | 5:12, 1,311 | 6:00, 1,222 | 5:38, 1,255 |

- `factories_max` 2 makes Normal easier (rush loses 17 units fewer, 95 % range 9 to 25).
- `defences_max` 3 leaves home with 371 less army at 15:00 (92 to 635) and costs an attacker nothing
  clear.
- `hold_order_only` 1 gives 40 to 50 % more army at 5:00 and an earlier, smaller first attack, but
  costs the player no more units. Against strong it stands at 139 % of the player's army at 5:00,
  where Michael wants Normal well below theirs.
- `hold_order_only` 1 also moves Normal against Normal on Kestrel Flats, 200 matches, seeds 2201-2400:
  the Derrick League wins 191 and the Lumen Accord 2 (7 unfinished; run 51418638854). Without it: 108
  to 83 (9 unfinished; run 51418633879). **That is one map, not a side that breaks:** Hard, which has
  the field, goes to the League on Kestrel Flats (173 to 14, run 51420155267) and to the Accord on
  Heron Fords (174 to 12, run 51420161724). Row 281 looks into it.
- So the field stays out of Normal because of its army at 5:00 and because it costs the player nothing
  more.
