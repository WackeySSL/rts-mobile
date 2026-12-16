# Plan: menus that fit one screen (no scrolling, levels and pages)

Date: 2026-12-07. Author: architect. Branch `claude/no-scroll-menus-plan`, base `origin/main` at
a43cccd6e.

Michael's request of 2026-12-07:

> "når telefonen ligger ned kan man ikke se menuen, vi skal have lavet alle menuer så man kan se alt
> på én skærm, scrolling skal vi væk fra. brugeren kan ikke se om en skærm kan scrolle, så mindre
> menuer og evt i flere niveauer."

In short:
- With the phone sideways, the menu cannot be seen.
- Every menu shows everything on one screen. No scrolling: a player cannot tell that a screen
  scrolls.
- Menus get smaller, and are split into levels where needed.

His screenshot was the web preview's main menu, in landscape, in an Android browser tab. The
viewport was about 2000x660 px, so about 762x251 dp. Only the title, the tagline, the rank line, the
art and the test banner showed; every menu item was below the fold. §1 reproduces that headless.

Decisions this plan needs: a new ADR 0066, proposed in row NS1 (see "ADRs this changes"). The open
choices at the end are answered below.

## Michael's answers (2026-12-07)

Michael answered "ja til alle" on 2026-12-07: every recommendation, plus the licence exception (5b).
1. **The tree**: CONTINUE / PLAY (Missions, Skirmish, Tutorial) / MORE (Rank, How to play,
   Settings, Credits & licences), as two panes sideways.
2. **The main menu's banner air** goes from 48 to 16 dp, the admob-policy floor. NS10 checks it for
   accidental clicks on a real phone.
3. **Long text is paged** with `‹ n / N ›`. **The one named exception (5b): the licence texts only
   may scroll, with a visible scrollbar.** No other menu scrolls. The guard allows only this scroll
   and pins that its bar shows (§3).
4. **Settings tabs**: SOUND, VOICES, GAME, ACCOUNT.
5. **Skirmish**: SIDE, MAP and LEVEL steppers, with START in the footer.
6. **Pause upright**: [Restart | Surrender | Exit] in one row; the banner shows only where it fits.
7. **The web preview**: fullscreen on the first tap plus the FULL SCREEN chip. The scroll fallback
   shows only in a browser tab before that tap, never in the app. iPhone gets the "Add to Home
   Screen" hint.
8. **Tutorial under PLAY**; the tagline and the rank line stay sideways; mission rows are 56 dp, with
   the chapter hook moved to the briefing.

## Goal

1. At the smallest supported phone, every player-facing menu screen shows all of its content and
   controls with no scrolling, in both orientations. That phone is 640x360 dp sideways and 360x640
   dp upright, with its safe areas, and with the menu banner where one shows.
2. Long lists become levels (a short list of choices, each opening a smaller screen) or pages.
   Long text becomes pages with a visible page counter. A player always sees how much there is.
3. One project test guards this, so a new screen or a longer list cannot bring scrolling back.
4. The web preview stops being stuck at about 250 dp in landscape.

The design target is the APK, fullscreen, 360 dp tall on the smallest phone. A browser tab is not the
target (§5).

