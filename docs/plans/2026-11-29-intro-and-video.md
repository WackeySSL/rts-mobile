# Plan: Splash, story intro and video

Date: 2026-11-29. Author: lane s17, on branch `claude/s17-intro-video-plan` (base `main` at
8a824744). Storyboard stills and splash mock-ups: branch `claude/s17-intro-proof` (not for merge), folders
`docs/proof/s17-intro/` and `docs/proof/s17-intro/splash/`.

Status: **proposed**. No production code starts until Michael has answered the questions at the end.
His answers become ADR 0058 (row C0).

It builds on ADR 0043 (boot intro and menu flow), ADR 0015 (portrait and landscape), ADR 0049 (the
Treadline restyle), ADR 0051 (Figma AI art), ADR 0052 (menu look v2), ADR 0053 (pre-rendered
terrain and buildings), ADR 0056 (missions: chapters, commanders, hooks) and ADR 0057 (AI voice
lines for unit acknowledgements only).

## Goal
Michael, 2026-11-29: a lane that owns the game's intro and video.
1. **A story intro in the game.** A short opening that sets up the conflict between Ironward (oil
   and gas) and Facet (wind and sun) after the boot intro. It never makes the player wait.
2. **Video for the store and social media.** A Google Play promo video (a YouTube link, 30 to 60 s)
   and short vertical clips, made from real gameplay that we capture ourselves.
3. **A better splash** (Michael, 2026-11-29, about 18:40Z): "Der skal også kigges på splash screen
   til spillet. Den er ikke for god. Måske et full size billede eller en meget kort animationsvideo
   der passer med loading bar?" That is: a full-size picture, or a very short animation that fits
   the loading bar. See section 0.

Scope guard (to the lead's follow-up list, not these rows): a narrator or voiced commanders (needs a
new decision, see "Narration"), a mission-briefing cutscene per mission, a composed theme for the
video, translated video captions, an App Store preview video (iOS comes later), paid ads made from
these videos.

## What exists today
- **Boot intro (ADR 0043 §1 and §2, `game/view/intro/`).** The splash shows the app icon and the
  AppCode ApS wordmark. The icon's tank drives while the game loads and opens out into the main menu.
  It lasts as long as loading takes, at least 0.6 s; a tap skips it. This plan does not change it.
- **Story material.** GDD and ADR 0049: two invented energy blocs, no real geography or flags. The
  tagline is "Oil and gas against wind and sun. Choose your side." ADR 0056 has the two chapter hooks
  approved today: Ironward's "The Treadline" (Commander Ada Ferrow) and Facet's "Still Air"
  (Commander Teo Saarel). Neither side is the villain.
- **Our own pictures.** The units are drawn by `tools/artgen`, and the terrain and buildings are
  pre-rendered by `tools/prerender`. The emblems are `assets/art/svg/icons/emblem_*.svg` and the
  brand files are in `assets/art/brand/`. The menu backdrops are Figma AI pictures (ADR 0052). The
  fonts are Roboto Condensed and Inter (OFL).
- **Our own music** (`tools/musgen`): `menu.ogg`, `battle.ogg`, and the `victory.ogg` and
  `defeat.ogg` stings.
- **Capture tools that already work.** `scenes/dev/guide_shots.gd` and `walls_capture.gd` run the
  real main scene under `xvfb-run` with `--rendering-driver opengl3` and save PNGs.
- **Proven in this lane (proof branch).** `scenes/dev/intro_storyboard.gd`:
  - It runs Curlew Crags with the computer on both seats (Hard, seed 7, `TickMode.SYNC`).
  - It sets `reveal_enemies` on every view layer and hides the fog and the HUD.
  - It fast-forwards the match and saves stills in 1280x720 and 720x1280.
  Separately, **Godot's Movie Maker mode** (`--write-movie <dir>/f.png --fixed-fps 30`) wrote PNG
  frames and a WAV under xvfb. ffmpeg turned them into an H.264 MP4. Capture speed on llvmpipe was
  about 16 frames per second for a light scene. Movie Maker fixes the frame delta, so a slow render
  does not change the result.

