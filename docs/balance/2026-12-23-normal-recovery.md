# Normal at 60 % and a recovery from a raid (row 278), 2026-12-23

Michael won two Skirmish matches as the Derrick League against the Lumen Accord: Easy at 6:31, and
Normal at 8:38. On Normal they built 55 units against 17, lost 2 against 8 and harvested 27,450
against 8,100. They asked for a slightly harder Normal, but with an army of at most 60 % of theirs:
a computer steers every unit by itself, a person does not.

| Normal (`data/ai/difficulty/normal.tres`) | Before | Now |
| --- | --- | --- |
| `adapt_army_percent`: the share of the player's strength its army may reach | 85 | 60 |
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
