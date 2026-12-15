# Plan: Splash, story intro and video

Date: 2026-11-29. Author: lane s17, on branch `claude/s17-intro-video-plan` (base `main` at
8a824744). Storyboard stills, splash mock-ups and start frames for AI video: branch
`claude/s17-intro-proof` (not for merge), folders `docs/proof/s17-intro/`, `splash/` and `video/`.

Status: **decided** (Michael, 2026-11-29, relayed by the lead at about 19:10Z, 19:20Z and 19:30Z).
The decision record is `docs/adr/0058-splash-intro-and-video.md` (row C0).
- The checks before AI generation are closed, except ElevenLabs' EEA/UK terms (section 5).
- Michael decided at 19:40Z that video is made in ElevenLabs' web app on Creator, and that only
  AI-made Figma images are uploaded; no © AppCode art.

It builds on ADR 0043 (boot intro and menu flow), ADR 0015 (portrait and landscape), ADR 0049 (the
Treadline restyle), ADR 0051 (Figma AI art), ADR 0052 (menu look v2), ADR 0053 (pre-rendered
terrain and buildings), ADR 0056 (missions: chapters, commanders, hooks) and ADR 0057 (AI voice
lines), which ADR 0058 amends.

## Michael's decisions (2026-11-29)
1. **Splash: C, the hybrid, with a normal loading bar and no tank.** His words: "C: Hybrid, men
   loading bare skal være en normal loading bar, ingen tank". Key art, a slow drift of about 2 %, a
   flare flicker and a plain bar that fills with the real load progress. With Reduced effects on it
   is the still picture (A).
2. **Splash picture: a new Figma AI key art**, **dawn** (variant ka3, picked at 20:15Z), with both
   sides and the Treadline between them,
   composed for the centre safe square. Michael picks from 3 variants. The same picture becomes the
   main menu's backdrop, so the open-out into the menu is seamless. ADR 0051's rules apply.
3. **Story intro: A, an animated sequence**, made with **ElevenLabs Image & Video**
   (image-to-video, models such as Veo 3.1 and Kling on his Creator plan; at 19:40Z: from Figma AI
   start frames only, made in the web app by Michael),
   with **Figma AI as the fallback** if ElevenLabs cannot deliver good-looking clips ("Ja, prøv
   ElevenLabs-video"). First launch only, with Skip; replay from Settings and Missions.
4. ~~A narrator voice in the intro~~ **Changed at 20:45Z: no narrator in the game.** The narrator
   (ElevenLabs Voice Design, the 5 approved lines) is only the 45 s promo's voice-over. The intro
   gets music plus short on-screen text.
5. **Promo: one 45 s promo and 3 vertical shorts.** It is mostly real gameplay mixed with clearly
   cinematic AI shots ("Reklamevideo må godt være en blanding af spillet og noget mere virkeligt").
   Nothing may be misrepresented. Our own music; the wordmark unmodified. Michael uploads them to
   YouTube himself.
6. **Key art B (20:45Z):** `ka3b-dawn-centred` (Figma node 24:2) under Cover, with the title moved up
   into the sky band.
7. **Music from ElevenLabs Music (20:45Z):** one driving track under the intro that flows seamlessly
   into the main menu. Heavy industrial and electronic rock, hard punchy drums, a distorted synth
   bass, a mid-tempo march at about 120 to 135 BPM, a menacing military mood. Michael's reference
   was another game's music, so **the prompts name no game, studio, composer, track or artist**, and
   every result is screened for resemblance. It replaces `menu.ogg` later, through MusicDeck. Section
   6 and ADR 0058 §9 have the details.
8. **No AI video in the game (after his web test clip, 2026-11-29):** the intro becomes stills
   with pan and zoom under v1; AI video stays a promo-only option on his go for the credits.
   ElevenLabs credits are frozen until the lead says so.

## Goal
Michael, 2026-11-29: a lane that owns the game's intro and video.
1. **A story intro in the game.** A short opening that sets up the conflict between Ironward (oil
   and gas) and Facet (wind and sun) after the boot intro. It never makes the player wait.
2. **Video for the store and social media.** A Google Play promo video (a YouTube link, 30 to 60 s)
   and short vertical clips, made mostly from real gameplay that we capture ourselves, with short
   cinematic AI shots (decision 5).
3. **A better splash** (Michael, 2026-11-29, about 18:40Z): "Der skal også kigges på splash screen
   til spillet. Den er ikke for god. Måske et full size billede eller en meget kort animationsvideo
   der passer med loading bar?" That is: a full-size picture, or a very short animation that fits
   the loading bar. See section 0.
4. **A narrator for the promo** (decision 4) and **new music** for the intro and the menu
   (decision 7).

Scope guard (to the lead's follow-up list, not these rows): voiced commanders or mission radio (ADR
0056 stays "text only"), a mission-briefing cutscene per mission, a composed theme for the video,
translated captions and narration, an App Store preview video (iOS comes later), paid ads made from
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
- **Capture tools that already work.** `tools/capture/guide_shots.gd` and `walls_capture.gd` run the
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

Where the art comes from (decided: Figma AI, decision 2):
- **Figma's own AI under ADR 0051** (decided). A picture composed for the splash: Ironward's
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


### Option C: hybrid, key art with light motion — DECIDED (with a plain bar, no tank)
It is A's picture with motion that costs little. The tank of the mock-ups is **dropped** (Michael:
"ingen tank"):
- the picture drifts about 2 % sideways over the load (a slow parallax; with a separate foreground
  cut-out, two layers);