## 0. Splash: three options
Mock-ups: branch `claude/s17-intro-proof`, folder `docs/proof/s17-intro/splash/`. They are rendered
by `scenes/dev/splash_mockups.gd` in 1280x720 and 720x1280; the contact sheets put them side by side.

### How the splash works today, and what binds every option
- **Three stages.**
  1. On Android 12+, the system splash shows the launcher icon on a background colour first. We
     cannot replace it; we only choose its colour.
  2. Then Godot's **boot splash** shows: one static PNG (`application/boot_splash/image`, PNG only),
     drawn before any script runs.
  3. Then `scenes/boot.tscn` with `IntroPlayer` (ADR 0043 §2) starts the loads and animates.
  On the web, the same PNG is the HTML shell's loading picture, shown while the `.wasm` and `.pck`
  download.
- **No visible jump.** The boot PNG and IntroPlayer's first frame must be the same picture at the
  same place. Today that is the app icon with the wordmark, under stretch mode Keep. Every option
  below keeps this rule: its boot PNG is its first frame with the bar empty.
- **The stretch mode.** Godot 4.7.2's `boot_splash/stretch_mode` offers Disabled, Keep, Keep Width,
  Keep Height, **Cover** and Ignore (read from the engine on 2026-11-29). A full-bleed picture uses
  Cover (4), and IntroPlayer lays its art out with the same Cover rule (`TextureRect`
  `STRETCH_KEEP_ASPECT_COVERED`, scaled the same way).
- **Cropping.** A square key art under Cover keeps only its middle 45 % on the long side of a 20:9
  phone, in either orientation (`s-crop-safety.png`). So:
  - the title, the bar and the wordmark sit in the **centre safe square**, the window's short side;
  - the art's subject must also be inside that square, or it is cut off in landscape. The game
    render shows the problem: the two bases sit at its top and bottom, and a 16:9 or 20:9 landscape
    loses both.
- **Timing.** ADR 0043 still holds: the splash lasts as long as loading takes, at least `min_ms`
  (600), and never adds a wait. After `max_ms` (3,000) the motion settles. Any motion has to read in
  under a second, and the bar follows the real progress (`IntroPlayer.progress()`, the threaded
  load status). The tap skip and the open-out into the main menu stay.
- **Measuring.** No timing runs in a session (CLAUDE.md). The first-frame and `boot_ms` numbers come
  from the phone card. The figures below are file sizes measured here, plus estimates that row SP3
  checks on the Pixel 9a and the low-end gate phone.

### Option A: full-size key art (a still picture with a loading bar)
One full-bleed picture of the Treadline with both sides. TREADLINE and a short tagline are in the
safe square, the AppCode ApS wordmark small at the foot, and a thin bar fills with the progress, from
Ironward orange to Facet cyan. Mock-ups:
- `s-a1-keyart-render-wide` and `-tall`: our own game render;
- `s-a2-keyart-figma-wide` and `-tall`: today's Figma AI menu backdrop, as a stand-in for new key art.

Where the art comes from (question 2a):
- **Figma's own AI under ADR 0051** (recommended). A picture composed for the splash: Ironward's
  flare stacks on one side, Facet's wind park on the other, and the Treadline ridge between them,
  all inside the safe square. It gets a CREDITS row marked AI-made, a prompt that names no game,
  studio or brand, and screening against C&C, Red Alert and other games. It reads as cinematic, like
  the menu backdrop.
- **Our own render.** Either the game view itself (`s-a1`), or a staged diorama of our own 3D models
  baked by `tools/prerender` (ADR 0053) with dramatic light. It has no AI screening and shows exactly
  the game. The game view reads as a screenshot rather than a poster, and it crops badly. A diorama
  needs a new bake scene, about one row more.

