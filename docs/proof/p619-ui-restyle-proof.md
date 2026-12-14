# P619: UI restyle proof (battle HUD)

Plan row P619 of `docs/plans/2026-11-24-treadline-restyle.md`, ADR 0049 section 9. It proves the
battle HUD in the Treadline look headless: P609 and P609b (the corners, the strike button's foot, the
group keys, the economy card), P610 (the command bar), P611 (the build drawer), P612 (the guide card)
and P618 (the pill's clock and unit count), on main ceee9844d. The menus' proof is P671's (menu look
v2). Michael's phone check is P620.

**Read this first: green is not the same as covered.** Three cases fail today and are kept out of the
gates named below until their fix rows land (the lead, 2026-12-14). They are not a known-failures
list: each row puts its profiles into the gate when it merges. They are listed under
"Out of the gates".

## How it was measured

- **The size scan:** `tests/ui/test_hud_restyle_proof.gd`, new. It walks the HUD walk of
  `tests/ui/support/hud_walk.gd` on device profiles and turns each one to its twin in every state:
  - the battle walk: battle, the build drawer (Infantry tab), placement, the drawer again, the
    command bar (Stop, then Deselect), the pinned full map, pause, and resume;
  - the strike aim walk: the aim, a group tap, Deselect, and a group tap after Deselect;
  - the economy card, opened from a tap on the credits.

  In every state, turned or not, it checks three things:
  - every part that shows is inside the safe rect and overlaps no other part;
  - every visible control that takes a touch is at least 48 dp on its short side;
  - what the walk itself checks: no ad node, the state kept across a turn, and the pill keeping its
    rect when the drawer opens (P120e).

  `HudWalk.open` gained an optional device profile and its twin. With none, nothing changes for
  `test_hud_walk`.