Fit with the roadmap: this is Phase 5 polish ("Every menu screen ... works in portrait and
landscape" is ticked; this adds "fits one screen"). It folds in the parked Skirmish redo
(`docs/plans/2026-11-26-menu-look-v2.md`, "Parked (Michael, 2026-11-28)"). The map generator's
options (size, "New map", the map code) stay with P698; this plan only shows that they fit.
Out of scope: the battle HUD's own scrolls. These are the build drawer's card grid (ADR 0025), the
command bar's orders (touch-ui-rules) and the tutorial guide card's prompt (ADR 0048 §3). They are
not menus, and the rule's wording says "menus" so it does not contradict them.

## 1. Audit (measured)

### How it was measured

A throwaway gdUnit4 suite (not committed) opened the real screens headless, the way
`tests/ui/menu/test_menu_six_sizes.gd` does. It instantiated `scenes/menu/menu.tscn`, pushed the
screen on its `MenuStack` with the picture under it, and injected the same fakes. The pause menu and
the result screen were opened in the real battle scene through `tests/ui/support/match_rig.gd`. The
mission cases used `tests/sim/mission/mission_rig.gd`'s c1m1. Run:
`bash scripts/run-tests.sh -a res://tests/ui/menu/test_zz_scroll_audit.gd` and
`-a res://tests/ui/test_zz_modal_audit.gd`; both suites were deleted afterwards.

Profiles (`UiScale.set_override` plus the window size, as `tests/support/ui_profiles.gd` does):

| Name | Window px | dpi (Android) | dp | Safe rect (dp) |
|---|---|---|---|---|
| L | 1920x1080 | 480 | 640x360 | 640x360 |
| L-cut | 1920x1080 | 480 | 640x360 | 576x360 (a 32 dp camera cutout; `SafeAreaMargin` takes the larger inset on both sides) |
| L-notch | 1920x1080 | 480 | 640x360 | 522x339 (`notch_design`'s insets: 59 dp sides, 21 bottom) |
| P | 1080x1920 | 480 | 360x640 | 360x640 |
| P-cut | 1080x1920 | 480 | 360x640 | 360x608 (32 dp top) |
| P-notch | 1080x1920 | 480 | 360x640 | 360x547 (59 top, 34 bottom) |
| web tab | 2000x660, Web, DPR 2.625 | - | 762x251 | 762x251 (Michael's screenshot) |

"Content" is the scroll child's `get_combined_minimum_size().y`. "View" is the `ScrollContainer`'s
height: `MenuScreen.scroll`, or the `ModalFrame` scroll for the pause menu and the result screen.
"Over" is content minus view, in dp (negative: it fits). In every case with a positive "over", the
scroll bar had a range (`max_value > page`), so the ScrollContainer can scroll; no inner
ScrollContainer overflowed. "Cut" counts buttons and sliders whose rect ends below the fold at scroll
0. Every screen that has a footer bar (the back link, P672a) has one 49 dp tall. The main menu's
banner band is 116 dp: the 50 dp fake banner, an 18 dp "Advertisement" caption and the start page's
48 dp of air.

### Results

| Screen (state) | L 640x360: content/view, over | L-cut / L-notch over | P 360x640: content/view, over | P-cut / P-notch over | Scrolls | Cut off (L / P) |
|---|---|---|---|---|---|---|
| Main menu, 7 items (Continue, Missions shown), no banner | 429/311, **+118** (2 columns) | +321 (1 column) / +363 | 632/591, **+41** | +73 / +134 | yes | Rank, How to play, Settings / none (the version line is cut) |
| Main menu with the banner | 429/196, **+234** | +436 / +478 | 632/476, **+156** | +188 / +250 | yes | all 7 items / How to play, Settings |
| Main menu in Michael's web tab (762x251) | 424/202, **+221**; with the banner 424/87, **+337** | - | - | - | yes | without the banner only CONTINUE and MISSIONS start above the fold; with it, no item does |
| Skirmish (map select) | 810/311, **+499** | +524 / +643 | 1310/591, **+719** | +751 / +812 | yes | 10, START BATTLE and +500 CREDITS among them / 8, START among them |
| Missions (chapter tab, 6 rows) | 848/311, **+538** | +538 / +600 | 848/591, **+258** | +290 / +350 | yes | all 6 rows / 3 rows |
| Mission briefing (c1m1) | 494/295, **+200** | +220 / +262 | 782/575, **+208** | +227 / +270 | yes | none (START is in the footer); the objectives are below the fold |
| Rank (new career) | 2086/311, **+1776** | +1776 / +2362 | 2086/591, **+1496** | +1528 / +1588 | yes | no buttons; trophies and record below the fold |
| Settings (release build) | 835/311, **+524** | +524 / +566 | 835/591, **+244** | +276 / +337 | yes | 9, Remove ads and Restore among them / 4 |
| Settings (debug, with Developer) | 896/311, **+585** | +585 / +627 | 896/591, **+305** | +337 / +398 | yes | 10 / 5 |
| Battle music picker (12 tracks) | 799/311, **+488** | +488 / +530 | 799/591, **+208** | +240 / +301 | yes | 16 / 8 |
| Tutorial (lesson list) | 370/311, **+60** | +60 / +140 | 370/591, -220 | -188 / -128 | L yes, P no | 1 lesson / none |
| Tutorial next (after Basics) | 266/311, -46 | -46 / -4 | 266/591, -326 | -294 / -232 | no | none |
| How to play, section list (21) | 1336/311, **+1025** | +1025 / +1067 | 1336/591, **+745** | +777 / +838 | yes | 17 / 13 |
| How to play, a section | all 21 overflow: 336 to 5783 vs 311; worst Menus **+5472** | worst +6228 (notch) | 19 of 21 overflow (Factions 557 and The intro 336 fit); worst Menus **+5192** | worst +5285 | yes | - |
| Licences list (30 entries, credits included) | 1885/311, **+1574** | +1574 / +1616 | 1885/591, **+1294** | +1326 / +1387 | yes | 26 / 22 |
| A licence or credits text | 28 of 30 overflow (Voices and AI music fit); worst Godot copyright 14699/311, **+14388** | - | 27 of 30 overflow (WOL fits too); worst **+14108** | - | yes | - |
| Pause menu, skirmish (modal; view = safe height less 24) | 388/336, **+52** | - / +94 | 611/616, -5: **fits, but the 84 dp banner never fits** | - / +113 | L yes, P no | - |
| Pause menu, mission (c1m1 checklist) | 388/336, **+52** | - / +94 | 707/616, **+91** | - / +209 | yes | - |
| Result, skirmish (XP bar, no offer, no unlock card) | 314/336, -22 | - / +20 | 469/616, -147 | - / -29 | L-notch only | - |
| Result, mission won (2 stars, NEXT MISSION) | 314/336, -22 | - / +26 | 620/616, **+4** | - / +122 | P, P-notch, L-notch | - |

Where the content is narrower than the screen, it is the same height in both orientations (How to
play, Licences, Rank, Missions). The column is the short side's width (ADR 0043 §3, "one column on
the short side"), so a landscape screen keeps 336 dp of width and loses 280 dp of height.

### Not measured, and why

- **Restore screen** (Continue's progress bar and Cancel). Its `_ready` starts the real
  `MenuFlow.continue_match()` and it has no injectable flow. Row NS4 adds that seam. It holds three
  controls, so it will fit.
- **Confirm dialogs and the quit question** (`ConfirmDialog`, `MenuStack`). These are one question
  and two 64 dp buttons. Not run; the guard runs them.
- **FakeConsentForm**. It is a developer-only stand-in for Google's UMP form, but it is what
  Michael sees on the web preview. It is a `CanvasLayer` with no scroll, so overflow would clip.
  Not run; the guard runs it. The real UMP form and the privacy options form are Google's and out
  of reach.
- **Settings and How to play opened from the pause menu**. These are the same classes as the menu's.
  Settings in a battle has no purchase slot (98 dp less): still about +414 dp at L.
- **The result screen with the Double XP offer shown and the unlock card** (a real rank-up across a
  `ProgressionDef` unlock). The fakes did not cross an unlock and the offer's ad was not ready. Both
  add rows, so the result's worst case is the guard's case "mission won + rank-up + offer".
- **The tutorial guide card** (battle HUD, ADR 0048 §3): its prompt may drag-scroll inside the dock.
  This is not a menu and was not measured (see "Out of scope").
- **The deploy card** (loading): text only, no control, nothing to cut off.

## 2. Proposal per screen

### Budget rules (from the measured parts)

Measured on the real theme at L: footer bar 49 dp, the scroll's gaps 12 dp top and bottom, a screen
title (`CapsTitle`) 31 dp plus a 12 dp gap, a menu row 48 dp, the column gap 12 dp. The main menu's
parts: TREADLINE 57, tagline 19 a line, the sides row 32, version line 18, banner band 116 (50 + 18 +
48 of air).

- **Landscape height for content** (incl. the title): 360 - 49 - 24 = **287 dp**. A single column
  holds `43 + 48n + 12(n-1) <= 287`, so **at most 4 rows**. Two columns where the room holds two
  264 dp items and a gap, so 540 dp. At L-cut the room is 552 dp, so 2 columns of 4 rows, 8 items.
- **Portrait height for content**: 608 (P-cut) - 49 - 24 = **535 dp**, so **at most 8 rows** of 48
  dp. Width 360 - 24 = **336 dp**: one column.
- **A level shows at most 4 rows in one column, or 8 items in two columns where the measured width
  allows.** Anything longer becomes a level, tabs, or pages. Never the orientation: the column count
  comes from the measured width (as `MainMenu.TWO_COLUMNS_DP` does today).
- **Sideways uses the width.** The single "short-side column" of ADR 0043 §3 gives way to panes: a
  header pane and an action pane side by side, wherever the measured width holds both.
- **Pager**: `‹  n / N  ›` in the footer bar, right of the back link. That is three 48 dp targets, 144
  dp, and it fits beside the back link at 336 dp. Pages are cut from the measured room, never from a
  fixed count, so a tablet shows more per page and the same screen still never scrolls.
- **Tabs**: one 48 dp row; a tab shows its word where the measured row fits all of them, else
  icons (the build drawer's rule, touch-ui-rules). A tab's content must fit, or the tab is split.
- **Banner**: only the main menu hosts it, as today (`AdBannerSlot`; map select and Settings may,
  by policy, but none does). Its air drops from 48 dp to **16 dp**, the admob-policy floor (open
  choice 3), so the band is 84 dp. It stays at least 16 dp from every button. Sub-levels host no
  banner.
- **Safe areas**: every budget above uses the safe rect. The guard runs the cutout and notch
  profiles. Touch targets stay at least 48 dp. No code compares width and height (ADR 0015 §2).
- **Below the floor** (a safe rect shorter than 360 dp sideways or narrower than 360 dp upright,
  such as a browser tab), the screen falls back to its scroll, with a visible cue: a fade at the
  cut edge and a "more" chevron (open choice 9). The guard never runs below the floor.

### The level tree

```
Main menu                     (header pane | up to 3 items; the profile line in the footer -> Rank)
|- CONTINUE                   only while a resume file exists (ADR 0042 §6)
|- PLAY
|  |- MISSIONS     -> Missions (a chapter per tab, one page each) -> Briefing (tabs: MAP & GOALS | BRIEFING)
|  |- SKIRMISH     -> Skirmish (one screen: SIDE, MAP, LEVEL steppers, preview, START in the footer)
|  `- TUTORIAL     -> Tutorial lessons (two columns sideways)
`- MORE
   |- RANK         -> Rank (tabs: RANK | TROPHIES | RECORD)
   |- HOW TO PLAY  -> 4 groups -> up to 6 sections -> pages
   |- SETTINGS     -> tabs: SOUND | VOICES | GAME | ACCOUNT   (SOUND: Battle music -> paged picker)
   `- CREDITS & LICENCES -> CREDITS | LICENCES (paged list) -> licence text (scrolls, visible bar: 5b)
```

Each level is a `MenuScreen` with a footer back link, as today. Back (the Android button and the
link) goes up one level. The pause menu keeps its own entries, How to play and Settings, which open
the same screens as in the menu.

### Main menu

- Items: CONTINUE (conditional), PLAY, MORE. That is 2 or 3 rows. The numbers, words and arrows of
  ADR 0052 §3 stay; the first shown is amber. The footer profile line ("COMMANDER · RANK 1 · 0 / 100
  XP", tap: Rank) stays. The version line stays.
- Sideways: two panes. Left: TREADLINE, the tagline, the sides row, the version line. Right: the
  items. Upright: one column, as today.
- Budget, L-cut (576x360), with the banner at 16 dp of air: 360 - 84 (band) - 49 (footer) - 24 =
  **203 dp**. Left pane 57 + 38 (the tagline on 2 lines) + 32 + 18 + 3 x 12 = **181**: fits. Right
  pane 3 x 48 + 2 x 12 = **168**: fits. Widths 260 + 12 + 280 = 552: fits.
- With today's 48 dp of air: 203 - 32 = 171. The items fit (168); the left pane fits only with the
  tagline on one line (162) or hidden in landscape (open choices 3 and 4).
- Budget, P-cut (360x608): 608 - 84 - 49 - 24 = **451**. Column 57 + 38 + 32 + 168 + 18 + 4 x 12 =
  **361**: fits, with 90 dp to spare (419 with 48 dp of air: fits).
- A fourth main-menu item (for example MISSIONS and SKIRMISH both at the top) does not fit sideways
  with the banner: 4 rows are 228 dp > 203.

### Play level (PLAY)

- Items: MISSIONS ("2 / 12 done"), SKIRMISH ("You against the computer"), TUTORIAL ("4 lessons").
  Each row is 64 dp: the word on top and one muted hint line, so each item says what it is. This
  answers the Skirmish note ("unclear what to tap") at the entry already. MISSIONS shows only while
  a chapter has a mission, as today.
- Budget L: 43 + 3 x 64 + 2 x 12 = **259 <= 287**. P: the same 259 <= 535.

### More level (MORE)

- Items: RANK, HOW TO PLAY, SETTINGS, CREDITS & LICENCES.
- Budget L, one column: 43 + 4 x 48 + 3 x 12 = **271 <= 287** (16 dp to spare); two columns at
  L-cut: 43 + 2 x 48 + 12 = 151. P: 271 <= 535.

### Skirmish (map select; the parked redo folded in)

The parked note said it is unclear what to tap. Three numbered steps with whole card lists and a
START at the foot are replaced by one screen of choices, each with visible arrows, and one amber
START that is always in view:
- **Steppers**, each one 48 dp row: `‹  IRONWARD  ›`, `‹  KESTREL FLATS  ›`, `‹  NORMAL  ›`, with
  the step's word (SIDE, MAP, LEVEL) as its label. The arrows cycle through the open options. A tap
  on the value opens a picker level: one page of option cards, the locked ones dimmed with a lock and
  "RANK n" (ADR 0045), so the lock is always explained.
- **The preview** (P666b, PR #727) moves: left pane sideways, top upright. Above it the screen title;
  under it the one-line summary and, later, P698's map code. P698's "New map" is a 48 dp button on
  the preview's corner.
- **START BATTLE** stands in the footer bar beside the back link and fills the rest of the bar, the
  look Michael approved for the briefing (2026-12-01). The +500 offer (`OfferSlot`, P433) sits under
  the steppers.
- Budget, L-cut (552x287): left pane 43 + 12 + preview up to **232** tall (220 wide). Right pane: 3
  x 48 + 2 x 12 = 168, + 12 + offer 48 = **228 <= 287**. With P698's SIZE stepper at 8 dp gaps:
  4 x 48 + 3 x 8 + 12 + 48 = **276 <= 287**.
- Budget, P-cut (336x535): 43 + preview 168 + 12 + 168 + 12 + 48 = **451 <= 535**. With SIZE:
  517.
- The look is Michael's call at the look gate (NS5). A three-step wizard is the alternative (open
  choice 7).

### Missions and the briefing

- **Missions**: the screen title and the two chapter tabs share one 48 dp row sideways (title about
  130 dp, tabs 2 x 200). Upright they are two rows. Each tab is "IRONWARD 2/6" with the side's mark.
  The open tab is marked by fill, pressed state and word, never by colour alone (as now). The chapter
  title is one 24 dp line. The chapter's hook moves to the BRIEFING tab of its missions.
  - Mission rows are **56 dp** instead of 64 (a dated note to ADR 0056 §14; open choice 8). They
    are two columns sideways and one column upright. A chapter that grows past what fits pages with
    the footer pager (`PagedList`).
  - Budget L-cut: 48 + 12 + 24 + 8 + 3 x 56 + 2 x 8 (2 columns x 3 rows) = **276 <= 287**.
  - Budget P-cut: 43 + 48 + 12 + 24 + 8 + 6 x 56 + 5 x 8 = **511 <= 535**.
  - With 64 dp rows: L-cut 300 (does not fit), P 559 (does not fit).
- **Briefing**: two tabs, MAP & GOALS (the map with its badges, the title, the hook line and the
  objectives) and BRIEFING (the sides, the commander and the briefing text, best stars and time).
  START stays in the footer on both tabs, unchanged.
  - Budget L, MAP & GOALS: tabs 60. The map square is up to 227 left. Right: title 31 + 12 + hook 41
    + 12 + up to 5 objective lines of 24 = 216. Total **287 <= 287**: it fits exactly. The guard
    proves it; the map shrinks first.
  - Budget P: 60 + 43 + 53 + map 200 + 12 + 120 = **488 <= 535**.
  - A briefing text longer than its tab pages (`PagedText`).

### Rank

- Tabs: RANK (insignia, title, XP bar, "x / y XP", NEXT UNLOCK), TROPHIES (the 19 trophies as a paged
  grid, cells from the measured width), RECORD (the stat lines and the wins grid; side by side where
  the width holds both, else pages).
- Budget L: title 43 + tabs 60 + the RANK block (40 + 12 + 20 + 19 + 20 + 4 x 12 = 159) = **262 <=
  287**. TROPHIES and RECORD are paged by measured room.

### Settings (and its tabs)

Today Settings has 13 rows (14 in debug). Proposed tabs, at most 3 rows each:

| Tab | Rows |
|---|---|
| SOUND | Sound (effects), Music, Battle music › |
| VOICES | Unit voices, Commander lines, Commander voice ON/OFF |
| GAME | [Vibration \| Reduced effects] as one row of two toggle chips, Replay tutorial, Developer (debug and `dev_menu` builds) |
| ACCOUNT | Remove ads, Restore purchases, Privacy options (only when UMP requires it). Hidden in a battle (no purchase slot and no privacy row there, Michael 2026-11-17), and hidden when the store is known unavailable and privacy is not required |

- How to play and Licences leave Settings: they are in MORE, and the pause menu has its own How to
  play. Replay tutorial stays in GAME.
- Budget L: 43 + tabs 48 + 12 + 3 x 48 + 2 x 12 = **271 <= 287**. P: 271.
- Tabs row upright: 4 tabs of about 78 dp + 3 x 4 = 324 <= 336. Where the words do not fit (a
  translation), icons, by the drawer's rule. If a tab ever needs a fourth row, the tab is split,
  never scrolled.
- The Remove ads rows keep their P445 rule (reserved height while the store answers), now inside
  ACCOUNT.
- **Battle music picker**: a paged list. Each row is the title, ▶ (48) and ON/OFF (64). Two columns
  sideways where the room holds 540 dp, 8 rows a page upright. 12 tracks: **2 pages** at L, L-cut
  and P; 3 pages at L-notch (one column). The "last ON track" note goes to the footer's hint.

### How to play

- **Groups** (one new level), 4 items, so no list ever passes a page:
  - CONTROLS: Camera, Turn the phone, Selection, Orders, Groups, Pause (6).
  - BATTLE: Units, Combat, Terrain, Fog, Superweapon, The screen in battle (6).
  - BASE: Buildings, Build menu, Economy (3).
  - MATCH & MENUS: Factions, The computer opponent, Winning, Missions, Menus, The intro (6).
  The group is a field on each `HelpSectionDef` in `data/help/how_to_play.tres`, and the data test
  pins every section to exactly one group.
- **Sections**: up to 6 per group, two columns x 3 rows sideways (43 + 168 = 211 <= 287), one column
  upright (43 + 6 x 48 + 5 x 12 = 391 <= 535).
- **Section text, paged** (`PagedText`): entries flow onto pages by measured height; a heading never
  ends a page; an entry taller than a page continues on the next. Each page shows the section's name
  and `n / N`. Measured page counts (whole entries flowed, at the page body: 244 dp at 616 wide
  sideways, 492 dp at 336 wide upright):

| Section (entries) | Pages L / P | Section (entries) | Pages L / P |
|---|---|---|---|
| Camera (7) | 5 / 4 | Groups (6) | 3 / 2 |
| Turn the phone (4) | 2 / 2 | The screen in battle (5) | 3 / 3 |
| Units (12) | 10 / 8 | Pause (9) | 4 / 4 |
| Buildings (17) | 9 / 7 | Build menu (18) | 11 / 9 |
| Selection (11) | 7 / 5 | Superweapon (16) | 9 / 8 |
| Orders (17) | 12 / 10 | Factions (2) | 1 / 1 |
| Combat (6) | 3 / 2 | The computer opponent (4) | 2 / 1 |
| Terrain (3) | 2 / 1 | Winning (4) | 3 / 2 |
| Economy (4) | 4 / 2 | Menus (17) | 18 / 15 |
| Fog (7) | 4 / 3 | The intro (1) | 1 / 1 |
| | | Missions (16) | 14 / 9 |

  In total **127 pages sideways and 99 upright** for 186 entries. At L-cut the page is 552 wide, so
  there are a few more. Menus, Missions and Orders are long because their entries are long. This
  plan does not shorten texts. The rows that change the menus rewrite the Menus entries, which
  shrinks that section.

### Credits and licences

- The level: CREDITS (Game art and audio, Asset credits (CC BY), Voices, AI music: one page) and
  LICENCES (the other 26 entries: a paged list, 8 a page, so 4 pages in both orientations).
- **The licence texts scroll, with a visible scrollbar** (Michael's exception 5b, 2026-12-07). They
  are legal notices that must ship (ADR 0043 §7), not reading matter: paged, they would be 281 pages
  sideways and 210 upright (Godot copyright alone 50 / 30). The text view is a `ScrollContainer`
  whose vertical bar is always shown (`SCROLL_MODE_SHOW_ALWAYS`), at least 8 dp wide, so the player
  can see that it scrolls. Its title, Back and the footer stay outside the scroll and fit the screen.
  This is the only scroll in any menu.

### Tutorial and the step after Basics

- Tutorial: lesson rows in two columns sideways (the measured width), one upright; a `PagedList`
  as a fallback. Today L is +60 with one column, and two columns remove that.
- Tutorial next already fits (-46 L, -4 L-notch): no change. It joins the guard.

### Pause menu (with its foot banner)

- Buttons drop from the modal's 64 dp to **48 dp** (Resume stays 56). Then: Resume; [How to play |
  Settings]; [Restart | Surrender | Exit]; the toggle chips (Vibration, Sound, Music). Developer (in
  debug builds) joins the chips' row. Surrender and Exit still ask first.
- Sideways: the card is left and the buttons right. The buttons take 56 + 3 x 48 + 3 x 8 = **224 <=
  336** (L) and <= 315 (L-notch). No banner sideways (ADR 0039 §6, unchanged).
- Upright: PAUSED 31 + card about 200 + 12 + 224 = **467**. With the banner (84): 551, which fits at
  P (616) and at P-cut (584).
- A mission's checklist adds about 96 dp (measured +96 on c1m1), so 563 fits at P-cut, but there is
  no room for the banner. The band's own check already hides it there.
- The policy wording changes from "none while the menu scrolls" to "none where it does not fit"
  (admob-policy, ADR 0039 §6 note). Today the banner never shows on the 360x640 phone: the pause
  menu fits by 5 dp and leaves no room for the band.
- "SURRENDER" must fit in 104 dp (336 / 3). touch-ux-dev measures it at the profile's rounded font px
  (`roundi(14 * px_per_dp)`), not the nominal 14 sp. Else that row shows two buttons and
  Exit moves beside Settings.

### Result and unlock screens

- Buttons 48 dp in one row at the bottom: BACK | PLAY AGAIN for a skirmish, MISSIONS | RETRY | NEXT
  MISSION › for a mission. On a rank-up the unlock card (P670) takes the XP bar's line. There is one
  offer (Double XP or Retry +500), as today.
- Budget L (552x336): left 104 (emblem and word) + 20 (time) + 44 (XP or unlock) + 48 (offer) + 3 x
  8 = 240; right, objectives up to 6 x 24 + stars 32 + counts 24 = 200; + 12 + 48 buttons = **300 <=
  336**.
- Budget P-cut (336x584): 104 + 20 + 44 + 48 + 200 + 48 + 6 x 12 = **536 <= 584**.
- The guard's worst case: a mission won with a rank-up, the offer shown and NEXT MISSION.

### Dialogs, consent stand-in, Restore

These fit already. The guard holds them: `ConfirmDialog`, the quit question, `FakeConsentForm` at
both floors, and `RestoreScreen` (after NS4's seam).

## 3. The guard

**Files**
- `tests/ui/menu/test_menu_fits_one_screen.gd`: every `MenuScreen` case, in every state (tabs,
  pages, levels).
- `tests/ui/test_modal_fits_one_screen.gd`: the pause menu (skirmish and mission), the result
  (skirmish, mission won with a rank-up and the offer, mission lost with the Retry offer), the
  confirm dialog and the quit question. It builds the battle scene, so it calls `MenuRig.begin()` and
  `end()` (`tests/project/test_menu_rig_scan.gd`).
- `tests/ui/menu/support/menu_fit_cases.gd`: the case table. Each case has an id, the script path it
  covers and an opener that builds the screen with the fakes (`six_sizes`' injections).

**Profiles** (no literal sizes; `tests/project/test_screen_sizes_scan.gd` keeps that rule):
- New `UiProfiles.smallest_phone()` in `tests/support/ui_profiles.gd`. It holds `smallest`
  (Android, 480 dpi, 1920x1080, 640x360 dp), `smallest_portrait` (1080x1920), and their cutout
  twins `smallest_cut` (32 dp sides, 576x360 safe) and `smallest_cut_portrait` (32 dp top, 360x608).
  It is its own function, as `review_phone()` is, so the suites that walk `all()` stay unchanged.
- Plus `notch_design()`'s pair and every size of `ScreenSizes.ALL` (a tablet may not overflow
  either). Never `web_phone`, `web_phone_small` or the web tab: they are below the floor.

**The banner**: the main menu cases run twice, without a banner and with a consenting fake
`AdService` (`AdServiceHarness.make(true)`, `fake_auto_close = false`, so the 50 dp strip and the
band exist). The pause cases always run with a consenting service. Where a band shows,
`tests/ui/support/ad_band_asserts.gd` lines it up, and every button stands at least 16 dp from the
banner.

**The screen list source** (a new screen cannot escape). Its first test fails, naming the class or
route, when:
1. A global class (`ProjectSettings.get_global_class_list()`) under `res://game/` whose base chain
   reaches `MenuScreen` or `ModalFrame` has no case. The bases themselves are skipped.
2. A route that `MenuRoutesDefaults.register(MenuRoutes.new())` registers has no case. The route
   table is read off a fresh `MenuRoutes`, never a copy.
3. A class listed in `OTHER_SCREENS` (`FakeConsentForm`, `DeployCard`: our full-screen
   `CanvasLayer`s) is missing from the table, or a script under `game/ads/` or `game/ui/menu/` that
   extends `CanvasLayer` is not in `OTHER_SCREENS`.

Exempt, by path prefix, with the reason in the file: `res://scenes/dev/`, `game/ui/dev_menu.gd`,
`game/ui/DevRoutes.gd`, `game/ui/PerfHud.gd`, `game/ui/PerfCard.gd`, `game/ui/touch_probe.gd`,
`res://tools/`. These are developer-only. The battle HUD is not scanned: it is not a `MenuScreen`
or a `ModalFrame`.

**States**: the opener returns the screen. The suite then walks every state it can reach without
knowing the screen:
- it presses each tab of every `MenuTabs` node;
- it presses › on every pager until the last page, at both floor profiles;
- for How to play and Licences, it opens every group, section and entry.
A paged case also asserts that each item appears on exactly one page.

**The one allowed scroll** (Michael's exception 5b): `const ALLOWED_SCROLL: Dictionary[StringName,
StringName] = {&"licence_text": &"5b"}` once NS18 lands, pinned to at most that one entry. For that case, check 1
below is replaced by:
- the text's `ScrollContainer` may scroll vertically, never horizontally;
- its vertical bar is visible (`vertical_scroll_mode == SCROLL_MODE_SHOW_ALWAYS` and the bar is
  shown), at least 8 dp wide;
- everything outside that one `ScrollContainer` (title, Back, footer) fits, as on every other screen.

**How it finds overflow** (after 2 settled frames):
1. Every visible `ScrollContainer` under the screen: `scroll.get_child(0).get_combined_minimum_size()`
   is at most `scroll.size` + 0.5 px in both axes, and neither bar has a range (`max_value <= page +
   0.5`).
2. Every visible `Control` under the screen lies inside `UiScale.safe_rect_base()`, grown by 0.5 px.
   This catches overflow in containers that do not scroll (the pause card, the consent form) and a
   root that grew past the viewport.
3. Every visible `BaseButton` and `Slider` is at least 48 dp both ways.
4. Every visible `Label` with `clip_text` and no overrun behaviour shows its whole text: a word cut
   with no ellipsis is overflow too.

**Allow-list** (ratchet, the `PORTRAIT_PENDING` pattern):
`const STILL_SCROLLS: Dictionary[StringName, StringName]` maps a case id to the row that fixes it.
A listed case must still overflow: once it fits, the test fails with "remove <case> from
STILL_SCROLLS". NS4 lands it with today's failing cases:
- `main`, `main_banner`;
- `skirmish`, `missions`, `briefing`, `rank`;
- `settings`, `settings_dev`, `music_picker`, `tutorial`;
- `how_to_play_list`, `how_to_play_section`, `licences_list`, and `licence_text` until NS18 gives
  it its visible bar (it then moves to `ALLOWED_SCROLL`, never off the guard);
- `pause`, `pause_mission`;
- `result_mission`, `result_worst` (the notch and worst cases).
Each screen row removes its own entries. NS23 pins the list empty.

The existing suites that assert scrolling are changed by the row that removes the scrolling, never
earlier:
- `test_menu_six_sizes.gd`'s `must_scroll` cases and its scroll-through-a-turn checks;
- `test_main_menu.gd`'s "at least one sideways size scrolls";
- `test_menu_touch_scroll.gd` and `test_pause_touch_scroll.gd`, which move to the fallback below
  the floor;
- `test_pause_banner.gd`'s "none while the content scrolls".

## 4. Rows

Owners are touch-ux-dev (screens and frame), art-director (mockups and look) and qa-engineer (guard
and test clean-up). The docs rows are the lead's, with Michael's yes. Every code row:
- attaches screenshots at 640x360 and 360x640 (and the six sizes when the layout changes,
  touch-ui-rules);
- removes its cases from `STILL_SCROLLS`;
- updates its `docs/HOW_TO_PLAY.md` rows and `data/help/how_to_play.tres` in the same PR. An id is
  never changed; a removed row goes to `RETIRED` in `tests/project/test_how_to_play_ids.gd`.

**Look gate**: Michael sees NS5's mockups before any screen row starts. He sees each row's
screenshots of every changed screen, at both floor sizes, before it merges.

| Row | Owner | Depends | What | Tests | HOW_TO_PLAY | Prod. lines |
|---|---|---|---|---|---|---|
| NS1 | lead (docs) | - | ADR 0066 (proposed): menus fit one screen; the level tree; tabs; pages; 16 dp banner air on the main menu; mission rows 56 dp; the floor and its fallback; web fullscreen. ROADMAP Phase 5 box: "Every menu fits one screen at 640x360 and 360x640 dp, no scrolling (Michael, 2026-12-07)". On Michael's answers: accepted, with dated notes in ADR 0015 §5, ADR 0025 §12, ADR 0039 §6, ADR 0043 §3 and §5, ADR 0044 §3, ADR 0052 §3 and ADR 0056 §14. **Done** 2026-12-07: ADR 0066 accepted on #1061 (84fa937ae), the plan with Michael's answers on #1060 (99f11de44) | docs lens | - | 0 |
| NS2 | lead (docs) | NS1 accepted, Michael's yes to the exact text | CLAUDE.md "Mobile UX rules": "Menus never scroll: every menu shows everything on one screen in both orientations at 640x360 dp and 360x640 dp; long lists become levels, tabs or pages. The one exception is the licence texts, which scroll with a visible scrollbar (Michael, 2026-12-07)." **Done** 2026-12-07: Michael said yes to the text as written; CLAUDE.md "Mobile UX rules" carries it word for word (the NS2 docs PR) | docs lens | - | 0 |
| NS3 | touch-ux-dev | NS1 accepted | Skill `touch-ui-rules`: a "Menus" section (the budget rules of §2, the level tree, pager and tabs, the floor, the guard's name). In "Layout in both orientations": the battle HUD's scrolls stay; menus never scroll. Skill `admob-policy`: the pause row reads "none where it does not fit" in place of "none while the menu scrolls"; the start page's air is 16 dp. **Done** 2026-12-07 on #1062 (8837984e4) | docs lens | - | 0 |
| NS4 | qa-engineer | - (lands first) | The guard (§3): both suites, the case table, `UiProfiles.smallest_phone()`, the class, route and CanvasLayer scans, `STILL_SCROLLS` with today's failing cases, `ALLOWED_SCROLL` (empty until NS18 adds `licence_text`, 5b; it never holds more). An injectable `flow` on `RestoreScreen` (its `_ready` calls the real MenuFlow today). Also the four cases §1 could not measure: the restore screen, the confirm dialogs and the quit question, the result with the Double XP offer plus the unlock card, and the banner at the real adaptive height (about 54 dp on a 360 dp tall phone, not the fake's 50). **Done** 2026-12-07: #1063 (ba5ce9009) | the guard itself; a fixture `MenuScreen` subclass with no case makes the scan fail | - | ~10 |
| NS5 | art-director | NS1 | Mockups at 640x360 and 360x640 (Figma, ADR 0052's look): the main menu sideways (two panes) and upright, PLAY, MORE, Skirmish, Settings (one tab), Missions, Briefing (both tabs), Rank (one tab), a How to play page, a licence page with the pager, the pause menu, the result. **Look gate**: Michael picks before NS10 and later rows start. **Look gate passed** 2026-12-07: Michael said yes to the mockups (`claude/ns5-menu-mockups`, 221a366e0) with icons on the tabs: a tab shows an icon over its word, the build drawer's form, where the mockups shrank the word upright. **Done** 2026-12-07: look gate passed; the mockups stay on branch `claude/ns5-menu-mockups` (221a366e0), Figma work, not merged. | - | - | 0 |
| NS6 | touch-ux-dev | NS1 | `PagedList` (`game/ui/menu/`): fixed-height rows into pages and columns from the measured room. The pager `‹ n / N ›` in `MenuScreen`'s footer (`use_pager`). A turn keeps the first item of the page in view. No player-facing change yet (no screen adopts it), so no HOW_TO_PLAY row here: NS12, the first screen to adopt the pager, adds `menus-page-turn`; the last scrolling screen's row, or NS23 at the latest, retires `menus-scroll-page`. **Done** 2026-12-07: #1065 (bf052eb94) | units: every item on exactly one page, in order; the page count follows the room; turn clamping; 48 dp targets | - | ~250 |
| NS7 | touch-ux-dev | NS6 | `PagedText`: paragraphs (and a too-long paragraph, by its lines) onto pages by measured height; a heading never ends a page. **Done** 2026-12-08: #1066 (7de0e7356) | units: no text lost or doubled, a page never taller than its room, the same page count from a cold start and after a turn | - | ~200 |
| NS8 | touch-ux-dev | NS1 | `MenuTabs`: one 48 dp row; words where they fit, else icons (the drawer's rule), never colour alone. Below the floor: the fallback scroll's fade and chevron in `MenuScreen`. Michael, 2026-12-07 (NS5's look gate): icons on the tabs, an icon over the word (the build drawer's form), never a smaller font; the row's height follows that form (the drawer's tabs are 56 dp) and the tests measure it at both floors. **Done** 2026-12-08: #1067 (8f5f2f61d) | the fit rule at both floors and the six sizes; the cue only below the floor | - | ~200 |
| NS9 | touch-ux-dev | NS1 | Web fullscreen (§5): `WebFullscreen` node in the menu root and the battle scene; the FULL SCREEN chip in the main menu's footer (web only, while not fullscreen). **Done** 2026-12-08: #1069 (e9c73ca9f) | headless: the pure `should_request(...)` decision table; the chip shows only on web below the floor. Phone check by Michael on the preview | `menus-full-screen` | ~120 |
| NS10 | touch-ux-dev | NS4, NS5, NS6 | Main menu: CONTINUE, PLAY, MORE; two panes sideways; the generic `MenuLevel` screen; PLAY and MORE through `MenuRoutes` (new `PLAY`, `MORE` routes); `data/ads_settings.tres` `start_banner_gap_dp` 48 -> 16 (a `data/**` change triggers balance.yml). **Done** 2026-12-08: #1078 (a36fa67c1) | guard: `main`, `main_banner` out; `test_main_menu.gd` updated (items, two panes, band lined up) | `menus-main`, `menus-continue`, `menus-play`, `menus-more` | ~300 |
| NS11 | touch-ux-dev | NS8, NS10 | Settings tabs SOUND, VOICES, GAME, ACCOUNT. How to play and Licences leave Settings. In a battle ACCOUNT is hidden. **Done** 2026-12-08: #1081 (b5dbf77b3) | guard: `settings`, `settings_dev` out; `test_settings_screen.gd`, the late-store tests in `test_menu_six_sizes.gd` | `menus-settings`, `menus-purchases` | ~250 |
| NS12 | touch-ux-dev | NS6, NS11 | Battle music picker paged. **Done** 2026-12-08: #1086 (9708785b7) | guard: `music_picker` out; `test_music_picker.gd` | `menus-battle-music`, adds `menus-page-turn` | ~80 |
| NS13 | touch-ux-dev | NS5, NS6, NS10 | Skirmish: SIDE, MAP, LEVEL steppers; the preview left or top; START in the footer; the offer under the steppers. **Done** 2026-12-08: #1091 (e3fffced9) | guard: `skirmish` out; `test_map_select*.gd`, `test_map_preview.gd` | `menus-skirmish`, `menus-start-credits` | ~380 |
| NS13b | touch-ux-dev | NS13 | The picker level behind a stepper's value: one page of option cards, locks with "RANK n". **Done** 2026-12-09: #1094 (d104433e7) | guard: the picker case | `menus-skirmish` (picker) | ~200 |
| NS14 | touch-ux-dev | NS6, NS8, NS10 | Missions: the title and tabs in one row sideways, 56 dp rows in two columns, the hook moved out, paged when a chapter grows. **Done** 2026-12-08: #1083 (01a5f8540) | guard: `missions` out; `test_missions_screen.gd` | `missions-screen` | ~150 |
| NS15 | touch-ux-dev | NS8, NS14 | Briefing tabs MAP & GOALS and BRIEFING (the hook and the commander text there, paged when long); START unchanged. **Done** 2026-12-09: #1090 (ba962eba7) | guard: `briefing` out; `test_mission_briefing.gd` | `missions-briefing` | ~150 |
| NS16 | touch-ux-dev | NS6, NS8, NS10 | Rank tabs RANK, TROPHIES (paged grid), RECORD. **Done** 2026-12-09: #1084 (6f952ac46) and #1095 (5fd92cdf0) (NS16a, NS16b) | guard: `rank` out; `test_rank_*.gd` | `menus-rank` | ~200 |
| NS17 | touch-ux-dev | NS6, NS7, NS10 | How to play: the group level (a `group` on `HelpSectionDef`, data), sections in two columns, paged section text; the same screen from the pause menu. **Done** 2026-12-08: #1082 (80f0bfc3f) | guard: `how_to_play_list`, `how_to_play_section` out; `test_how_to_play_*.gd` (every section in exactly one group) | `menus-how-to-play`, `pause-how-to-play` | ~200 |
| NS18 | touch-ux-dev | NS6, NS7, NS10 | CREDITS & LICENCES level: the CREDITS page, the paged LICENCES list; the licence texts scroll with an always-visible bar (5b), and `licence_text` moves from `STILL_SCROLLS` to `ALLOWED_SCROLL`. **Done** 2026-12-09: #1096 (dfd7e775d) | guard: `licences_list`, `licence_text` out; `test_licences_*.gd` | `menus-licences` | ~150 |
| NS19 | touch-ux-dev | NS6, NS10 | Tutorial lessons in two columns where the width allows; paged fallback. **Done** 2026-12-09: #1099 (bae4a30f0) | guard: `tutorial` out; `test_tutorial_screen.gd`, the six-sizes turn test | `menus-tutorial` | ~60 |
| NS20 | touch-ux-dev | NS5 | Pause menu: 48 dp buttons; the rows [How to play \| Settings] and [Restart \| Surrender \| Exit]; the banner only where it fits. **Done** 2026-12-08: #1070 (fb469504e) | guard: `pause`, `pause_mission` out; `test_pause_banner.gd` ("where it fits"), `test_pause_menu*.gd` | `pause-menu`, `pause-confirm` | ~200 |
| NS20b | touch-ux-dev | NS4 | The command bar's sell question (`SellCard`, a `ConfirmDialog` on `CommandBar.sell_card`) fits an upright 360 dp phone: NS4's guard finds it wider than the upright phone (360 dp). The dialog's width follows the measured safe width (the question wraps, the buttons share the row), never a fixed one; its look and wording stay. The guard case `confirm` moves here from NS20 (lead, 2026-12-07); the pause menu's three dialogs already fit (§2) and stay under the same case. **Done** 2026-12-09: #1071 (7e471ec67) | guard: `confirm` out; `test_confirm_dialog*.gd`, the sell-question tests of `test_command_bar*.gd` | `buildings-sell-last` (wording unchanged) | ~80 |
| NS21 | touch-ux-dev | NS5 | Result: one 48 dp button row; the unlock card in the XP line; one offer. **Done** 2026-12-09: #1076 (97b9d8309) | guard: `result_mission`, `result_worst` out; `test_result_screen*.gd`, `test_mission_result.gd` | `winning-result`, `missions-result` | ~200 |
| NS22 | art-director | NS10 to NS21 | Look pass at both floors and the six sizes (contrast, alignment, ADR 0052's tokens); screenshots for Michael. **Done** 2026-12-16: the shots of every case at both floors and the six sizes on `claude/ns22-shots` (not for merge), five look flags to Michael | screenshots | - | 0 |
| NS23 | qa-engineer | NS10 to NS21 | `STILL_SCROLLS` pinned empty; the floor fallback's tests are the only ones that scroll a menu. Tick the ROADMAP box. **Done** 2026-12-16 on this row's PR: the guard pins `STILL_SCROLLS` empty and `menus-scroll-page` is retired; the ROADMAP box waits for Michael's answer on the NS22 flags | the guard | retires `menus-scroll-page` (unless an earlier row already did) | 0 |

### Order and lanes

1. **Wave 1**, in parallel: NS1 (the ADR, then Michael's answers), NS4 (the guard with the
   allow-list; test-only, safe before the ADR), NS5 (mockups, from the proposed ADR).
2. **Wave 2**, after NS1 is accepted: NS2, NS3, NS6, NS8, NS9. Then NS7 after NS6.
3. **Wave 3**, after NS5's look gate:
   - lane A: NS10 -> NS11 -> NS12 (the main menu, then Settings);
   - lane B: NS13 -> NS13b;
   - lane C: NS14 -> NS15;
   - lane D: NS16;
   - lane E: NS17 -> NS18;
   - lane F: NS19;
   - lane G: NS20, NS20b and NS21 (battle modals, independent of the menu frame).
   Each row removes its cases from `STILL_SCROLLS`.
4. **Wave 4**: NS22, then NS23.

**Shared files** need a slot order:
- `docs/HOW_TO_PLAY.md` and `data/help/how_to_play.tres`: almost every row touches them, so merge
  them one at a time and rebase.
- `STILL_SCROLLS`: each row deletes only its own lines.
- `MenuRoutes` and `menu_routes_defaults.gd`: NS10 only.
- `MenuScreen.gd`: NS6, then NS8, never in parallel.

## 5. Web preview height

**The design target** is the APK: fullscreen, sideways, 360 dp tall on the smallest phone. Never a
browser tab. In Michael's tab (762x251 dp) the browser bar, the status bar and the gesture bar take
about 110 dp. No menu layout can fit 3 items, a title and a banner into 251 dp without making the
APK worse.

**Smallest fix: fullscreen on the first tap** (row NS9).
- On the web, `DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)` asks the
  browser's Fullscreen API for the canvas (Godot's web display server; no custom HTML shell needed).
  The browser allows it only inside a user activation. Chrome keeps a tap's transient activation for
  a few seconds, and Godot handles input on its next frame, so a call from the tap's handler should
  pass. **To confirm on Michael's phone in NS9's first step**; if it fails, the fallback is a
  JavaScript `pointerup` listener in `html/head_include` that requests fullscreen directly.
- `html/canvas_resize_policy=2` (adaptive, already set) lets the canvas follow the new size, so the
  menu lays itself out at about 914x411 dp on a 2400x1080 phone.
- The rule: on the web (`OS.has_feature("web")`, mobile only: the `web_android` and `web_ios`
  feature tags, to confirm on 4.7.2), while the window is not fullscreen and the safe height is under
  the floor (360 dp), the release of a tap asks once for fullscreen. A release, not the press, so the
  button under the finger completes its press before the layout changes. A refused request is not
  repeated in that session.
- The FULL SCREEN chip (48 dp, in the main menu's footer, web only, while not fullscreen) asks again
  after the player has left fullscreen (Android's back swipe leaves it).
- No change to `export-web.sh` or the preset for this. The decision is a pure function,
  `should_request(is_mobile_web, mode, safe_height_dp, refused)`, tested headless; the call itself
  is checked on the phone.

**iPhone (iOS Safari)**: the Fullscreen API works only for `<video>` on iPhone, not for other
elements. iPad supports element fullscreen. So on an iPhone the request is refused once, and the
chip reads "Add to Home Screen for full screen". A web app started from the home screen runs
standalone, without Safari's bars, once the page has a web app manifest. Godot's PWA export option
(`progressive_web_app/enabled`, display "fullscreen") makes one. It adds a service worker, and its
cache can show Michael an older build after a deploy. It is left to a later row and only if iPhone
review matters (Michael reviews on Android).

**What the tab still shows** before the first tap: the main menu below the floor. It uses the scroll
fallback with its fade and chevron, and the FULL SCREEN chip in the footer. One tap anywhere gives
the full menu on Android.

**A rotate hint** is not needed: both orientations are supported (ADR 0015), and upright the tab is
about 360x700 dp, above the floor.

## Command and data changes

- **No Command, no sim and no `game/sim` change.** These are menus: no Node rule breaks, no
  determinism risk, no per-tick work. Page and tab layout runs on a resize, a turn or a page turn,
  never per frame.
- `data/ads_settings.tres`: `start_banner_gap_dp` 48 -> 16 (NS10; the `AdsSettingsDef` range
  allows it).
- `data/help/how_to_play.tres`: a `group` per section (NS17), and a `group` field on
  `HelpSectionDef`.
- No balance number moves. The `data/**` path still triggers balance.yml, so NS10
  and NS17 expect that run.

## Test plan (what is proven headless)

- The guard (§3) at both floors, the cutout twins, the notch pair and the six sizes. No scroll range,
  nothing outside the safe rect, every target at least 48 dp, the banner at least 16 dp from every
  button. The scans prove that no screen, route or full-screen layer is missing.
- `PagedList` and `PagedText` units: every item and every line of text on exactly one page, in order.
  The page count follows the measured room. A turn keeps the first item in view.
- `MenuTabs`: words or icons by the measured row.
- Back from every level returns to the level above (the stack tests, extended per row).
- `WebFullscreen.should_request`: its table. The phone part is Michael's check.
- Not headless: the look (NS5, NS22, Michael's gate), the real AdMob banner's height on a phone
  (the fake is 50 dp; an anchored adaptive banner is at least 50 dp), and the browser's fullscreen.

## ADRs this changes

A new **ADR 0066 "Menus fit one screen: levels, tabs and pages instead of scrolling"** (0066 is the
next free number; ADR 0065 is the last on `main`). It is proposed in NS1. On acceptance, dated notes
go into the accepted ADRs; their text stays as accepted:
- **ADR 0015 §5** ("a single column that fits the short side is the default" for menus): panes and
  columns from the measured width; no scrolling at the floor.
- **ADR 0043 §3** ("a scroll when too short") and **§5** (the main menu's content and its 48 dp of
  air): levels, and 16 dp of air.
- **ADR 0025 §12** (the start page's 48 dp of air): 16 dp, the admob-policy floor.
- **ADR 0052 §3** (the main menu's numbered list holds every item): it holds CONTINUE, PLAY and
  MORE; the look is unchanged.
- **ADR 0039 §6** (no pause banner "while the menu scrolls"): "where it does not fit".
- **ADR 0044 §3** (How to play's section list): groups, then sections, then pages.
- **ADR 0056 §14** (mission rows at least 64 dp, the hook on the list): 56 dp, the hook in the
  briefing.
- **ADR 0043 §2** (splash and intro) is unaffected: the intro's open-out hands over to whatever the
  main menu lays out. **ADR 0048** (the guide card) is unaffected: it is battle HUD.

## Risks

1. **Translations.** Longer words break fits that are tight in English: the briefing at 287 / 287,
   the More level at 271 / 287, "SURRENDER" in 104 dp. The guard runs English only. Follow-up: run the
   guard once with a +30 % pseudo-locale, as `test_result_screen_turn.gd`'s "xx" table does.
2. **The real banner's height.** An anchored adaptive banner is at least 50 dp and may be taller (up
   to 15 % of the height on a tall screen). On a 360 dp phone 15 % is 54 dp: 4 dp more than the fake.
   The main menu's landscape budget has 35 dp to spare; the band's own check hides the pause banner
   where it does not fit.
3. **Long legal texts** (Godot copyright 50 pages sideways). This is honest but long. If Michael
   finds it silly, the alternative is open choice 5's exception.
4. **Many rows touch HOW_TO_PLAY.md** (merge conflicts): slot order, one at a time.
5. **The web fullscreen call** has not been tried on 4.7.2's web build. NS9 checks it first; the
   head_include fallback is ready.
6. **Scope.** The Skirmish redo can grow into P698's generator UI. NS13 builds only the steppers and
   the layout; P698 adds its own stepper and "New map" into the budget shown here.

## Open choices for Michael (answered 2026-12-07: all A, plus 5C for the licence texts; see "Michael's answers")

1. **The main menu tree**: A) CONTINUE / PLAY / MORE, with PLAY = Missions, Skirmish, Tutorial and
   MORE = Rank, How to play, Settings, Credits & licences. B) CONTINUE / MISSIONS / SKIRMISH / MORE
   (4 items: they do not fit sideways with the banner). **Recommended: A.**
2. **Where Tutorial goes**: A) under PLAY. B) under MORE, beside How to play. **Recommended: A**
   (it is something you play).
3. **The banner's air on the main menu**: A) 16 dp, the admob-policy floor, used everywhere else.
   B) keep 48 dp (then the tagline must be one line, or hidden sideways). **Recommended: A.**
4. **The tagline and the rank line sideways**: A) keep both (they fit with choice 3 A). B) hide the
   tagline sideways. **Recommended: A.**
5. **Long text (How to play, credits, licences)**: A) pages with `‹ n / N ›`. B) tabs. C) one
   exception: licence texts keep a scroll with a visible bar. **Recommended: A** for all. That gives
   127 pages of How to play sideways and 50 for the longest licence.
6. **Settings**: A) tabs SOUND / VOICES / GAME / ACCOUNT. B) a sub-level list. **Recommended: A**
   (one tap, the siblings in view).
7. **Skirmish**: A) one screen with SIDE, MAP and LEVEL steppers (‹ value ›), a picker behind each
   value, and START in the footer. B) a three-step wizard. **Recommended: A.**
8. **Missions**: A) rows 56 dp in two columns sideways, the chapter hook moved to the briefing.
   B) keep 64 dp rows and page every chapter in 2 pages sideways. **Recommended: A.**
9. **Below the floor** (a browser tab): A) the scroll stays as a fallback, with a fade and a "more"
   chevron. B) clip. **Recommended: A** (the APK never gets there).
10. **The web preview**: A) fullscreen on the first tap plus a FULL SCREEN chip (Android). B) also a
   PWA for iPhone now. **Recommended: A**, B later if iPhone review matters.
11. **Pause menu upright**: A) [Restart | Surrender | Exit] in one row, with the banner shown only
    where it fits (not in a mission on the smallest phone). B) keep full-width buttons and lose the
    banner on more phones. **Recommended: A.**