Costs:
- **Size.** The boot splash must be a PNG, so for a square of 1,024, 1,280 or 1,536 px:
  - full colour: about 0.9, 1.3 or 1.7 MB;
  - 256 colours with dither: about 0.6, 0.9 or 1.2 MB, with some banding in a night sky.
  These were measured on today's backdrop. Today's `boot_splash.png` is 244 KB. Recommended:
  1,280 px at about 0.9 to 1.3 MB.
  - **APK:** the same.
  - **Web:** the same file is the loading picture, so it downloads before anything shows. The shell's
    background colour covers that moment.
- **First frame:** the engine draws it before any script, as today. Decoding a 1,280 px PNG is
  estimated at tens of milliseconds on a low-end phone, a little later than today's 1,024 px icon
  PNG. SP3 measures it.
- **Reduced effects:** nothing moves anyway. The bar fills.
- **Rows:** SP1 (the art) and SP2 (the IntroPlayer layout and bar). The old icon-layer intro retires.

### Option B: a short animation synced to loading (in the engine, no picture)
On the splash colour, the app icon's own layered tank (today's `assets/art/svg/intro/` layers) drives
along a track that is the loading bar. **Its position is the load progress**, so it can never run
ahead of loading or make the player wait. Above it are TREADLINE and the wordmark. Mock-ups:
`s-b-anim-wide-15`, `-55`, `-95` and `s-b-anim-tall-*`.
- **Size:** about zero; the layers already ship. The boot PNG is the first frame, with the tank at
  the bar's start (about 30 to 60 KB).
- **First frame:** the same as today's or faster (a small PNG).
- **Reduced effects:** the tank stands still at the start and only the bar fills.
- **Rows:** SP2 only (a new layout for IntroPlayer). It is the cheapest option, but it still looks
  like today's splash, the thing Michael finds "not good enough".

**An actual video file instead (Theora `.ogv`).** Godot's only built-in video format is Theora,
decoded in software on the CPU on every platform, including the web build. Compared with B:
- **Size:** a 3-second clip at 720p is roughly 0.5 to 1 MB, and at 1080p roughly 1 to 2 MB
  (estimates at typical bitrates). It needs two files for the two orientations, or a square file
  cropped with Cover. That is more than A's picture and far more than B.
- **Decoding cost:** CPU decoding runs on the same cores as the threaded load it is supposed to
  cover, so on a low-end phone and on the web it slows the very loading it waits for, and it can
  drop frames.
- **Sync with the bar:** a video has a fixed length. It cannot follow the real progress: it loops,
  freezes on its last frame or ends early. Seeking per frame to fake progress is not practical with
  Theora's keyframe-based seeking.
- **First frame:** the decoder starts after the scene does, so the boot PNG has to be the video's
  first frame exactly, and there is a visible start-up step on slow phones.
- **Verdict:** not recommended. B, or C below, gives the same "short animation" feel with exact sync
  and no decoding cost.

### Option C: hybrid, key art with light motion (recommended)
It is A's picture with motion that costs little:
- the picture drifts about 2 % sideways over the load (a slow parallax; with a separate foreground
  cut-out, two layers);
- a flare flickers;
- an artgen tank in the side's real colours drives along the bar. **The tank stands where the load
  is**, so the motion and the progress are the same thing.
Mock-ups: `s-c-hybrid-wide-00`, `-30`, `-85` and `s-c-hybrid-tall-*`. The tank in the mock-up is the
hull only, with the team colour set to Ironward orange; the real one has its turret.
- **Size:**
  - A's PNG (about 0.9 to 1.3 MB);
  - a foreground layer if parallax is wanted (about 0.2 to 0.4 MB as an imported WebP; the scene's
    copy of the art can be WebP, measured at about 30 to 40 KB at 80 % quality);
  - the tank, from SVGs that already ship.
- **First frame:** the same as A. The boot PNG is the first frame with the drift at 0 and the tank
  at the bar's start.
- **Hand-over to the menu:** if the key art also becomes the main menu's backdrop (question 2b), the
  open-out is seamless: the title moves to the menu's logo spot and the bar fades. Otherwise the
  art cross-fades into the backdrop in `open_ms` (400).
- **Reduced effects:** no drift, no flicker, and the tank stands still; it looks exactly like A.
- **Rows:** SP1, SP2 and SP3 (below).

