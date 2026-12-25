# rts-mobile

Original mobile real-time strategy game: base building, harvesting, tank battles.
Android first, iOS later. Free to play, funded by ads. Open source (MIT code).
Owner: AppCode ApS (Michael). Talk to Michael in Danish; write code, comments,
commits and PR text in English.

Source of truth: this file for rules, `docs/GDD.md` for game design,
`docs/ROADMAP.md` for phases and acceptance criteria, `docs/adr/` for decisions.

## Stack (change only via a new ADR)
- Godot **4.7.x** (pinned: 4.7.2), GDScript 2.0 with **static typing everywhere**. C++17 only
  for the sim's hot-phase kernels in `native/sim_kernels/` (GDExtension, godot-cpp pinned, ADR
  0013), each with a GDScript twin in `game/sim/` that stays the reference and the web path.
  No C#.
- Renderer: **Compatibility** (required for web export and low-end Android).
  Bake tool only: `tools/prerender/` renders terrain and building sprites with Godot Forward+ under
  xvfb and pinned Mesa lavapipe; the committed PNGs ship, the game never renders 3D (ADR 0053).
- 2D isometric (dimetric 2:1, ADR 0023): the sim keeps its square grid and only the view projects;
  landscape and portrait (ADR 0015; the Android build follows the phone's sensor, the web preview
  turns with the phone). Base size 1280x720, stretch mode `canvas_items`, aspect `expand`.
- Tests: gdUnit4 in `tests/`, plus a CI-only C++ sanitizer harness in
  `native/sim_kernels/sanitizer/` (ADR 0013 §10). Format/lint: gdtoolkit 4 (`gdformat`,
  `gdlint`). C++: `clang-format` 20.1.8, pinned in `scripts/ci/check-cpp-format.sh`
  (`native/sim_kernels/.clang-format`).
- Ads: Poing Studios godot-admob plugin (Android + iOS) behind `game/ads/AdService.gd`.

## Commands
- `bash scripts/verify.sh` - full check (format, lint, import, tests, sim smoke). Run once per PR head,
  right before the push (see Token budget).
- `bash scripts/build-native.sh` - builds the C++ kernels (scons 4.9.1, g++, binutils; the NDK for Android: CI, or a cloud session after `bash scripts/cloud/install-android.sh`).
  verify.sh runs it first and checks the C++ format with the pinned clang-format.
- `bash scripts/run-tests.sh` - gdUnit4 only.
- `bash scripts/run-sim-smoke.sh --matches N` - headless AI-vs-AI matches with fixed seeds (balance runs: GitHub Actions only).
- `bash scripts/export-web.sh` - web build for the phone preview.
- `bash scripts/export-android.sh` - Android debug APK (CI, or a cloud session after `bash scripts/cloud/install-android.sh`; without the SDK it exits 4).
- `bash scripts/release/build-play.sh --channel internal --no-sign` - the Play bundle on Michael's Mac, unsigned, for checks. Only Michael runs it without `--no-sign`.
Phase 0 created `run-tests.sh`, `run-sim-smoke.sh` and `export-web.sh`, Phase 1 `export-android.sh`;
keep their flags stable because CI and skills call them.

## Layout
```
game/sim/    deterministic simulation: pure GDScript, no Node, no rendering, no time
game/core/   Node-side services (autoloads DetRng and CommandQueue, plus MatchRunner); no game rules
game/view/   presentation: sprites, interpolation, effects, camera
game/input/  touch gestures -> Command objects
game/ui/     HUD, build panel (the band in portrait), menus
game/ai/     opponent AI (issues Commands like a player)
game/ads/    AdService + consent
game/meta/   progression, save data
native/      C++ sim kernels (GDExtension) and their build; godot-cpp is fetched, not committed
data/        unit/building/AI definitions (.tres) - all balance numbers live here
assets/art/svg/, assets/audio/   see assets/CREDITS.md
tools/capture/ capture director and dev shot tools (never exported)
tools/artgen/ the art generator: simple 3D models to SVG frames (ADR 0023)
tools/prerender/ the bake: our 3D models to pre-rendered terrain, building and effect PNGs (ADR 0053, 0059)
scenes/dev/  developer scenes (art gallery, sandbox maps)
tests/       gdUnit4 tests mirroring game/
```

## Architecture rules (hard)
1. Simulation and presentation are separate. `game/sim` never references Node, SceneTree,
   Input, rendering, OS time or frame delta. The view reads sim state and interpolates.
   `native/sim_kernels/` follows the same rules, and rules 2, 3 and 5 apply to it: kernels read
   every rule value from the World, never from a C++ literal (ADR 0013 §2, §4, §6).
