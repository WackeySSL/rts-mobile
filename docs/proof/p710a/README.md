# P710a look page: the mission objective card

Proof only (not for main). Head `claude/p710a-mission-card` dcec4b43a. The battle scene on the P701
test rig (`tests/sim/mission/mission_rig.gd`) after 40 ticks of a small fight, at the six sizes of
ADR 0015 §6 with their UI profiles. Each size has the card **unfolded** (just after a message) and
**folded** (after `card_fold_ms`). The rig's objective words are test keys (`mission.test.*`):
no shipped mission has objectives yet.

| Size | Unfolded | Folded |
|---|---|---|
| 1280x720 | ![](p710a_1280x720_open.png) | ![](p710a_1280x720_folded.png) |
| 2400x1080 | ![](p710a_2400x1080_open.png) | ![](p710a_2400x1080_folded.png) |
| 2048x1536 | ![](p710a_2048x1536_open.png) | ![](p710a_2048x1536_folded.png) |
| 720x1280 | ![](p710a_720x1280_open.png) | ![](p710a_720x1280_folded.png) |
| 1080x2400 | ![](p710a_1080x2400_open.png) | ![](p710a_1080x2400_folded.png) |
| 1536x2048 | ![](p710a_1536x2048_open.png) | ![](p710a_1536x2048_folded.png) |

What to check: the card stands in the tutorial card's dock (under the top row, right of the group
column, left of the radar sideways), beside its 48 dp tab "n/N" (primaries done of those shown);
folded, only the tab shows; nothing covers a corner part.

## New player-facing words (Michael's copy check)
`data/missions/text_en.tres`, keys `mission.card.*`:

| Key | Words | Example on the card |
|---|---|---|
| `mission.card.state.done` | DONE | ✓ DONE · Destroy the pump head |
| `mission.card.state.failed` | FAILED | ✗ FAILED · Lose no tanker |
| `mission.card.state.bonus` | BONUS | ★ BONUS · Never seen · Unseen |
| `mission.card.left` | {0} left | 2 left |
| `mission.card.of` | {0} of {1} | 3 of 5 |
| `mission.card.built` | Built {0} of {1} | Built 1 of 3 |
| `mission.card.collected` | {0} of {1} credits | 600 of 1500 credits |
| `mission.card.rescued` | Rescued {0} of {1} | Rescued 2 of 4 |
| `mission.card.delivered` | Delivered {0} of {1} | Delivered 1 of 2 |
| `mission.card.points` | Points {0} of {1} | Points 2 of 3 |
| `mission.card.charges` | Charges {0} of {1} | Charges 1 of 2 |
| `mission.card.claimed` | Claimed {0} of {1} | Claimed 0 of 1 |
| `mission.card.unseen` | Unseen | |
| `mission.card.seen` | Seen | |
| `mission.card.signed` | {0}: {1} | Commander Ada Ferrow: <message> |

Timers read "m:ss" of what is left (no words).