### Recommendation: C
- It answers Michael's "full size billede" and his "animation der passer med loading bar" in one.
  The picture gives the first impression, and the tank along the bar is the animation, driven by the
  real progress.
- It has no video decoding and no wait. It degrades to A with reduced effects, and it costs about
  1 MB more than today.
- Use a new Figma AI key art, composed for the safe square with both sides, that also becomes the
  menu backdrop (question 2).

## 1. Story intro: three options
Rules for all three:
- **Never blocks.** The boot intro of ADR 0043 stays as it is and adds no time. The story starts
  only once the main menu is loaded and ready behind it.
- **Skippable everywhere.** A Skip chip (48 dp) sits in the safe area's top end. Android's back
  button skips the story the way Skip does (ADR 0043 §4 gets a row for it).
- **Plays once.** It plays on the first launch only, and a save flag `story_seen` (ADR 0042's
  `progress` section) records that it has played. A **Story** entry replays it: in Settings, and in
  the Missions screen's header once missions ship.
- **No ads.** The story screen has no banner, interstitial or rewarded ad (CLAUDE.md's
  monetization rules allow a banner in menus, but this screen is the first impression).
- **Text and layout.** All text goes through `tr()` keys in the English table. It follows ADR 0015 at
  the six sizes: one column on the short side, with the picture above the text in portrait and
  beside it in landscape.
- **Reduced effects** (the saved switch): no camera move, pan or particles. Pictures change with a
  cut instead of a cross-fade.

### Option A: an animated sequence in the engine (25 to 35 s)
A scripted camera flies over a live Treadline map while the computer plays both sides. Three or four
text cards are laid over it: the place, Ironward, Facet, and the tagline with both emblems.
Storyboard stills: `a1-highland`, `a2-ironward`, `a3-clash`, `a4-clash-portrait`.
- **Length:** 25 to 35 s, at a fixed pace.
- **Assets:** everything exists (map, units, buildings, emblems, fonts, music). What is new is a
  director: camera keyframes, cards on a timeline, and scripted Commands for the key moments.
- **Cost on the phone:** it starts a real match, which means the match-start atlas bake (1.0 to
  1.4 s on the Pixel 9a, `atlas_bake_ms`) plus the scenario load. That wait comes after the menu is
  ready: the "deploying" card would show before the story. Then the sim, the AI and the view run at
  full match load. That is the heaviest case for web and for low-end Android, and the first launch
  is when the phone also imports and caches.
- **Reduced effects:** it falls back to still frames, which turns it into option B.
- **Production:** about 4 rows (the director, the sequence data, the first-launch hook, the cards).
  The risk is tuning: a computer-played match has to look good at fixed seconds. The director is the
  same one the video needs (rows V1 to V3), so A can be added later at little extra cost.

### Option B: story panels the player taps through (about 20 to 30 s, at the player's pace) — recommended
Four panels. Each has a picture from the real game in a frame, a title in the side's accent, and up
to 30 words. A tap moves to the next panel; page dots and "Tap to continue" show where you are.
Storyboard stills: `b1-panel-ironward` (landscape), `b2-panel-facet-portrait`, `b3-panel-choose`.

| # | Picture | Title | Text (draft, for Michael) |
| --- | --- | --- | --- |
| 1 | The highland from above: both bases, the fields between them | THE TREADLINE | High on a worn strip of highland lie the deep fields: oil and gas no one has reached yet. |
| 2 | Ironward's base: pumpjacks, flare stacks, tankers | IRONWARD | A long dry season has emptied Ironward's old wells. The deep fields lie beyond the Treadline, where Facet has raised its wind parks. |
| 3 | Facet's base: wind parks, sun fields, Swifts | FACET | One night the wind parks on the Treadline stopped turning. Facet sends its fastest crews up the highland to find out why. |
| 4 | The two forces meet, dimmed | THE TREADLINE IS WAITING | Oil and gas against wind and sun. Choose your side. Two buttons: IRONWARD and FACET. |

