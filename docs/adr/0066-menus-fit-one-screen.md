# ADR 0066: Menus fit one screen: levels, tabs and pages instead of scrolling

**In short, for Michael:** no menu scrolls any more. Every menu shows all it has on one screen,
sideways and upright, down to the smallest phone we support (640x360 dp sideways, 360x640 dp
upright). Long lists become a level (a short list where each row opens a smaller screen), tabs, or
pages with `‹ 2 / 5 ›` at the foot, so a player always sees how much there is. The main menu shrinks
to CONTINUE, PLAY and MORE. The one exception is the licence texts: they still scroll, with a
scrollbar that is always shown. The main menu's banner sits 16 dp from the buttons instead of 48.
Mission rows are 56 dp tall. In the web preview the first tap makes the game fill the phone's
screen, and a FULL SCREEN chip asks again; on an iPhone the chip says "Add to Home Screen". You
said yes to all of it.

Status: **accepted, 2026-12-07.** Michael's answer (2026-12-07, verbatim): "ja til alle" (yes to
all), so every recommendation of the plan's open choices, plus the licence-text exception 5b (§7).
Written by the architect in row NS1 on branch `claude/ns1-adr-0066` (base `main` at a43cccd6e).
Plan: `docs/plans/2026-12-07-no-scroll-menus.md` (rows NS1-NS23; on branch
`claude/no-scroll-menus-plan` at 395dac64b, not yet on `main` when this was written).

**Number.** 0066 is the next free number: 0065 is the last ADR on `main` at a43cccd6e, and no
other branch holds a 0066.

**Amends** (dated notes placed in NS1, 2026-12-07; no accepted line is rewritten):
- **ADR 0015 §5** ("a single column that fits the short side is the default" for menus): columns
  and panes from the measured width; no scroll at the floor (§2, §10).