- a flare flickers;
- a **plain loading bar** in the safe square fills with the real load progress (from Ironward orange
  to Facet cyan, as in the A mock-ups).
Mock-ups: `s-c-hybrid-wide-00`, `-30`, `-85` and `s-c-hybrid-tall-*` show the drift; ignore their tank.
- **Size:**
  - A's PNG (about 0.9 to 1.3 MB);
  - a foreground layer if parallax is wanted (about 0.2 to 0.4 MB as an imported WebP; the scene's
    copy of the art can be WebP, measured at about 30 to 40 KB at 80 % quality).
- **First frame:** the same as A. The boot PNG is the first frame with the drift at 0 and an empty
  bar.
- **Hand-over to the menu:** the key art is also the main menu's backdrop (decision 2), so the
  open-out is seamless: the title moves to the menu's logo spot and the bar fades.
- **Reduced effects:** no drift and no flicker; it looks exactly like A.
- **Rows:** SP1, SP2 and SP3 (below).

### Decided: C with a plain bar
**Note (SP1's first variants, 2026-11-29):** Figma AI placed the two camps at the image's edges, not
in its central third. Under Cover, portrait then loses both sides. Godot's **Keep Width** stretch
(mode 2) fixes this without a new picture:
- in landscape it crops like Cover;
- in portrait it shows the whole width, with the splash colour above and below and the art's edges
  faded into it.
Mock-ups: `docs/proof/s17-intro/keyart/` on the proof branch. Michael picked **dawn** (20:15Z).
`keyart/dawn-options/compare.png` sets two versions side by side:
- A: ka3 with Keep Width;
- B: one centred regeneration, ka3b (node 24:2), under Cover.
The lane's pick is B, which is full-screen in portrait. SP2 builds whichever one Michael confirms.
Michael chose C without the tank (decision 1). It answers his "full size billede" and his "animation
der passer med loading bar": the picture gives the first impression, the drift and flicker give life,
and the plain bar shows the real progress. It has no video decoding and no wait, it becomes A with
Reduced effects, and it costs about 1 MB more than today.

## 1. Story intro: still pictures with pan and zoom under v1 (decision 8 below; ADR 0058 §3)

**Changed on 2026-11-29 after Michael's web test clip:** "det er fint, men jeg syntes det fylder for
meget" (fine, but it takes up too much: size and credits).
- There is no AI video in the game. The intro is about five stills with a slow pan and zoom (Ken
  Burns), drawn by the engine, under the intro section of v1, with short on-screen text.
- The pictures are the dawn key art, the splash and Figma AI pictures (`intro-start-01` exists).
  There are no new ElevenLabs Image & Video generations.
- AI video is only a promo option, at most 9 s, and only on Michael's go for the credits.
- The shot list below still holds as the picture list. Each "start frame" is now the still itself,
  and the "motion" column becomes the pan or zoom direction. The Theora and AI-clip parts of this
  section are superseded.
### What the player sees
On the first launch, once the main menu is loaded and ready behind it, a 30 to 40 s sequence plays:
five shots of 6 to 8 s, each made by ElevenLabs Image & Video from a **Figma AI start frame**
(image-to-video), with the new ElevenLabs music (decision 7), short on-screen text, and an end card
drawn by the game. There is no speaker (decision 4).
**No © AppCode art goes to ElevenLabs** (Michael, 2026-11-29): the start frames are Figma AI
pictures in the game's palette and subjects, not game stills. The first one is on the proof branch
(`docs/proof/s17-intro/video/intro-start-01-figma-1920.png`, with Michael's test recipe).

| # | Start frame (Figma AI, 1920x1080) | Motion (prompt describes motion only) | On-screen text (from the approved lines) |
| --- | --- | --- | --- |
| 1 | Both camps on the plateau at dawn (`intro-start-01`, made) | slow push-in at dawn, mist over the ridge | 1 |
| 2 | Ironward's camp close up | flare stacks burn, tankers roll out | 2 |
| 3 | Facet's wind park close up | wind turbines turn, a scout column leaves | 3 |
| 4 | The two columns meeting | dust, the columns close in | 4 |
| 5 | Wide shot, both sides | slow pull-back; it ends on the in-engine end card: TREADLINE, both emblems, the tagline | 5 |

- **Our look through the prompts:** each Figma AI start frame shows the game's subjects (pumpjacks,
  flare stacks, gas spheres, wind turbines, solar fields, olive carriers with orange panels, white and
  blue-grey carriers). The video prompt asks the model to keep the image's style and camera. No
  prompt names a game, film, studio or brand.
- **No text in AI output.** AI video garbles letters, so the title, the captions and the emblems are
  drawn by the game over the video, never generated.
- **Fallback (decision 3):** if a shot does not look good after two tries, it is made with Figma AI
  instead: a still from Figma AI, moved with a slow pan in the engine.

### Rules
- **Never blocks.** ADR 0043's boot intro and splash add no time; the sequence starts only when the
  main menu is ready, and it is pushed over the menu as a screen on ADR 0043's stack.
- **Skippable everywhere.** A Skip chip (48 dp) in the safe area's top end; Android's back button
  skips (ADR 0043 §4 gets a row).
- **Plays once.** The save flag `intro_seen` (ADR 0042's `progress` section). An **Intro** entry
  replays it in Settings, and in the Missions screen's header once missions ship.
- **No ads** on this screen.
- **Portrait and landscape (ADR 0015):** the video is 16:9. In portrait it is letterboxed in the
  middle, and the captions sit in the band under it; in landscape the captions sit on a scrim at the
  foot. A turn keeps the playback position.
- **Reduced effects:** the video is the content, so it still plays on a replay; the setting cannot
  be known on the very first launch anyway. With Reduced effects on, the Intro entry offers a still
  version: the five start frames with the on-screen text, cut, no motion.
- **Audio:** music only (decision 7). The intro section of the new track plays on the `Music` bus as
  a separate stream, so the volume slider works. It flows into the track's loop section when the main
  menu shows, with no cut. The video file carries no audio, and the on-screen text is timed against
  the music.

### How it ships, and what it costs
- **Format:** Godot's built-in video is Theora (`.ogv`), decoded in software on the CPU. Here that is
  fine: the menu is already loaded, so no loading competes with it. The master is encoded once by
  ffmpeg (`libtheora` is in this image) at 1280x720, 24 or 30 fps.
- **Size (estimate, row I4 measures it):** at about 1.5 to 2 Mbit/s, 36 s is about 7 to 9 MB, plus
  the narration as Ogg Vorbis (about 0.3 MB). That is the biggest single cost of this plan, both in
  the APK and in the web download. If it is too much, 960x540 at about 1.2 Mbit/s is about 5 MB.
- **Web:** row I5 checks that the web export plays Theora smoothly on a phone. If it does not, the
  web preview shows the still version.
- **Low-end Android:** 720p Theora on the gate phone is checked in I5 (the phone card); 540p is the
  fallback.

## 2. Video for the store and social media
### What we make
| Video | Shape | Length | Where it goes |
| --- | --- | --- | --- |
| Promo | 16:9, 1920x1080, 30 fps | 45 s (30 to 60) | YouTube (AppCode ApS channel), linked as the Google Play promo video |
| Short "Ironward rolls in" | 9:16, 1080x1920 | 15 to 20 s | YouTube Shorts, Instagram Reels, TikTok |
| Short "Facet strikes back" | 9:16 | 15 to 20 s | same |
| Short "A base in 15 seconds" | 9:16 | 15 s | same (a time-lapse of a base being built) |

**Promo outline (45 s): at least 80 % gameplay (Google Play's text, ADR 0058 §6 and §8):**
1. 0 to 1 s: the AppCode ApS wordmark, unmodified.
2. 1 to 15 s: real gameplay from the first second, building and harvesting on both sides (a fast
   cut, each shot 2 to 3 s). The game draws TREADLINE over it from 1 to 4 s.
3. 15 to 18 s: **AI shot**, oil derricks and flare stacks against a ridge of wind turbines.
4. 18 to 33 s: real gameplay, the armies meet.
5. 33 to 36 s: **AI shot**, a column of tracked vehicles moving through dust (no combat).
6. 36 to 43 s: real gameplay, a superweapon (Deep Bore or Dusk Array). The tagline is drawn over it
   from 40 s.
7. 43 to 45 s: the end card (game-drawn): both emblems, TREADLINE and the wordmark.

| Part | Seconds | Share |
| --- | --- | --- |
| Real gameplay, with titles and captions drawn over it | 36 | 80 % |
| AI shots (never the opening; between gameplay cuts) | 6 | 13 % |
| Wordmark and end card | 3 | 7 % |

**The Play policy guard** (from Google's text, quoted in ADR 0058 §8):
- At least 80 % of every video is real gameplay; logos, the end card and AI shots together are at
  most 20 % (9 s in the promo). Gameplay starts within the first 10 s, and an AI shot is never the
  opening.
- No AI shot shows a feature, unit, building or scene that is not in the game. It shows only things
  the game has: derricks, pumpjacks and flare stacks, wind turbines and sun fields, tanks and
  tankers, the highland. No naval units, no cities, no close-ups of faces, no destruction on a scale
  the game does not have. **No graphic violence** in any shot.
- The AI shots are image-to-video from Figma AI start frames only (never our game art), prompted
  for the game's subjects and colours: olive with orange panels, white with blue-grey.
- Each AI shot has a provenance row marked AI-made: model, prompt, the Figma AI start frame, seed,
  date and credits. It is screened against other games and films, and Michael approves it before
  the cut. Nothing claims an AI shot is hand-made.
- **Shorts (20 s):** gameplay from the first second, at least 16 s of gameplay, at most 2 s of AI
  and at most 2 s of end card.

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
   - A change to the rules breaks the golden on purpose. Like the smoke triples, the sim PR re-pins
     it headless (the test's failure message names the command); the capture lane watches the
     script's stills again before each recording, not on every re-pin (lead, 2026-11-30).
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
- Every frame comes from our own game, our own cards and fonts, or an approved AI shot under ADR
  0058. Every sound is from `tools/musgen`, `tools/sfxgen` or CC0/CC-BY files that are already
  credited; the AI shots are generated without sound.
- The unit voice lines (ADR 0057) may be heard where a unit answers an order in the clip. They are
  part of the game and are already marked AI-made.
- Nothing from another game, no stock footage, no third-party music. Before a video is uploaded,
  Michael watches the final file and the lead screens it against CLAUDE.md's Legal section.
- Music made in this repo carries no third-party rights, so YouTube's Content ID should have nothing
  to match it against.

### Google Play's promo video rules (checklist for row V5; quoted in ADR 0058 §8)
- YouTube: ads off ("Disable ads for your video to be shown on Google Play"), public or unlisted
  (never private), not age-restricted, embeddable on Google Play.
- At least 80 % "representative of the user experience"; the game within the first 10 s;
  pre-rendered footage only "accessory to and supportive of the actual in-game experience".
- Captions ("Use captions for preview videos"); the first 30 s may autoplay muted, so they must make
  sense without sound.
- No graphic violence; the video reflects the app's actual experience (Metadata policy).

## 3. Narrator (decided at 20:45Z: the promo video only, never in the game)
### The lines (APPROVED by Michael, 2026-11-29 20:15Z; locked)
Five lines, about 70 words, about 30 s at a calm pace. They follow ADR 0056's chapter hooks, neither
side is the villain, and the last line is the tagline. They are original and short, and no line is a
known line from another game or film (screened from what is widely known; the lead screens again).

1. "High above the valleys runs the Treadline: a worn strip of highland, and under it, the deep
   fields."
2. "Ironward came for the oil and the gas. Their old wells are running dry, and the deep fields are
   all they have left."
3. "Facet came with the wind and the sun. Their turbines turn on every ridge, and the grid lives on
   them."
4. "Now the turbines stand still, the drills come closer, and neither side will turn back."
5. "Oil and gas against wind and sun. Choose your side."

The captions are the same text, as `tr()` keys (`intro.line.1` to `.5`), timed against the
narration in `data/intro/intro.tres`.

Any change to these words needs Michael's yes again.

### Voice Design brief (ElevenLabs Voice Design; never the Voice Library, a clone or a sound-alike)
- **Prompt (for Voice Design):** "A calm, low, middle-aged narrator with a neutral English accent
  that does not place him in any country or region. Measured documentary pace, warm but serious, a
  little gravel in the voice, very clear diction. Understated, not a movie-trailer voice. Studio
  quality, no background noise."
- **Rules:** no accent of a real region, no actor, no imitation of a real person or of any game's
  narrator. The prompt names no person, game, film or studio. Michael hears the 3 Voice Design
  previews and picks one; then he hears every line before merge (ADR 0057 §4 rules, via
  `tools/voicegen/`, never in CI).
- **The previews exist** (2026-11-29): `docs/proof/s17-intro/narrator/` on the proof branch has three
  Voice Design voices reading lines 1 and 5 (seed 58). Michael picks one.
- **The narrator is not a commander.** Ada Ferrow and Teo Saarel stay text (ADR 0056 §15).

## 4. Rows
Each row is one PR of under about 400 lines of production code (tests and fixtures do not count),
with tests. "Michael sees" is what the lead shows him before the merge.

| Row | What | Owner | Depends on | Size | Michael sees before merge |
| --- | --- | --- | --- | --- | --- |
| C0 | ADR 0058 (this branch): Michael's decisions; amends ADR 0057 (narrator, ElevenLabs Image & Video), ADR 0043 §1, §2 and §4, ADR 0052 §3 (the key art becomes the backdrop); the CLAUDE.md Legal sentence | lead (architect) | decisions | docs | The ADR's "In short" |
| SP1 | Splash key art: three Figma AI variants on a square source composed for the safe square, both sides, no text. Michael picks one; it is screened and gets CREDITS rows, and it is exported as `boot_splash.png` (1,280 px), the scene's WebP copy, an optional foreground layer and the menu backdrops (wide and tall) | art-director | C0 | ~50 + PNGs | The three variants, then the chosen one under the crop check at the six sizes |
| SP2 | IntroPlayer v2: Cover layout identical to the boot splash's; title, plain bar and wordmark in the safe square; the 2 % drift and the flare flicker; still with reduced effects; the open-out into the menu over the same picture. Headless tests: the first frame matches the boot PNG's Cover maths at the six sizes, the bar's fill equals `progress()`, and it never ends before the loads | touch-ux-dev | SP1 | ~300 | The splash on the web preview and the internal-testing build, both orientations |
| SP3 | `project.godot` (`boot_splash/stretch_mode` 4, the new image), the Android 12 system-splash background colour, the web shell's loading picture, a `splash_first_frame_ms` line beside `boot_ms` on the phone card; the icon-layer intro art retires | release-engineer | SP2 | ~100 | The first frame on the Pixel 9a and the low-end phone, with the phone card's numbers |
| C1 | Capture director core, `tools/capture/` (from the proof tool): the scenario, seats, SYNC, reveal, HUD off, camera keyframes, still mode (`--out`), the `--shape` switch; a headless test of the script loader | gameplay-dev | C0 | ~300 | Nothing (a tool) |
| I1 | **Closed (Michael, 2026-12-03): the intro uses the one picture there is, `intro-start-01`; no more Figma AI pictures are made for it. I4 carries the picture and its CREDITS row.** Was: The intro's five pictures: the dawn key art, the splash and Figma AI pictures at 1920x1080 (ADR 0051 rules, a CREDITS row each, screened). `intro-start-01` exists on the proof branch | art-director | C0 | PNGs + CREDITS | The five pictures |
| I2 | ~~The five AI clips~~ **Dropped (decision 8 above; ADR 0058 decision 10): no AI video in the game.** Michael's web test clip (Veo 3.1) was fine but too heavy in size and credits | — | — | — | — |
| M1 | Music: 3 ElevenLabs Music previews of 84 s (proof branch `docs/proof/s17-intro/music/`). **Michael picked `music-v1`** (20:55Z): the industrial march at 125 BPM, seed 1251, Song-Id XCipx9qGe3MKF9140KDN. **He screened all three by ear for resemblance to known game music on 2026-11-29, and v1 passed.** Next: the CREDITS row with the release-gate text (ADR 0058 §8 check 6, §9) lands with M2 | lead | ADR 0058 §9 | audio + CREDITS | Done: the pick |
| R1 | Music release gate (ADR 0058 §8 check 6): a `music_licence` field in the music manifest (`creator-dev` now); a release checklist item in `docs/store/play-console-checklist.md`; a step in the release workflow that refuses a build whose manifest says `creator-dev`; a test that the step exists | release-engineer | M2 | v1 in the game: `assets/audio/music/` as Ogg Vorbis (the musgen encoding: libvorbis, `-q:a 3`, stereo). It plays intro 0 to 20 s under the intro and splash, then Main, then the gapless Loop for the menu, as one stream with `loop_offset` at a bar-exact loop start and the file trimmed to the matching bar end. A test pins the loop offset, the length and the bar grid; the seam is checked by ear. It replaces `menu.ogg` in `AudioSettings.music_tracks` for the menu. CREDITS row (AI-made with ElevenLabs Music, the gate text) and a music manifest with `music_licence: creator-dev` | touch-ux-dev (lane s17) | M1 | ~120 | The intro and menu with the music on the web preview, or a short screen capture |
| M3 | **Michael keeps all 12 (21:05Z; heard and screened on 2026-11-29), at Ogg q0.** The asset PR: the 12 q0 Oggs trimmed to bar-exact loops (each seam tested), CREDITS rows with the gate text, the manifest flag, the catalogue (ids and paths in "Agreed music assets" below). Made: 12 in-match tracks in v1's style (Michael, 20:55Z: "lav mere musik som dette til inde i selve spillet, lav 12 forskellige numre man kan vælge imellem inde i spillet i forskellige hastigheder og beats som passer til spillet", i.e. 12 different tracks to choose from in the game, at different tempos and beats). ElevenLabs Music under the same rules: the plan guard, no names, instrumental, development use, the release gate. Each is about 2:00, with a 4-bar intro and a loop of whole bars (the loop points are stated). Tempos run from 90 to 152 BPM: a slow tense build, a mid march, driving rock, fast action, an electronic pulse, a heavy stomp and a dark ambient-percussive track. Proof first (`docs/proof/s17-intro/music/game/`), with a README of title, BPM, feel, loop points, LUFS and seed. Size budget about 1 MB per track, reported before anything goes into `assets/` | lead | M1 | audio | Every track, by ear, including the resemblance screen |
| M4 | In-match music picker: Settings gets a list of the M3 tracks that Michael approves, with "Shuffle" as the default. The choice is saved in the prefs (ADR 0042 `settings`) and played through MusicDeck in matches. `HOW_TO_PLAY.md` gets an entry, since it is a player-facing setting | touch-ux-dev (another lane) | M2, M3's approved tracks | ~250 | The picker on the web preview, both orientations |
| M2 | MusicDeck: the picked track replaces `menu.ogg`. Its intro section plays under the intro film, and its loop section loops in the menu, joined with no gap | touch-ux-dev | M1, I5 | ~150 | The intro flowing into the menu on the web preview |
| I3 | ~~The narrator in the game~~ **Moved to V4** (decision 4): the promo's voice-over. The voice pick and the 5 lines through `tools/voicegen/` happen when the promo is made | — | — | — | — |
| I4 | The intro data (since I1 closed on 2026-12-03, it also adds `intro-start-01` and its CREDITS row): `data/intro/intro.tres` (for each picture: the path, the hold time, the pan or zoom from and to, and the on-screen text and its time, against v1's intro section), pictures imported as lossy WebP, size report | touch-ux-dev | I1, M2 | ~100 | The timing, as a preview on the web build |
| I5 | `IntroScreen` (`game/ui/intro/`): the stills with pan and zoom tweens and cross-fades, the on-screen text, Skip, back, both orientations (Cover crop, text in the safe area), still and cut with Reduced effects; the `intro_seen` flag, the first-launch push over the ready menu, the Intro entry in Settings and Missions; the `HOW_TO_PLAY.md` entry. The music is v1, already playing from the splash (M2) | touch-ux-dev | I4 | ~300 | The first launch on the web preview, both orientations |
| V1 | Demo scripts: Commands at ticks, cards and camera keys in `.tres`; the golden-hash test (headless, no render) | gameplay-dev | C1 | ~300 | Nothing (a tool) |
| V2 | **Built (branch `claude/v2-video-scripts`, 2026-12-15).** `scripts/capture-video.sh` (xvfb, Movie Maker, fixed fps, shape wide, tall or square; Movie Maker records at the window size, so the script writes a temporary `override.cfg`), `scripts/make-video.sh` (ffmpeg join, music mix, loudness to -14 LUFS, H.264 encodes) and `video.yml` (manual, artifact); offline test `scripts/ci/test-video-scripts.sh` in ci.yml's checks job | release-engineer | C1 (parallel to V1) | ~250 | A 10-second test render |
| V3 | **Built (branch `claude/v3-video-cards`, 2026-12-15; stills on `claude/v3-cards-shots`).** Card scene (`tools/capture/cards/`: `VideoCard`, `CardLayer`, wired into the capture director through `DemoScript.video_cards`): wordmark, title, tagline, end card, captions; brand unmodified | art-director | C1 (parallel) | ~200 | The cards as stills |
| V4 | The cuts: the promo script (45 s, 16:9) and three shorts (9:16) as demo data, plus the promo's narrator voice-over (Michael picks v1, v2 or v3 then; the 5 approved lines through `tools/voicegen/`; he hears every line), plus the AI shots (made like I2: 6 s in the promo and at most 2 s per short, under the 80 % guard); rendered by `video.yml` | art-director + ai-dev (staging the match) | V1, V2, V3 | ~150 data | Every AI shot, then the 4 MP4s |
| V5 | `docs/store/video.md` (each video's script, commit, AI shots and URL; the YouTube settings) and the Play checklist update with the quoted policy; Michael uploads to YouTube and pastes the URL into Play | lead + Michael | V4 | docs | The upload itself |

### Agreed music assets and ids (2026-11-29; M4 builds against these)
- **Michael's decisions (21:05Z):** he keeps **all 12** in-match tracks (t01 to t12), having heard and
  screened them for resemblance to known game music on 2026-11-29. Encoding: **Ogg Vorbis `-q:a 0`**
  for the 12 (about 1 MB each, about 12 MB in all). The menu and intro track v1 stays at **`-q:a 3`**.
- **The menu and intro track (M2):**
  - `assets/audio/music/menu_theme.ogg` (v1, q3) under the existing track id `menu` in
    `data/audio_settings.tres` `music_tracks`;
  - its import sets `loop=true` and `loop_offset` to the bar-exact loop start;
  - `menu.ogg` (musgen) stays in the repository for `gen-music.sh --check` but is no longer
    referenced.
- **The 12 in-match tracks (M3), in s18's shape (2026-11-29, branch `claude/m4-music-picker`):**
  - `data/music/match_tracks.tres` is a `MusicCatalog` (`game/view/audio/MusicCatalog.gd`:
    `tracks: Array[MusicTrackDef]`, `shuffle_loops: int = 1`). s18 defines it, with the 12 entries
    (id, plain English title, path, BPM, `loop_start_ms`).
  - M3 only drops the q0 files at `assets/audio/music/match/<slug>.ogg`, each trimmed to a measured
    bar end, and corrects each `loop_start_ms` to the measured value. The loop runs to the end of
    the file.
  - The catalog loads by path and sets `loop` and `loop_offset` in code, so there is no
    `music_tracks` entry, no import loop flag and no title key.
- **Provenance and the release gate:**
  - `tools/elevenmusic/manifest.json` has one entry per shipped file: file, id, Song-Id, seed, model,
    request JSON, loop points, encoding, date, plan tier, Michael's screen date, and
    **`music_licence: "creator-dev"`** (row R1's release check refuses it);
  - the request JSONs sit beside it in `tools/elevenmusic/requests/`;
  - `tools/` is outside the export.
- **CREDITS:** one row per file, marked "AI-made with ElevenLabs Music (paid plan, commercial
  licence), no copyright claimed by AppCode ApS", with the release-gate text of ADR 0058 §9.
- **M4** (the picker, lane s18) reads `MusicCatalog`. It offers "Shuffle" (the default) or
  one track id, saves the choice in ADR 0042's `settings` section, and asks MusicDeck for the id in
  matches. Today's in-match `battle` id (musgen) stays as the fallback until M4 lands.

| Track id | Proof file | Asset path | (title key, not used) | Title (English) | BPM | Feel |
| --- | --- | --- | --- | --- | --- | --- |
| `match_cold_derricks` | t01 | `assets/audio/music/match/cold_derricks.ogg` | `music.track.cold_derricks` | Cold Derricks | 95 | slow tense build |
| `match_dust_line` | t02 | `assets/audio/music/match/dust_line.ogg` | `music.track.dust_line` | Dust Line | 100 | slow tense, sparse |
| `match_iron_march` | t03 | `assets/audio/music/match/iron_march.ogg` | `music.track.iron_march` | Iron March | 115 | mid march |
| `match_grid_down` | t04 | `assets/audio/music/match/grid_down.ogg` | `music.track.grid_down` | Grid Down | 120 | mid march, electronic |
| `match_ridge_assault` | t05 | `assets/audio/music/match/ridge_assault.ogg` | `music.track.ridge_assault` | Ridge Assault | 132 | driving rock |
| `match_flare_stack` | t06 | `assets/audio/music/match/flare_stack.ogg` | `music.track.flare_stack` | Flare Stack | 138 | driving rock, industrial |
| `match_breach_point` | t07 | `assets/audio/music/match/breach_point.ogg` | `music.track.breach_point` | Breach Point | 148 | fast action |
| `match_overcharge` | t08 | `assets/audio/music/match/overcharge.ogg` | `music.track.overcharge` | Overcharge | 152 | fast action, electronic |
| `match_turbine_pulse` | t09 | `assets/audio/music/match/turbine_pulse.ogg` | `music.track.turbine_pulse` | Turbine Pulse | 124 | electronic pulse |
| `match_pumpjack_stomp` | t10 | `assets/audio/music/match/pumpjack_stomp.ogg` | `music.track.pumpjack_stomp` | Pumpjack Stomp | 105 | heavy stomp |
| `match_low_pressure` | t11 | `assets/audio/music/match/low_pressure.ogg` | `music.track.low_pressure` | Low Pressure | 90 | dark ambient-percussive, quiet phases |
| `match_last_reserve` | t12 | `assets/audio/music/match/last_reserve.ogg` | `music.track.last_reserve` | Last Reserve | 140 | heavy industrial, climax |


Order: C0 first. Then SP1, C1, I1 and M1 run in parallel. SP2 follows SP1,
SP3 follows SP2. After C1: I1, V1, V2 and V3 together. Only ElevenLabs' EEA/UK terms are still open (section 5).
I5 and the menu backdrop change of SP2 both touch the menu, so one read-only interaction review
covers them (CLAUDE.md's token budget).

ROADMAP: no box today. C0 adds three acceptance criteria to Phase 7 (store): "new splash with key
art and a real loading bar", "intro on first launch, skippable, with a replay" and "Play promo video
linked".

## 5. Open checks (before any AI generation)
1. ~~ElevenLabs video plan~~ **Decided (Michael, 19:40Z):** Creator, no Pro. Michael makes the
   clips in the web app and reads the cost before each one. The API (`/v1/flows/video`, HTTP 402 on
   Creator) is not used.
2. ~~Google's Veo terms~~ **Closed (2026-11-29):** quoted in ADR 0058 §8.1. The lead read the
   Generative AI Prohibited Use Policy. The Gemini API terms bind API customers, which we are not,
   since we use Veo through ElevenLabs (the lead's reading). Veo 3.1 may be used, and every clip is
   marked AI-made.
3. ~~Google Play's preview-video policy~~ **Closed (2026-11-29):** quoted in ADR 0058 §8.2 and applied
   above: 80 % gameplay, gameplay in the first 10 s, no graphic violence, captions.
4. ~~ElevenLabs' licence to our content~~ **Decided (Michael, 19:40Z):** Terms §4(d) are accepted
   for AI-made inputs only. No © AppCode art (game stills, artgen or prerender output, brand files)
   is uploaded. Start frames are Figma AI pictures. Narrator text input stays allowed.
5. **ElevenLabs' EEA/UK terms** (https://elevenlabs.io/terms-of-use-eu): still to be read, since AppCode
   ApS is Danish (ADR 0058 §8.5).