Panels 2 and 3 are shortened from ADR 0056's chapter hooks, so the story and the missions tell the
same thing. On panel 4, a side button opens the Missions screen on that side's chapter. Before
missions ship, it closes to the main menu, and so does Skip.
- **Motion:** in normal effects each picture pans and zooms slowly (about 3 % over 6 s) and pictures
  cross-fade in 250 ms (`fade_ms`, the boot intro's value). In reduced effects nothing moves and
  pictures cut.
- **Assets:** 4 pictures in two shapes (16:9 and 9:16), 8 PNGs in all, captured from the real game by
  a committed tool (row I2). The storyboard stills prove the tool works. The pictures would be a new
  kind of PNG asset, so this needs Michael's yes (question 4). The alternative is Figma AI paintings,
  which ADR 0051 already allows.
- **Cost on the phone:** one picture is loaded at a time (threaded; the next one is preloaded during
  the current panel). There is no sim, no bake and no AI. The PNGs are imported as lossy WebP at
  about 150 to 250 KB each, about 1.5 MB for all 8, which fits the web build and low-end Android.
- **Production:** 4 rows (C1, I1, I2, I3 below). The panel screen is an ordinary `MenuScreen` on
  ADR 0043's stack, so the back button, a phone turn and the safe area work as they do on every
  other menu screen.

### Option C: a live battle behind the main menu (no extra time)
The main menu's backdrop becomes a live, computer-played match on the Treadline, dimmed behind the
menu column. Three story captions cycle at the foot of the screen. No separate screen, nothing to
skip. Storyboard stills: `c1-live-menu`, `c2-live-menu-portrait`.
- **Length:** endless, as long as the menu is open.
- **Assets:** everything exists. It replaces ADR 0052's Figma AI backdrop and needs a change to that
  decision.
- **Cost on the phone:** a real match runs whenever the menu is open, including the atlas bake on
  each return from a match. It costs battery and heat on low-end phones, and it would compete with
  the menu banner for the frame budget. This is the costliest option to run.
- **Story:** captions only, which are easy to miss. It tells the conflict less clearly than A or B.
- **Production:** 3 rows, plus a fallback to the still backdrop with reduced effects and on weak
  devices.

### Recommendation: B
- **Michael's priorities:** B is the most robust and the easiest to use. It cannot lag or crash on a
  weak phone, it is read at the player's own pace, and it looks finished in both orientations.
- **Cost:** it is cheap to build and to keep. When a unit's or building's look changes, its pictures
  can be captured again with one command.
- **Shared tool:** row C1's capture tool also serves the video.
- **A later:** A can be added once the video rows exist and the first-launch numbers from the phone
  card are known. It would be "Watch the story" as an extra, not a replacement.
- **C:** C is not recommended, because of its battery and frame cost on the screen where players
  spend the most time.

## 2. Video for the store and social media
### What we make
| Video | Shape | Length | Where it goes |
| --- | --- | --- | --- |
| Promo | 16:9, 1920x1080, 30 fps | 45 s (30 to 60) | YouTube (AppCode ApS channel), linked as the Google Play promo video |
| Short "Ironward rolls in" | 9:16, 1080x1920 | 15 to 20 s | YouTube Shorts, Instagram Reels, TikTok |
| Short "Facet strikes back" | 9:16 | 15 to 20 s | same |
| Short "A base in 15 seconds" | 9:16 | 15 s | same (a time-lapse of a base being built) |

**Promo outline (45 s):**
1. 0 to 3 s: the AppCode ApS wordmark, unmodified, then the title TREADLINE.
2. 3 to 10 s: the highland, then the tagline card.
3. 10 to 25 s: building and harvesting on both sides (a fast cut, each shot 2 to 3 s).
4. 25 to 38 s: the armies meet; a superweapon (Deep Bore or Dusk Array).
5. 38 to 45 s: the end card with both emblems, TREADLINE, the tagline and the AppCode ApS wordmark.

Captions are burned in (most phones play social clips muted). The music is `battle.ogg` with the
`victory.ogg` sting at the end card, and the game's own sound effects are mixed under it.

**Portrait is captured natively.** The game supports portrait (ADR 0015), so the 9:16 clips are
rendered at 1080x1920, not cropped from 16:9.

### How we capture it (headless, reproducible)
1. **A demo script** (`.tres`, under `tools/capture/demos/`). It holds:
   - the scenario, the seed, and the seats (the computer on both, or scripted Commands for one);
   - Commands at fixed ticks, which go through `CommandQueue` like any player (CLAUDE.md rule 4),
     for the key moments: a superweapon, a push, a sell;
   - camera keyframes (tick, aim cell, zoom, easing);
   - overlay cards (tick range and a text key);
   - view flags (`reveal_enemies`, HUD on or off);
   - the shape: 16:9 or 9:16.
2. **The capture director** (`tools/capture/`, row C1, grown from the proof tool):
   - It loads `main.tscn`, sets `TickMode.SYNC` and seats the computer.
   - It plays the script and moves the camera.
   - It ticks the sim from the frame count (30 fps, so one tick every 2 frames at 15 Hz), never from
     the clock.
3. **Recording** (`scripts/capture-video.sh`, row V2):
   - It runs `xvfb-run -a godot --rendering-driver opengl3 --resolution <w>x<h> --write-movie
     <dir>/frame.png --fixed-fps 30 --path . <capture scene> -- --demo=<script>`.
   - The game's Compatibility renderer, the same one players see, writes PNG frames and a WAV of the
     game's sound.
   - The capture scene is started directly. It never goes through `boot.tscn`, so no consent form
     shows and no ad is requested.
4. **Reproducible.**
   - The run prints the sim's state hash at the last tick. A headless gdUnit4 test plays the same
     script without rendering and compares the hash with a golden, so the same script always gives
     the same match.
   - A change to the rules breaks the golden on purpose, and the script is checked again.
   - The pixels are not compared, because Mesa versions differ; the match is.
5. **Editing** (`scripts/make-video.sh`, row V2). It uses ffmpeg only:
   - it joins the cards and the clips;
   - it mixes the music with the game's WAV, ducked under the cards;
   - it normalises loudness to -14 LUFS;
   - it encodes H.264 High with yuv420p, at 1920x1080 or 1080x1920 and 30 fps.
6. **Where it runs.**
   - A GitHub Actions workflow `video.yml` (manual `workflow_dispatch`) renders the cuts and uploads
     them as an artifact. Capture is CPU-heavy (a few frames per second on llvmpipe for a full
     battle), so it does not run in a session, in line with CLAUDE.md's token budget.
   - A session renders at most a 5-second preview of one shot.
   - No MP4 is committed. `docs/store/video.md` records the demo script, the commit and the YouTube
     URL of each published video.

### Title cards and brand
- One card scene, `tools/capture/cards/`, is captured by the same Movie Maker run. It uses
  TREADLINE in Roboto Condensed, the tagline in Inter, the two emblems and the AppCode ApS wordmark
  from `assets/art/brand/`.
- The brand files are unmodified: white on the dark card, scaled only.
- No "free", price, rank or award claims (the same rules as the feature graphic), no device frames,
  and no Google Play badge (its brand rules are a separate matter).

### Only original content
- Every frame comes from our own game, our own cards and our own fonts. Every sound is from
  `tools/musgen`, `tools/sfxgen` or CC0/CC-BY files that are already credited.
- The unit voice lines (ADR 0057) may be heard where a unit answers an order in the clip. They are
  part of the game and are already marked AI-made.
- Nothing from another game, no stock footage, no third-party music. Before a video is uploaded,
  Michael watches the final file and the lead screens it against CLAUDE.md's Legal section.
- Music made in this repo carries no third-party rights, so YouTube's Content ID should have nothing
  to match it against.

### Google Play's promo video rules (checklist for row V5)
- A YouTube URL of a single video, public or unlisted, not age-restricted, with ads turned off on
  the video (YouTube monetisation off).
- Landscape recommended; the first seconds show the game, not a logo wall.

## 3. Narration or voice?
| Choice | What it means | Cost and risk |
| --- | --- | --- |
| **No voice, captions only** (recommended) | Story panels and video cards are text. Music and the game's own sound carry the mood. | None beyond the text. Text translates through `tr()`. Works muted, which is how most people watch phone video. |
| Captions plus a narrator | An AI narrator (ElevenLabs) reads the panels and the promo. | Needs an amendment to ADR 0057 (today: unit acknowledgements only) and Michael's yes. Every language needs new lines. The screening for sound-alike voices gets harder for a long narration. Michael hears every line. |
| A narrator only, no captions | Voice without text. | Fails for muted players and for accessibility. Not considered. |

**Recommendation: captions only.** It fits ADR 0056's "text only" for missions and ADR 0057's narrow
scope. The commanders stay text, as in the missions. A narrator can be added later with its own
ADR, once the text has proved itself.

## 4. Rows
Each row is one PR of under about 400 lines of production code (tests and fixtures do not count),
with tests. "Michael sees" is what the lead shows him before the merge.

| Row | What | Owner | Depends on | Size | Michael sees before merge |
| --- | --- | --- | --- | --- | --- |
| C0 | ADR 0058 "Splash, story intro and promo video": Michael's answers; amends ADR 0043 §1 and §2 (the splash), §4 (back in the story) and ADR 0052 §3 if the key art becomes the menu backdrop; a CLAUDE.md Legal line for captured PNGs if question 4 is A | architect | Michael's answers | docs | The ADR's "In short" |
| SP1 | Splash key art: three Figma AI variants on a square 2,048 px source composed for the safe square, both sides, no text. Michael picks one; it is screened, gets CREDITS rows, and is exported as `boot_splash.png` (1,280 px), the scene's WebP copy, an optional foreground layer and, if question 2b is yes, the menu backdrops | art-director | C0 | ~50 + PNGs | The three variants, then the chosen one under the crop check at the six sizes |
| SP2 | IntroPlayer v2: Cover layout identical to the boot splash's; title, bar and wordmark in the safe square; the progress-driven tank on the bar, the drift and flicker; static with reduced effects; open-out into the menu. Headless tests: the first frame matches the boot PNG's Cover maths at the six sizes, the tank's place equals `progress()`, and it never ends before the loads | touch-ux-dev | SP1 | ~300 | The splash on the web preview and the internal-testing build, both orientations |
| SP3 | `project.godot` (`boot_splash/stretch_mode` 4, the new image), the Android 12 system-splash background colour, the web shell's loading picture, a `splash_first_frame_ms` line beside `boot_ms` on the phone card; the old icon-layer intro art retires unless B is chosen | release-engineer | SP2 | ~100 | The first frame on the Pixel 9a and the low-end phone, with the phone card's numbers |
| C1 | Capture director core, `tools/capture/` (from the proof tool): the scenario, seats, SYNC, reveal, HUD off, camera keyframes, still mode (`--out`), the `--shape` switch; a headless test of the script loader | gameplay-dev | C0 | ~300 | Nothing (a tool) |
| I1 | `StoryScreen` (`game/ui/story/`), a `MenuScreen` with 4 panels from `data/story/story.tres` (picture paths, title and text keys, side accent), tap and back, Skip, dots, the pan and cross-fade with reduced-effects cuts, layout at the six sizes; fixture pictures in tests | touch-ux-dev | C0 (parallel to C1) | ~350 | Nothing yet (it ships with I2's pictures) |
| I2 | The 8 panel pictures (4 x 16:9 and 9:16) captured by C1 from story scripts, imported as lossy WebP, in `assets/art/story/`, with CREDITS rows and `scripts/gen-story.sh` | art-director | C1 | ~150 + PNGs | The 8 pictures and the panel texts |
| I3 | First launch and replay: the `story_seen` save flag, `MenuFlow` pushes the story over the ready main menu on first launch, "Story" in Settings (and in the Missions header when it exists), panel 4's side buttons, the `HOW_TO_PLAY.md` entry | touch-ux-dev | I1, I2 | ~150 | The first launch on the web preview, both orientations |
| V1 | Demo scripts: Commands at ticks, cards and camera keys in `.tres`; the golden-hash test (headless, no render) | gameplay-dev | C1 | ~300 | Nothing (a tool) |
| V2 | `scripts/capture-video.sh` (xvfb, Movie Maker, fixed fps, shape), `scripts/make-video.sh` (ffmpeg join, music mix, loudness, encodes) and `video.yml` (manual, artifact) | release-engineer | C1 (parallel to V1) | ~250 | A 10-second test render |
| V3 | Card scene: title, tagline, end card, captions; brand unmodified | art-director | C1 (parallel) | ~200 | The cards as stills |
| V4 | The cuts: the promo script (45 s, 16:9) and three shorts (9:16) as demo data; rendered by `video.yml` | art-director + ai-dev (staging the match) | V1, V2, V3 | ~150 data | The 4 MP4s from the workflow's artifact |
| V5 | `docs/store/video.md` (each video's script, commit and URL; the YouTube settings) and the Play checklist update; Michael uploads to YouTube and pastes the URL into Play | lead + Michael | V4 | docs | The upload itself |

Lanes that can run in parallel once C0 is merged: SP1, C1 and I1. SP2 follows SP1, and SP3 follows
SP2; the splash rows touch only `game/view/intro/`, `project.godot` and assets, so they run beside
the story and video rows. After C1: I2, V1, V2 and V3 together.
Then I3 and V4 together, then V5. I1 and I3 touch the menu stack, and I3 and V1 do not overlap, so
one read-only interaction review covers I1 and I3 (CLAUDE.md's token budget).

ROADMAP: no box today. C0 adds two acceptance criteria to Phase 7 (store): "story intro on first
launch, skippable, with a replay" and "Play promo video linked".

## 5. Questions for Michael
1. **Which splash?** A (a full-size still picture with a loading bar), B (a short in-engine animation
   on a plain background) or C (the picture with light motion: a slow drift, a flickering flare, and
   a tank that drives along the loading bar exactly as far as loading has come). **Recommended: C.**
   It gives both the full-size picture and the animation that fits the bar, never adds a wait, and
   costs about 1 MB. A real video file (Theora) is not recommended: it cannot follow the real
   loading, and decoding it slows the loading down on weak phones and on the web.
2. **The splash picture:**
   - (a) Where does it come from? **Recommended:** a new picture made with Figma's own AI (ADR 0051),
     with both sides and the Treadline between them, composed so it crops safely on every phone. It
     is screened against other games, and you pick from three variants. The alternative is a render
     of our own game or of our own 3D models.
   - (b) Should the same picture also become the main menu's backdrop? **Recommended: yes.** The
     splash then opens into the menu without a jump, and the game has one look from the first
     second.
3. **The story intro:** **Recommended:** B, four story panels the player taps through, shown on the
   first launch only, over the ready main menu, with Skip. "Story" in Settings and in the Missions
   screen shows it again. The alternatives are A (an animated sequence in the engine; it can come
   later as an extra) and C (a live battle behind the menu).
4. **Where do the story panels' pictures come from?** **Recommended:** captured from our own game by
   a tool in the repo, as PNG, so the intro and the store show the game the player gets. That is a
   new kind of asset and needs a line in CLAUDE.md's Legal section. The alternative is Figma AI
   paintings (already allowed, each one screened).
5. **Narration?** **Recommended: no voice, captions only.** A narrator would need an amendment to
   ADR 0057 (AI voices for unit acknowledgements only) and your ear on every line.
6. **The videos:** **Recommended:**
   - a 45 s promo of real gameplay only, opening with the AppCode ApS wordmark unmodified and ending
     with both emblems, TREADLINE and the tagline;
   - our own battle music, and no "free", price or rank claims;
   - three 15 to 20 s vertical shorts;
   - published as a public video on an AppCode ApS YouTube channel, with ads turned off on the
     video. You upload it (we never hold YouTube access) and paste the link into Play Console.