- **ADR 0025 §12** (the start page's 48 dp of air): 16 dp (§8).
- **ADR 0039 §5** (`start_banner_gap_dp` 48): 16 from NS10 (§8).
- **ADR 0039 §6** (no pause banner "whenever the menu scrolls"): none where it does not fit (§8).
- **ADR 0043 §3** ("one column on the short side, a scroll when too short"): levels, tabs and pages
  (§2, §5, §6). **§5** (the main menu's content and its 48 dp of air): CONTINUE, PLAY, MORE and
  16 dp (§4, §8).
- **ADR 0044 §3** (How to play's section list): groups, then sections, then pages (§6).
- **ADR 0052 §3** (the main menu's list holds every item): it holds CONTINUE, PLAY and MORE; the
  look stays (§4).
- **ADR 0056 §14** (mission rows at least 64 dp, the hook on the list): 56 dp rows, the hook in the
  briefing (§9).

**Not changed:** ADR 0043 §2 (the intro hands over to whatever the main menu lays out), ADR 0048
(the guide card is battle HUD), ADR 0025's build drawer and command bar.

## Michael's request and answers (2026-12-07)
His request, verbatim:

> "når telefonen ligger ned kan man ikke se menuen, vi skal have lavet alle menuer så man kan se alt
> på én skærm, scrolling skal vi væk fra. brugeren kan ikke se om en skærm kan scrolle, så mindre
> menuer og evt i flere niveauer."

In English: with the phone sideways the menu cannot be seen. Every menu must show everything on one
screen; scrolling goes. A player cannot tell that a screen scrolls, so make the menus smaller, and
split them into levels where needed.

His answer to the plan's open choices, verbatim: **"ja til alle"** (yes to all). That is:
1. **The tree:** CONTINUE / PLAY (Missions, Skirmish, Tutorial) / MORE (Rank, How to play,
   Settings, Credits & licences), as two panes sideways (§3, §4).
2. **The main menu's banner air:** 48 dp to 16 dp, the admob-policy floor (§8).
3. **Long text** is paged with `‹ n / N ›`. **The one named exception (5b): only the licence texts
   may scroll, with a visible scrollbar** (§6, §7).
4. **Settings tabs:** SOUND, VOICES, GAME, ACCOUNT (§5).
5. **Skirmish:** SIDE, MAP and LEVEL steppers, START in the footer (§4).
6. **Pause upright:** [Restart | Surrender | Exit] in one row; the banner only where it fits (§8).
7. **The web preview:** fullscreen on the first tap plus the FULL SCREEN chip; the scroll fallback
   only in a browser tab before that tap, never in the app; iPhone gets the "Add to Home Screen"
   hint (§10, §11, §12).
8. **Tutorial under PLAY;** the tagline and the rank line stay sideways; mission rows 56 dp, the
   chapter hook moved to the briefing (§4, §9).

## Context

### What Michael saw
His screenshot was the web preview's main menu, sideways, in an Android browser tab: about
2000x660 px, so about 762x251 dp. Only the title, the tagline, the rank line, the art and the test
banner showed. Every menu item was below the fold.

### What the audit measured (the plan's §1, headless, on `main` a43cccd6e)
The real screens were opened at the smallest phone (640x360 dp sideways, 360x640 upright) and its
cutout and notch twins. "Over" is the scroll's content minus its view, in dp.
- **Main menu**, 7 items: +118 sideways, +41 upright; with the banner +234 and +156. With the
  banner sideways, no item is above the fold.
- **Skirmish** +499 / +719, START BATTLE below the fold. **Settings** +524 / +244. **Missions** +538
  / +258. **Rank** +1776 / +1496. **How to play's list** +1025 / +745; its longest section +5472.
- **Licences list** +1574 / +1294. The longest licence text (Godot's copyright) +14388.
- **Pause menu** +52 sideways. Upright it fits by 5 dp, so its banner never shows on this phone.
- Only the step after Basics and a few result states fit today.

### Why
- ADR 0043 §3 builds each `MenuScreen` as "one column on the short side, a scroll when too short",
  and ADR 0015 §5 makes that column the default. Sideways the column keeps 336 dp of width and loses
  280 dp of height, so every list overflows.
- The scroll has no visible cue. A player who does not try to drag never finds the items below.

## Decision

### 1. The rule
Every menu shows all of its content and controls on one screen, with no scroll, in both
orientations. This holds at the floor (§10) and at every larger size, inside the safe rect, with
the banner where one shows. Long lists become levels (§3), tabs (§5) or pages (§6). The licence
texts are the one exception (§7).
- **Menus** are every `MenuScreen` and `ModalFrame` (the pause menu, the result screen), the
  confirm dialogs and the quit question, `RestoreScreen`, and our full-screen `CanvasLayer`s
  (`FakeConsentForm`, `DeployCard`).
- **Not menus, so out of scope:** the battle HUD's own scrolls. These are the build drawer's card
  grid (ADR 0025), the command bar's orders and the tutorial guide card's prompt (ADR 0048 §3). They
  stay.
- **Exempt:** developer-only screens (`scenes/dev/`, the dev menu, `tools/`). Google's UMP form and
  privacy options form are Google's, out of our reach.
- Touch targets stay at least 48 dp. No code compares width and height (ADR 0015 §2).

### 2. Budget rules
Measured on the real theme at 640x360: the footer bar 49 dp, the gaps 12 dp top and bottom, a
screen title 31 dp plus a 12 dp gap, a menu row 48 dp, the column gap 12 dp.
- **Sideways**, content room 360 - 49 - 24 = **287 dp**. One column holds **at most 4 rows** of
  48 dp with the title.
- **Upright**, at the 32 dp cutout (360x608): 608 - 49 - 24 = **535 dp**, so **at most 8 rows**.
  The width is 336 dp: one column.
- **A level shows at most 4 rows in one column, or 8 items in two columns where the measured width
  holds two** (540 dp). Anything longer becomes a level, tabs or pages.
- **Columns and panes come from the measured width, never the orientation.** Sideways a screen uses
  its width: a header pane and an action pane side by side, wherever the width holds both.
- **Pages are cut from the measured room**, never from a fixed count. A tablet shows more per page,
  and the same screen still never scrolls.
- Every budget uses the safe rect. The guard (§13) runs the cutout and notch profiles.

### 3. The level tree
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
   `- CREDITS & LICENCES -> CREDITS | LICENCES (paged list) -> licence text (scrolls, visible bar: §7)
```
- Each level is a `MenuScreen` with the footer back link, as today. Back (Android's button and the
  link) goes up one level (ADR 0043 §4).
- PLAY and MORE are one generic `MenuLevel` screen, reached through `MenuRoutes` (new routes `PLAY`
  and `MORE`, row NS10).
- PLAY's rows are 64 dp: the word and one muted hint line ("2 / 12 done", "You against the
  computer", "4 lessons"), so each says what it is. MISSIONS shows only while a chapter has a
  mission, as today.
- The pause menu keeps its own How to play and Settings. They open the same screens as in the menu.
  ACCOUNT is hidden in a battle (no purchase slot and no privacy row there, Michael 2026-11-17).

### 4. The main menu and Skirmish
- **Items:** CONTINUE (only while a resume exists), PLAY, MORE. So 2 or 3 rows.
- **The look stays** (ADR 0052 §3): a number, the word, an arrow; the first shown has the amber
  bar; at least 48 dp. The commander stays the profile line in the footer (a tap opens Rank). The
  version line stays.
- **Sideways: two panes.** Left: TREADLINE, the tagline, the sides and the version line. Right: the
  items. **Upright:** one column, as today. The tagline and the profile line stay in both.
- **Budget** at the cutout sideways (576x360), with the banner at 16 dp of air: 360 - 84 (band) -
  49 (footer) - 24 = **203 dp**. Left pane 181, right pane 168: both fit. Upright (360x608): 361 of
  451.
- **A fourth top-level item does not fit** sideways with the banner (228 > 203). A new entry goes
  under PLAY or MORE; a fourth top-level item needs a new ADR.
- **Skirmish** is one screen. Three steppers of 48 dp, each with its label: SIDE `‹ IRONWARD ›`,
  MAP `‹ KESTREL FLATS ›`, LEVEL `‹ NORMAL ›`. The arrows cycle through the open options. A tap on
  the value opens a picker level: one page of option cards, locked ones dimmed with a lock and
  "RANK n" (ADR 0045).
  - The map preview sits left sideways and on top upright.
  - START BATTLE fills the footer bar beside the back link, as on the briefing (Michael,
    2026-12-01). The +500 offer (`OfferSlot`) sits under the steppers.
  - P698's SIZE stepper and "New map" fit inside the same budget (the plan's §2); they stay P698's.

### 5. Tabs
- `MenuTabs`: one row of 48 dp. A tab shows its word where the measured row fits all of them, else
  its icon (the build drawer's rule, `touch-ui-rules`). The open
  tab is marked by fill, pressed state
  and word, never by colour alone.
- **A tab's content must fit.** If it does not, the tab is split, never scrolled.
- **Where:**
  - Settings: SOUND (Sound, Music, Battle music ›), VOICES (Unit voices, Commander lines,
    Commander voice), GAME ([Vibration | Reduced effects] as one row of two chips, Replay tutorial,
    Developer in debug and `dev_menu` builds), ACCOUNT (Remove ads, Restore purchases, Privacy
    options when UMP requires it). How to play and Licences leave Settings for MORE.
  - Rank: RANK, TROPHIES, RECORD.
  - Missions: the two chapter tabs (as today, now with the screen title in the same row sideways).
  - The briefing: MAP & GOALS, BRIEFING (§9).

### 6. Pages
- **The pager** is `‹  n / N  ›` in the footer bar, right of the back link: three 48 dp targets,
  144 dp. It fits beside the back link at 336 dp.
- **`PagedList`** puts fixed-height rows onto pages and columns from the measured room. Every item
  is on exactly one page, in order. A turn keeps the first item of the page in view.
- **`PagedText`** puts paragraphs onto pages by measured height. A heading never ends a page. A
  paragraph taller than a page goes on by its lines. No text is lost or doubled.
- **Where:**
  - How to play: 4 groups (CONTROLS, BATTLE, BASE, MATCH & MENUS), up to 6 sections each, and each
    section's text on pages. The group is a field on each `HelpSectionDef`.
  - The LICENCES list (8 entries a page), the battle music picker, TROPHIES and RECORD.
  - The briefing text when it is longer than its tab, a Missions chapter that grows past one page,
    and the tutorial lessons as a fallback.
- This ADR shortens no text. Today's How to play is about 127 pages sideways and 99 upright; the
  rows that change the menus rewrite the Menus entries, which shrinks that section.

### 7. The one exception: licence texts scroll, with a visible scrollbar (5b)
- **A licence or credits text** (the screen behind one LICENCES or CREDITS entry) may scroll
  vertically, never sideways.
- Its `ScrollContainer` shows its vertical bar always (`SCROLL_MODE_SHOW_ALWAYS`), at least 8 dp
  wide, so the player sees that it scrolls.
- Its title, Back and the footer stay outside the scroll and fit the screen, as on every other
  screen.
- **Why:** these are legal notices that must ship (ADR 0043 §7), not reading matter. Paged they
  would be 281 pages sideways and 210 upright; Godot's copyright alone 50 and 30.
- **This is the only scroll in any menu.** The guard's `ALLOWED_SCROLL` holds this one case and is
  pinned to at most one entry. Another exception needs Michael's yes and a new ADR.

### 8. The banner
- **Only the main menu hosts it**, as today (`AdBannerSlot`). Sub-levels host no banner.
- **Its air drops from 48 dp to 16 dp**, the admob-policy floor (Michael's answer 2).
  `start_banner_gap_dp` in `data/ads_settings.tres` becomes 16 in row NS10. `AdsSettingsDef`'s range
  already allows it. ADR 0039 §5 names the 48; the data value is the source from NS10 on.
- The band is then 84 dp with a 50 dp banner (50 + the 18 dp "Advertisement" caption + 16). Every
  button stays at least 16 dp from the banner.
- Row NS10 checks for accidental clicks on a real phone. The real anchored adaptive banner may be a
  few dp taller than 50 (about 54 dp on a 360 dp tall phone); the guard runs that height (row NS4).
- **The pause menu's foot** (ADR 0039 §6): sideways, still no banner. Upright, the banner shows
  only where it fits under the content; "whenever the menu scrolls" becomes "where it does not
  fit". Row NS20 brings the buttons to 48 dp (Resume 56) and puts [Restart | Surrender | Exit] in
  one row, so the band fits in a skirmish at 360x640 and at the cutout. With a mission's checklist
  it does not fit on the smallest phone, and the band's own fit check hides it.

### 9. Missions and the briefing (56 dp rows)
- **Mission rows are 56 dp**, not at least 64. Two columns sideways where the measured width holds
  them, one upright. The whole row stays the button.
- **The chapter's hook** leaves the list for the BRIEFING tab of its missions. The chapter title is
  one 24 dp line.
- **Sideways**, the screen title and the two chapter tabs share one 48 dp row. Upright they are two
  rows.
- A chapter that grows past what fits is paged (§6).
- **Budget** at the cutout sideways: 276 of 287 dp; with 64 dp rows, 300 (does not fit). Upright:
  511 of 535; with 64 dp rows, 559.
- **The briefing** gets two tabs. MAP & GOALS: the map with its badges, the title, the hook line and
  the objectives. BRIEFING: the sides, the commander and the briefing text, best stars and time.
  START stays in the footer on both tabs (P709).

### 10. The floor and the fallback
- **The floor** is the smallest supported phone: **640x360 dp sideways and 360x640 dp upright**,
  with its safe areas (a 32 dp cutout, and `notch_design`'s insets). The design target is the APK,
  fullscreen. A browser tab is not the target.
- At and above the floor, no menu scrolls (except §7).
- **Below the floor** (a safe rect shorter than 360 dp sideways or narrower than 360 dp upright),
  the screen falls back to its scroll with a visible cue: a fade at the cut edge and a "more"
  chevron.
- **The fallback shows only in a browser tab, before the first tap** (§11). It never shows in the
  app on a supported phone. The guard never runs below the floor.

### 11. The web preview: fullscreen on the first tap, and the FULL SCREEN chip
- In Michael's tab the browser bar, the status bar and the gesture bar take about 110 dp. No layout
  fits three items, a title and a banner into 251 dp without making the APK worse.
- **The first tap asks for fullscreen.** On the mobile web (`web_android`, `web_ios`), while the
  window is not fullscreen and the safe height is under the floor, the **release** of a tap asks
  once: `DisplayServer.window_set_mode(WINDOW_MODE_FULLSCREEN)`. The release, not the press, so the
  button under the finger completes its press before the layout changes. A refused request is not
  repeated in that session.
- **The FULL SCREEN chip** (48 dp, in the main menu's footer, web only, while not fullscreen) asks
  again, for example after Android's back swipe has left fullscreen.
- **The decision is pure:** `WebFullscreen.should_request(is_mobile_web, mode, safe_height_dp,
  refused)`, tested headless. The call itself is checked on Michael's phone in row NS9's first step.
  If the browser refuses Godot's call, the fallback is a `pointerup` listener in
  `html/head_include` that asks for fullscreen directly.
- `html/canvas_resize_policy=2` (adaptive, already set) lets the canvas follow. No change to
  `export-web.sh` is needed.
- Upright the tab is about 360x700 dp, above the floor, so no rotate hint is needed (ADR 0015).

### 12. iPhone: "Add to Home Screen"
- On an iPhone, Safari's Fullscreen API works only for `<video>`, not for the game's canvas. iPad
  supports it.
- So on an iPhone the first request is refused once, and the chip reads **"Add to Home Screen for
  full screen"**. A web app started from the home screen runs without Safari's bars once the page
  has a web app manifest.
- **The manifest is not made now.** Godot's PWA option (`progressive_web_app/enabled`, false today)
  makes one, but its service worker can show Michael an older build after a deploy. A later row adds
  it only if iPhone review matters; Michael reviews on Android.

### 13. The guard (what is proven headless)
- **Suites:** `tests/ui/menu/test_menu_fits_one_screen.gd` (every `MenuScreen`, in every state) and
  `tests/ui/test_modal_fits_one_screen.gd` (the pause menu, the result, the confirm dialog, the quit
  question). The case table is `tests/ui/menu/support/menu_fit_cases.gd`. Row NS4.
- **Profiles:** `UiProfiles.smallest_phone()` (640x360, 360x640 and their cutout twins), the
  `notch_design()` pair and every size of `ScreenSizes.ALL`. Never the web phone profiles: they are
  below the floor.
- **A new screen cannot escape.** The first test fails, naming the class or route, for a global
  class under `game/` that extends `MenuScreen` or `ModalFrame` with no case, a route that
  `MenuRoutesDefaults` registers with no case, and a full-screen `CanvasLayer` under `game/ads/` or
  `game/ui/menu/` missing from the table.
- **States:** every tab of every `MenuTabs`, every page of every pager, every group, section and
  entry of How to play and Licences. Each paged item is on exactly one page.
- **Checks**, after two settled frames: no visible `ScrollContainer` has a range; every visible
  `Control` lies inside the safe rect; every button and slider is at least 48 dp; a clipped `Label`
  shows its whole text. Where a banner shows, every button is at least 16 dp from it.
- **The exception:** for the licence text, the one `ALLOWED_SCROLL` case, the guard checks the
  vertical-only scroll, the always-shown bar of at least 8 dp, and that everything outside the
  scroll fits.
- **The ratchet:** `STILL_SCROLLS` lists today's failing cases, each with the row that fixes it. A
  listed case that fits fails with "remove it". Row NS23 pins the list empty.
- **Not headless:** the look (NS5, NS22, Michael's look gate), the real banner's height on a phone,
  and the browser's fullscreen.

### 14. What does not change
- No Command, no `game/sim` change, no `STATE_FORMAT`, no hash, no golden.
- No balance number. `data/ads_settings.tres` (the banner gap, NS10) and
  `data/help/how_to_play.tres` (the group per section, NS17) change, so balance.yml runs on those
  PRs.
- Page and tab layout runs on a resize, a turn or a page turn, never per frame.
- The battle HUD and its scrolls.

## Consequences
- A player sees every choice and every control of a menu without guessing. A page counter says how
  much text there is.
- One more tap to reach Skirmish, Tutorial, Rank, How to play and Settings from the main menu.
  PLAY's hint lines make each entry say what it is.
- About 23 rows (NS1-NS23) across touch-ux-dev, art-director and qa-engineer. `docs/HOW_TO_PLAY.md`
  and `data/help/how_to_play.tres` change in almost every row, so those merge one at a time.
- The main menu's top level is full sideways with the banner. A new top-level item needs a new ADR.
- Tight fits (the briefing at 287 of 287 dp, MORE at 271, "SURRENDER" in 104 dp) can break with a
  longer translation. The guard runs English only; a pseudo-locale run is a follow-up.
- The banner sits closer to the buttons (16 dp). Row NS10 checks it on a real phone.
- On the web preview the first tap goes fullscreen. In a tab before that tap, the menu scrolls
  with its cue. An iPhone stays in Safari's frame unless the player adds the page to the home
  screen.

## Alternatives considered
- **Main menu with four items** (CONTINUE, MISSIONS, SKIRMISH, MORE): does not fit sideways with the
  banner (228 > 203 dp). Rejected (answer 1).
- **Tutorial under MORE**, beside How to play: it is something you play. Rejected (answer 8).
- **Keep 48 dp of banner air:** the tagline would have to be one line, or hidden sideways. Rejected
  (answer 2).
- **Hide the tagline sideways:** not needed at 16 dp of air. Rejected (answer 8).
- **Tabs for long text:** too many tabs for How to play's sections. Rejected (answer 3).
- **Page the licence texts too:** 281 pages sideways for notices nobody reads end to end. Rejected:
  the licence texts are the one exception (answer 3, 5b).
- **Settings as a sub-level list:** one tap more and the siblings out of view. Rejected (answer 4).
- **Skirmish as a three-step wizard:** more screens, and START out of view until the last. Rejected
  (answer 5).
- **Keep 64 dp mission rows and page every chapter** sideways: two pages for six missions. Rejected
  (answer 8).
- **Clip below the floor** instead of the fallback scroll: hides content in the web tab with no
  cue. Rejected (answer 7).
- **A PWA for iPhone now:** a service worker that can serve an old build to the review. Later, and
  only if iPhone review matters (answer 7).
- **Full-width pause buttons upright:** the banner would show on fewer phones. Rejected (answer 6).