2. Fixed tick: 15 Hz. Sim state is integers only (fixed point: 1 tile = 1000 units). No floats in sim state.
3. Randomness only via per-match `DetRandom` streams (created through the `DetRng` factory autoload
   outside `game/sim`). Never `randi()`/`randf()` in sim or AI.
4. Humans and AI act only through `Command` objects queued to the sim. This gives replays,
   AI-vs-AI tests and a path to multiplayer.
5. Stats come from `data/*.tres`. No balance numbers hardcoded in code.
6. Budget: 150 units at 60 fps on a mid-range 2021 Android phone. Pool projectiles and effects.
Details and patterns: skill `rts-sim-conventions`.

## Godot 4 only - never Godot 3 API
`@export`, `@onready`, `await` (not `yield`), `signal_name.connect(callable)`, `instantiate()`,
`CharacterBody2D`, `TileMapLayer` (not `TileMap`), `super()`, typed arrays `Array[Unit]`.
When unsure, load the vendored skill `gdscript-patterns` before writing code.

## Mobile UX rules
Touch targets >= 48 dp. Landscape and portrait (ADR 0015; the Android build follows the phone's
sensor, the web preview turns with the phone; UI code never assumes width > height),
respect safe areas. One finger drag = pan, pinch = zoom,
tap = select, tap ground = move (stops an attack), long-press + drag = box select, double-tap = all of that type,
double-tap ground with units selected = attack-move (Michael, 2026-11-30; row CTRL1).
Menus never scroll: every menu shows everything on one screen in both orientations at 640x360 dp
and 360x640 dp; long lists become levels, tabs or pages. The one exception is the licence texts,
which scroll with a visible scrollbar (Michael, 2026-12-07).
Details: skill `touch-ui-rules`.

## Monetization rules
No ad on the battle screen, except one banner at the foot of the open pause menu (Michael,
2026-11-05), at least 16 dp from any button; no rewarded or interstitial ad on the pause menu.
No banner on the pause menu during a tutorial lesson (Michael, 2026-12-08). Rewarded ads only on explicit player choice. Interstitials only between matches, capped. Banners
only in menus and at that foot. Debug builds use Google test ad IDs; the internal-testing build
carries the real AdMob App ID with Google's test ad units; real ad unit IDs are written only by the
release build on Michael's Mac, from a private folder outside the repo (`scripts/release/build-play.sh`, ADR 0040) (Michael, 2026-12-25). UMP consent before any ad request. Details: skill
`admob-policy`.

## Legal (hard)
- No names, units, factions, art, audio, music or UI look from Command & Conquer, Red Alert or any
  other existing game. Factions, units and lore are original.
- Never copy code from EA's C&C source release or OpenRA. They are GPL and would force the whole
  project to GPL.
- Assets: only SVG authored in this repo (by hand or by `tools/artgen/`), PNG for terrain,
  buildings, effect flipbooks (smoke, soot, dust) and crater/scorch decals pre-rendered by
  `tools/prerender/` from our own in-repo 3D models and Godot built-in noise (Michael, 2026-11-27
  and 2026-11-29; ADR 0053, ADR 0059), or CC0/CC-BY with an entry in `assets/CREDITS.md`. Own SVG, model data and audio are © AppCode ApS, all rights
  reserved (Michael, 2026-11-15; ADR 0046); the code stays MIT. AppCode ApS's own brand files
  (wordmark, mark), supplied by Michael, are allowed unmodified; they are the company's trademark
  and © AppCode ApS, all rights reserved (Michael, 2026-11-15).
  Fonts may also be under SIL OFL 1.1, shipped with their
  license text and listed in `assets/CREDITS.md` (Michael, 2026-11-01; ADR 0025 §13). No
  asset-store packs, no AI images from tools outside Figma, no web images.
- Vector art we draw ourselves in Figma and export as SVG or PNG into this repo counts as our own
  work; each file gets an entry in `assets/CREDITS.md` naming its Figma file (Michael,
  2026-11-09). Never a plugin's AI tools, and never art from community files or shared libraries.
- Figma's own AI features may make art that ships, wherever it gives the best result (Michael,
  2026-11-24; ADR 0051). Each AI-made file gets its own `assets/CREDITS.md` row marked "AI-made
  with Figma AI, no copyright claimed by AppCode ApS" (Figma file, feature, date, short prompt,
  hand edits), and is outside ADR 0046's "all rights reserved". No prompt names another game,
  studio, faction, unit or brand; every AI picture is screened for resemblance to C&C, Red Alert
  or any other game before it is committed. Units still come from `tools/artgen/` (directions).