- **The six window sizes** of ADR 0015 (1280 x 720, 2400 x 1080, 2048 x 1536 and their transposes,
  on the engine's own metrics): `test_hud_walk`, which already gates them. It is unchanged and green.
- **The guide card:** the coach-mark sweep (`test_coach_mark_keeps_off_controls`, every lesson, every
  beat, its lead-in states) gates the six sizes and `web_phone_small` / `web_phone_portrait`. For this
  proof it also ran once at the four smallest-phone profiles, reported below and not gated.
- **The view-only check:** `tests/ui/tutorial/test_guide_view_only.gd` and `tests/ui/test_hud_view_only.gd`.

The profiles (`tests/support/ui_profiles.gd`), as pairs that turn into each other:

| Pair | Sideways | Upright |
| --- | --- | --- |
| `smallest` | 640 x 360 dp (Android 480 dpi, 1920 x 1080) | 360 x 640 dp |
| `smallest_cut` | the same with a 32 dp side cutout: 576 x 360 dp safe | top cutout: 360 x 608 dp safe |
| `android_6in` | about 914 x 411 dp | its transpose |
| `web_phone_small` / `web_phone_portrait` | a phone browser, 2400 x 912 at 3.0 | 360 dp wide |
| `web_tablet` | 2048 x 1536 at 2.0 | its transpose |
| `desktop` | 1280 x 720 at 1.0 | its transpose |
| `notch_design` | the 6-inch phone with the design's insets | the same upright |
| `review_phone` | a 915 x 412 browser viewport at a device pixel ratio of 2 | its transpose |

## Results

### Touch targets (48 dp)
**Pass everywhere:** every walk, every state, every profile, both ways. No control that takes a touch
is under 48 dp on its short side.

### Safe area and overlaps
"ok" = the part showed in that walk and passed. "-" = it does not show in that walk (the ghost's
check mark and X only in placement, the aim's only in the aim, the full map only pinned, the economy
card only in its own step). "out" = the pair is out of that walk's gate (see below).

| Part | Battle walk | Aim walk | Economy card |
| --- | --- | --- | --- |
| Pill (`EconomyPill`) | ok at 4 pairs, out at 4 | ok at all 8 pairs | ok at all 8 |
| Radar scope | ok, out at 4 | ok | ok |
| BUILD and its Ready chip | ok, out at 4 | ok (chip -) | ok (chip -) |
| Command bar | ok, out at 4 | ok sideways (upright: none in the aim) | - |
| Group column | ok, out at 4 | ok | ok |
| Full map (pinned) | ok, out at 4 | - | - |
| Strike button and its banner | ok, out at 4 | ok | ok |
| Strike check mark and X | - | ok sideways (upright: the aim ends on the turn) | - |
| Placement check mark and X | ok, out at 4 | - | - |
| Build drawer | ok, out at 4 | - | - |
| Pause menu (its buttons) | ok, out at 4 | - | - |
| Economy card | - | - | ok at all 8, both ways |

Each pair's line is in the suite's output ("P619 SCAN ..."). The battle walk gates all 8 pairs. P619 left out
`smallest_cut`, `android_6in`, `notch_design` and `review_phone`; P618b put the three 915 dp
phones back (case 2) and P619a `smallest_cut` (case 1). A pair is walked from its sideways profile and
turned in every state, so an out pair is out both ways. The aim walk and the economy card gate all
8 pairs.

### Out of the gates at first (three cases, three fix rows)

1. **The full map overlaps the pill at `smallest_cut` sideways** (576 x 360 dp safe). Fixed by row
   **P619a**.
   - The pill is 294 dp (no clock or count there). The open map is 240 dp wide and stands in the
     top row, left of the scope, at 276 to 516 dp. The pill ends at 338 dp.
   - Pinned or not: the old fold for "no room beside the pill" ran only in a strike aim.
   - P619a (Michael, 2026-12-14, "B mens kortet er åbent"): while the map is open there, the pill
     narrows to 224 dp and ends a gap short of it. The power numbers step out, the pill keeps its
     corner and height, and they come back when the map folds. Shots: `claude/p619a-shots`.
   - The same scan on the tree just before the restyle (96c40482e^) does not show this overlap, so
     it arrived with or after the restyle. A wider pill is the likely cause.
   - Shot: `hud-smallest_cut-full-map-pinned.png` on `claude/p619-shots`.
2. **The pill narrows when the drawer opens sideways at about 915 dp wide** (`android_6in`,
   `notch_design`, `review_phone`). Fixed by row **P618b**.
   - With the readings the pill is 453 dp. Beside the open side panel P618 keeps the guide tab's
     square and the panel's handle free: 548 − 8 − 48 − 64 = 428 dp < 453. So the clock and count
     step out and the pill narrows to 293 dp. Its corner and height stay.
   - The walk's P120e check ("the pill keeps its rect") fails.
   - P618 had said they "still fit on every tested size". That held for the six window sizes on the
     engine's metrics (`test_hud_walk`, `test_build_drawer_triggers`), but not on these profiles.
   - P618b (Michael, 2026-12-14: the pill may narrow while the drawer is open): the pill keeps its
     corner (position and height), and the readings step out while the drawer needs the row and
     come back on close. The walk's P120e check now compares position and height, and the three
     profiles are back in the battle walk's gate.
3. **The guide card at the 640 x 360 dp phone.** Out of the sweep's gate at first; fix rows
   **P619b** (sideways) and **P619c** (upright); in the gate since P619b. The sweep at the four
   smallest profiles (counts are
   beat states: a beat, its unfold and whether something is selected):

   | Profile | Prompt scrolls | Card outside its dock | Card or tab covers a HUD part |
   | --- | --- | --- | --- |
   | `smallest`, sideways | 27 | 1 (strikes/own) | none |
   | `smallest_portrait` | 1 (basics/low-power, drawer open) | none | basics/resume (pause open): the card covers the enemy sweep's badge and its warning line, the tab covers the badge |
   | `smallest_cut`, sideways | 51 | 3 (air/airfield, basics/welcome, strikes/own) | basics/resume (pause open): the card and the tab cover the sweep's warning line |
   | `smallest_cut_portrait` | 4 (basics/drawer twice, basics/low-power, basics/power; all with the drawer open) | 1 (basics/low-power, drawer open; there it also covers the drawer) | basics/resume (pause open): the card covers BUILD, the sweep's badge and its line, the tab covers BUILD and the badge |

   - Sideways the dock is 151 dp high. The prompt scrolls in nearly every beat of Basics and of the
     Strikes lesson, and in most of Air and Support at `smallest_cut`.
   - At the six sizes and the two web phones the sweep is green, as before.
   - P619c: every "covers" line in the last column was the sweep's false positive. The beat
     basics/resume shows its card over the pause menu, which fades the whole HUD out (P124b), and
     the sweep still counted the faded parts. The sweep now counts a HUD part only while the
     player can see it: visible in the tree and its alpha above 0 (a slot the dock reserves
     counts while it is not faded, shown or not). With that rule the four profiles give no
     "covers" line under the pause menu; what is left (the scroll, the card outside its dock and
     basics/low-power over the drawer, all with the drawer open or sideways) is P619b's.
   - P619b (Michael, 2026-12-14, "guide-kort 60 % og rulning ok"; ADR 0048 note):
     - Below 400 dp of safe height the card may take 60 % of it.
     - The prompt may scroll there.
     - The card never stands outside its dock, and folds to its tab where the dock would leave the
       prompt not one line.
     - The four profiles are now in the sweep's gate: no card outside its dock and no covered
       part, the drawer's close handle included. Their scrolls and folds are counted:

     | Profile | P619 at 45 %: scrolls | 45 % with the fold: scrolls / folds | 60 % (P619b): scrolls / folds |
     | --- | --- | --- | --- |
     | `smallest`, sideways | 27 | 14 / 13 | 11 / 1 |
     | `smallest_portrait` | 1 | 1 / 0 | 1 / 0 |
     | `smallest_cut`, sideways | 51 | 28 / 33 | 47 / 3 |
     | `smallest_cut_portrait` | 4 | 3 / 1 | 3 / 1 |

     - A fold is a state where the dock would leave the prompt not one line, so the card folds to
       its tab. At 45 % many states fold; at 60 % nearly all open and scroll instead.

     At `smallest_cut` sideways the dock is only about 204 dp wide (the reserved map slot and the
     sweep's warning line), so the card stays in its narrow form. A wider dock there needs a rule
     change (the width options W1-W3 sent to Michael), not a taller one.

## The view-only check

ADR 0049 section 9: "the tutorial bot's Basics under the new theme gives the same command log and
state hash". **Pass.**

- `test_guide_view_only` plays Basics with the TutorialBot in three runs: the guide on, on again,
  and on with Reduced effects. They end in the same command log, ticks and state hash, and match the
  pinned goldens:
  - sideways (2400 x 1080): 1194 ticks, 175 command words, hash 217284359390557872;
  - upright (1080 x 2400): 1195 ticks, 175 command words, hash 7113951827258090296.
- No restyle row touched those goldens. The file's history moves only with sim rows (rows 125, 132,
  136, 145; P812; P825; P859; and earlier layout re-pins). None of P604, P605, P607, P609, P609b,
  P610, P611, P612 or P618 re-pinned it, so the new theme reaches nothing in the sim.
- `test_hud_view_only` (HUD actions end in the hash of the run without them) is green.

## Screenshots for P620

On the branch `claude/p619-shots` (not for merging, 81 PNGs quantized to 256 colours), with an
index in its README:

- `hud-review_phone-*`: the reviewer's phone at 2x (1830 x 824 sideways, 824 x 1830 for each
  `*-turned` shot), every walk state and the economy card.
- `hud-smallest-*` and `hud-smallest_cut-*`: the 640 x 360 dp phone, the same states. Case 1 is in
  `hud-smallest_cut-full-map-pinned.png`.
- `guide-*`: the guide card on the 6-inch phone (2400 x 1080 and 1080 x 2400): Basics attack,
  Basics groups on low power, and Support mine (the card see-through over a target).

Taken with `tools/capture/hud_shots.tscn` (new, never exported, `tools/capture/*`) and
`tools/capture/guide_shots.tscn`:

```
xvfb-run -a godot --rendering-driver opengl3 --path . res://tools/capture/hud_shots.tscn -- --out=<dir>
```

## Not headless (P620)

Whether it looks like Michael's file and reads well on the phone, the HUD's draw calls on the perf
card (ADR 0049 section 9: at most 4 over before), skirmish and Basics in both orientations, with
Reduced effects on and off: Michael's phone check, P620.