- AI voice lines from ElevenLabs may ship for unit acknowledgements (select and order) and
  commander event lines only (Michael, 2026-11-29 and 2026-11-30; ADR 0057 and its Amendment 1):
  a paid plan with the commercial licence, premade or Voice Design
  voices only (never a Voice Library voice, a clone or a sound-alike of a real person or any game),
  original lines screened against other games, each file's `assets/CREDITS.md` row marked "AI-made
  with ElevenLabs (paid plan, commercial licence), no copyright claimed by AppCode ApS", and
  Michael hears every line before merge. The API key lives only in the environment's network
  secrets; `tools/voicegen/` never runs in CI.
- ElevenLabs Image & Video output (intro clips, promo shots) and an ElevenLabs Voice Design
  narrator for the intro may ship too (Michael, 2026-11-29; ADR 0058), under the same safeguards:
  - a paid plan;
  - AI-made Figma images as the only video inputs, never © AppCode art;
  - no prompt naming a game, studio, film, faction, unit or brand;
  - screening against other games;
  - Michael approves every clip and line;
  - an AI-made CREDITS row per file, with the model, prompt, input and date.
  A model is used only once its provider's output terms are quoted in ADR 0058. Promo videos stay
  mostly real gameplay. Video is made in ElevenLabs' web app, never through our tools or CI.
- ElevenLabs Music may make the intro and menu music (Michael, 2026-11-29; ADR 0058 §9), under these
  rules:
  - a paid plan whose Music Terms rights fit AppCode ApS (Creator is "For Individual Use Only");
  - prompts that name no game, studio, composer, track, album, label or artist; genre, tempo,
    instruments and mood only;
  - every track screened for resemblance to existing music;
  - Michael picks every track;
  - a CREDITS row marked "AI-made with ElevenLabs Music (paid plan, commercial licence), no copyright
    claimed by AppCode ApS".
  ElevenLabs Music: development use until the release gate in ADR 0058 §8 is met (a plan that
  covers company use, or ElevenLabs' written confirmation, before any public or commercial
  distribution). The game counts as an Indie Game under the Music Terms. Above their revenue
  limits, the music needs an Enterprise plan within 60 days, or it is replaced.
- Never read, print or commit secrets: keystores, `.godot/export_credentials.cfg`, `.env`, API keys.

## Workflow
- Multi-system feature: get a plan from the `architect` subagent first (`docs/plans/`),
  record decisions as ADRs in `docs/adr/NNNN-slug.md`.
- Small PRs (under ~400 changed lines of production code; tests and fixtures don't count), one concern each, with tests.
- PR description: what changed, the VERIFY SUMMARY block, how to test it on the phone preview.
- Missing tool, secret or access: say exactly what is missing and stop. Never mock or work around.
- Tick the checkbox in `docs/ROADMAP.md` when an acceptance criterion is met.
- Player-facing feature or control: add or update its entry in `docs/HOW_TO_PLAY.md` in the same PR.
  Phase 5 builds the tutorial and the How to play screen from that list.

## Token budget (Michael, 2026-10-21)
- `scripts/verify.sh` runs once per PR head, right before the push, not after every edit. While
  working, run only the touched suites (`bash scripts/run-tests.sh -a res://tests/<path>.gd`) and
  gdformat/gdlint on the changed files. Read the VERIFY SUMMARY and the failing lines, not whole logs.
- No timing runs in a session: never run `tests/perf/` again to measure or compare times (timings
  here are noise; CI reports them). The perf suites still run inside verify.sh, because their golden
  hashes and bounds are deterministic. No AI-vs-AI balance runs in a session: they run only in
  GitHub Actions. verify.sh's smoke step stays.
- Red CI: read the CI log, run the failing suite alone, fix that failure, then verify.sh once
  before the push. Never rerun the full suite locally to find the failure.
- qa-engineer only when a test fails or a new test is needed.
- Review: at most 2 rounds. Nits go to the lead's follow-up list, not into a new round. Code PRs get
  2 review lenses, docs PRs 1 lens and no rounds. Mutation testing only for PRs that touch
  `game/sim/` or `native/`, at most about 10 chosen mutants. A suite runs 3 times in a row only
  for thread or clock tests.
- Run as many lanes in parallel as the plan's dependencies allow, to keep the pace (Michael,
  2026-10-21; it replaces the one-lane limit of the same day). Each lane is one row, one small,
  well-defined task and one PR. Before PRs that wait for the same merge are merged, verify their
  combined tree once; a read-only interaction review (one agent) only when two of them touch the
  same system.

## Subagents and review
architect, gameplay-dev, ai-dev, touch-ux-dev, art-director, monetization-dev, qa-engineer,
release-engineer (`.claude/agents/`). Review with `/code-review` plus the `godot-code-review` skill
(and `rts-sim-conventions`' "Native kernels" checklist for any PR that touches `native/`).
