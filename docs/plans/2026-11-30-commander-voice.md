# Plan: Commander voice (spoken base reports instead of beeps)

Date: 2026-11-30. Author: architect, row CV1, on branch `claude/cv1-commander-voice-plan` (base
`main` at 9c5190e3). Status: **accepted, 2026-11-30** (Michael, relayed by the lead at about 20:50Z: "1a 2a 3a 4a
ja"): his answers are recorded under "Questions for Michael", and the amendment at the end is
appended to ADR 0057 as Amendment 1 (row CV2).

Michael (2026-11-30, relayed by the lead): "all beep sounds go; you should hear when you order a new
building or unit, when it's ready, etc.; it should be commander speech, like the unit
acknowledgements when you tap units and order them to move".

It builds on ADR 0041 (AudioService, buses, `UiSounds`, `BattleSounds`), ADR 0057 (ElevenLabs unit
lines, `tools/voicegen/`, the `Voice` bus, `UnitVoices`, `LinePlayer`), ADR 0058 §1 (which today
says "no commander voices"), ADR 0043 §5/§7 (Settings, Licences) and ADR 0042 (save keys).

## Goal
1. Every event beep of the battle screen is replaced by a short spoken line from the local
   player's side: production started, a structure ready to place, placed, units ready, can't
   afford, low power, under attack, a building lost, research done, strike ready.
2. The commander speaks in each side's existing ElevenLabs voice (Ironward `fossil`, Facet
   `renew`; Michael, 2026-11-30), with the unit lines' model and settings: no new voice. Every line
   is English.
3. Never chatty: one line at a time, a priority queue, cooldowns, merged bursts, stale lines
   dropped, and a clear rule against the unit lines and the music.
4. Settings: "Commander voice" ON/OFF and a Commander volume slider.

Hard rules kept: nothing in `game/sim`, `native/`, `game/ai` or `game/core` changes (no Command, no
hash, no `defs_hash`); every number in `data/audio_*.tres`; no per-tick allocation; 150 units at
60 fps.

**ROADMAP:** no checkbox (extends Phase 5's finished audio, as ADR 0057 did). **Scope guard** (to
the lead's follow-up list, not these rows): mission radio (ADR 0056 §15 stays text only), a voiced
tutorial, spoken unit or building names, translated lines, the "later" events below.

## 1. Inventory of today's beeps and UI cues
Every sound that `game/` and `data/` can play, read on `main` at 9c5190e3. "Goes" = removed in CV9;
"voice" = replaced by a commander line; "stays" = kept, with the reason.

| # | Code (file:line) | Event | Sound file (`assets/audio/...`; data line) | Verdict |
| --- | --- | --- | --- | --- |
| 1 | `game/view/audio/UiSounds.gd:167-176` (`_on_pressed`, every `BaseButton` hooked at :149-162) | any button press | `sfx/ui/tap.wav`, a 50 ms soft tick (`data/audio_ui_sounds.tres:18`) | **stays**: touch feedback on a press, not an event beep (Q2) |
| 2 | `UiSounds.gd:193-194` (`_on_back`; `back_requested` of `MenuStack.gd:17`, `PauseMenu.gd:41`/345-352, `ResultScreen.gd:20`, `ConfirmDialog.gd:11`) and the `ui_back` meta (`ConfirmDialog.gd:31`, `ResultScreen.gd:112`, `MenuScreen.gd:125`) | back | `sfx/ui/back.wav`, a falling blip (:21) | **stays** (menus; Q2) |
| 3 | `UiSounds.gd:216-217` via the `ui_confirm` meta (`ConfirmDialog.gd:34`) | a dialog's Yes | `sfx/ui/confirm.wav`, two rising notes (:24) | **stays** (dialogs; Q2) |
| 4 | `UiSounds.gd:181-190` (`_on_gui_input` on a disabled button: `CommandBar.gd:783`, `StrikeControls.gd:93`) | tap on a disabled control | `sfx/ui/refuse.wav`, two muted buzzes (:27) | **stays** (a control's refusal; Q2). The unaffordable build card is not disabled (it shakes, `BuildSidebar.gd:675`) and gets E5 |
| 5 | `UiSounds.gd:251-254` (order chirps in turn) for a local Command not in `silent_commands` (`PLACE` 10, `SELL` 17; :45) and not answered by a unit line (`voiced_commands` 2, 1, 3, 14 at :46 with `UnitVoices.speaks`) | `QUEUE` 11, `STOP` 4, `LOAD` 5, `UNLOAD` 6, `REPAIR` 7, `LAY_MINE` 8, `STANCE` 9, `CANCEL` 12, `RALLY` 13, `SUPERWEAPON` 15, `CANCEL_BUILD` 16, `MEND` 18 off, `SURRENDER` 20, `DEPLOY` 21; and 1/2/3/14 when no line answers | `sfx/radio/order_1.wav`, `order_2.wav`, `order_3.wav`, radio chirps (:30) | **goes**. `QUEUE` → **voice** (E1). Unit orders 4, 5, 6, 7, 8, 9, 21 → the unit's order line (ADR 0057 §9 scope; `order_commands` in `data/audio_voice_settings.tres`). 12, 13, 16 → the button's soft tick (item 1) or nothing for a map tap. 15 → nothing (the strike's own launch sound, item 13). 20 → nothing (the result sting follows) |
| 6 | `UiSounds.gd:238-244` (`MEND` with payload 1) | a building's repair switched on | `sfx/building/mend_1.wav`, ratchet clicks and a rising tone (:42) | **stays**: a mechanical ratchet tied to the building (Q2) |
| 7 | `UiSounds.gd:122-124` (`_on_ready_changed` ← `BuildButton.ready_changed`, `BuildButton.gd:25`, emitted :206) | structure finished, waiting to be placed | `sfx/building/complete_1.wav`, three rising notes (:36) | **voice** (E2) |
| 8 | `UiSounds.gd:127-129` (← `EconomyPill.low_power_started`, `EconomyPill.gd:27`, emitted :532) | power turns low | `sfx/radio/low_power_1.wav`, falling glide and buzz (:39) | **voice** (E6) |
| 9 | `UiSounds.gd:260-262` (← `AttackCues.cue_changed`, `AttackCues.gd:20`, emitted :84 and :179) | own unit or building hit out of view; an enemy blackout on own buildings | `sfx/radio/alert_1.wav`, five radio pulses (:33) | **voice** (E7) |
| 10 | `UiSounds.gd:27`, :271-273 (`alert_played`) → `UnitVoices.gd:158-166` | items 7-9 stop a unit line | - | **goes** with items 7-9; `CommanderVoice.line_started` takes its role (CV5b) |
| 11 | `game/view/audio/BattleSounds.gd:219-220` (`_read_spawn`, own SPAWNED unit) | own unit finished (also the refinery's free harvester and aircraft at a pad) | `sfx/unit/ready_1.wav`, two rising radio blips (cue `unit_ready`, `data/audio_cues.tres:267-275`) | **voice** (E4); the cue and file go |
| 12 | `BattleSounds.gd:217-218` (own SPAWNED building) | own building placed | `sfx/building/placed_1.wav`, thud and metal clank (cue `building_placed`, `audio_cues.tres:277-284`) | **stays**: a world sound at the building, not a beep; E3 adds a line (Q3) |
| 13 | `BattleSounds.gd:166-185`, 224-256, 273-282 | shots, impacts, deaths, mine blast, repair weld, unload, sale, boarding, strike launch/landing, blackout, sweep hum | `sfx/shot/*`, `impact/*`, `death/*`, `mine/*`, `building/repair_1`, `sold_1`, `unit/unload_1`, `board_1`, `strike/*` (`audio_cues.tres:41-293`) | **stays**: world sound effects heard where seen (ADR 0041 §4), not beeps |
| 14 | `BattleSounds.gd:356-381` → `PlaceholderTone.gd` | a cue with no file | a synthesised tone | **stays** as code, never heard: all 21 cues in `audio_cues.tres` name a file; CV9 widens `test_game_cues.gd`'s "no placeholder tone" check to every cue |
| 15 | `UnitVoices.gd:124-155` | select and order lines | `voice/<faction>/*.wav` | **stays** (ADR 0057) |
| 16 | `main_view.gd:51`, `MatchMusic.gd`, `ResultScreen.gd:191`, `MenuRoot.gd:38`, `MusicPickerScreen.gd:70,104`, `IntroPlayer.gd:180` | music and the victory/defeat stings | `music/*` | **stays** (music) |
| 17 | `docs/GDD.md:213-214` "The tutorial is text with a radio chirp" | - | - | No tutorial chirp exists (`game/ui/tutorial/` plays nothing); the GDD sentence is fixed in CV2 |

No other code plays a sound: `play_ui`, `play_world`, `play_music`, `play_line` and every
`AudioStreamPlayer` live in `game/view/audio/` and are called only from the files above.

## 2. v1 events
All ten exist in the game today. Every trigger is view side: a snapshot field read in
`runner.ticked`, or a signal that already exists (two small view flags are added, marked "new").
Priority: 5 highest. Cooldown: from the last time a line of that event *played*; an offer inside it
is dropped. Stale: a waiting line older than this is dropped. Merge: offers inside the window join
the waiting line. Every number lives in `data/audio_commander_settings.tres`.

| Id | Event | Trigger (exact source) | Pri | Cooldown | Merge | Stale | Cuts in |
| --- | --- | --- | --- | --- | --- | --- | --- |
| E1 `queued_structure`, `queued_unit`, `queued_research` | production ordered | `CommandQueue.submitted` (`command_queue_service.gd:9`), `type == Command.Type.QUEUE`, `player_id == local_player`; the kind from `snap.type_tab[command.payload[0]]` (`World.Tab`: STRUCTURES; INFANTRY/VEHICLES/FLIGHT; RESEARCH) | 1 | 2.5 s per id | - | 0.8 s | no |
| E2 `structure_ready` | structure ready to place | the head of the local player's STRUCTURES queue at its goal (`queue_count`, `queue_type`, `queue_progress`, `type_build_ticks`; BuildButton's rule, `BuildButton.gd:155-167`), rising edge | 3 | 4 s | - | 6 s | no |
| E3 `structure_placed` | placed (done) | `World.Event.SPAWNED`, owner (+5) local, type (+4) with `type_armour == BUILDING` (as `BattleSounds.gd:208-218`) | 1 | 3 s | 1 s | 1.5 s | no |
| E4 `unit_ready` | units ready | `SPAWNED`, owner local, not a building; skipped when its type is `type_free_unit` of an own building SPAWNED in the same tick (the free harvester) | 2 | 4 s | 1.5 s, count buckets 1, 2, 3, 4+ | 5 s | no |
| E5 `cant_afford` | can't afford | `BuildSidebar._on_chose` (`BuildSidebar.gd:663-675`) on a tile in `ItemTile.State.UNAFFORDABLE`: **new** signal `BuildSidebar.refused(type: int, state: int)` beside `tile.shake()` | 2 | 3 s | - | 0.8 s | no |
| E6 `low_power` | low power | `EconomyPill.low_power_started` (`EconomyPill.gd:27`; it already honours the tutorial's `warn_low` hold) | 4 | 30 s | - | 5 s | no |
| E7 `base_attacked`, `units_attacked` | under attack | `AttackCues.cue_changed` while `active` (its area throttle `attack_cue_ms` and out-of-view rule apply first); building or units from the cue's type (`type_foot_w > 0`, the rule of its `title`): **new** read-only flag `AttackCues.on_building` | 5 / 4 | 20 s / 30 s | - | 3 s | base: yes |
| E8 `building_lost` | building lost | `World.Event.DIED`, flag 0 at `Removal.DIED_FLAG_AT` (not a cancelled site, not sold, not boarded), owner local, building type; drops a waiting `base_attacked` | 5 | 8 s | 2 s | 4 s | yes |
| E9 `research_done` | research done | a bit of `snap.upgrades[local_player]` (`MatchSnapshot.gd:371`) that was 0 in the last tick read | 3 | 3 s | 1 s | 8 s | no |
| E10 `strike_ready` | strike ready | `StrikeAim.changed` (`StrikeAim.gd:29`) with `building_id` 0 → not 0 (`StrikeAim.gd:35`); never for the standing sweep (`sweep_bound`) | 4 | 10 s | - | 10 s | no |

Common rules: only the local player (`scenario.local_player`, as `UiSounds`); nothing for an AI, a
spectator scene (-1) or a restore (`submit_logged` emits no `submitted`; the first snapshot of a new
`match_serial` is a baseline only); nothing for `start_quiet_ms` (2 s) after a match's first tick;
the faction set is the local player's own rows' faction (BuildButton's rule, `BuildButton.gd:177-185`).

**Later** (exists partly, not v1): unit lost, harvester attacked, radar dark/back (ADR 0062
`radar_state`), an enemy strike's warning, the HQ vehicle set up (ADR 0063, rows in flight),
mission objectives (ADR 0056 §15: text only, needs a new decision). **Dropped:** none of the ten.

## 3. Anti-spam and the mix
- **One commander line at a time.** `CommanderQueue` (pure `RefCounted`) keeps one slot per event
  id (13 slots, allocated once): pending flag, count, first-offer time, last-played time. An offer
  to a pending slot merges (count + 1, first time kept); an offer inside the cooldown is dropped.
- **Pick:** when nothing speaks and `gap_ms` (300 ms) has passed since the last line ended, the
  pending slot with the highest priority plays, the oldest on a tie. Stale slots are cleared first.
  Muted (`AudioService.can_play(&"Commander")` false: ad, background, restore, step 0, OFF): offers
  are dropped, never saved for later.
- **Merge:** `unit_ready` picks its list by count (1, 2, 3, 4+); other merged events play one line.
  `building_lost` clears a pending `base_attacked`, and `base_attacked` inside 2 s after a
  `building_lost` line is dropped (`drops` in data).
- **Rotation:** each list plays its lines in turn (no random generator, as ADR 0057 §9).
- **Against unit lines (who wins):** the line that started keeps playing, with one exception: a
  priority-5 commander line (base attacked, building lost) cuts a unit line and a commander line of
  priority 3 or less. A unit line never cuts a commander line: while one speaks, unit select and
  order lines are dropped (ADR 0057's "dropped, never cut in"). A waiting commander line starts
  `gap_ms` after a unit line ends; it goes stale if the wait is longer than its stale time.
- **Ducking:** a commander line lowers Music by **8 dB** and Sfx by **6 dB** for the line's length,
  then releases over **250 ms**; Ui is not ducked. A unit line keeps ADR 0057's Sfx −4 dB / 120 ms
  and does not touch Music. The two never overlap, so the ducks never stack. Music ducks by a
  bus offset `AudioService.music_duck_db` (like today's `sfx_duck_db`), not by MusicDeck's tweens.
- **Mobile budget:** one more `LinePlayer` (on the new `Commander` bus), made once in
  `AudioService._ready`; at most 2 speech players exist and at most 1 sounds. Players in total: 16
  world + 4 UI + 2 lines + 2 music. `CommanderWatch` makes one stride pass over `snap.events` per
  tick with packed arrays sized at match start; `offer` is O(1), `pick` O(13); nothing is
  allocated per tick or per frame (the existing allocation-guard test pattern).

## 4. Voices, settings, provenance
- **Factions** (`data/factions/fossil.tres`, `renew.tres`): `fossil` "Ironward", `renew` "Facet".
- **The commander speaks in the side's existing voice (Michael, 2026-11-30).** No new voice is
  made and no new `voice_id` enters the repository. Every commander line is English.
  - Ironward (`fossil`): `TN9sF9Eeyzd6JEvwAD96` "Treadline Ironward radio" (Voice Design, category
    `generated`).
  - Facet (`renew`): `k6bUhLEaACRiFy6EuCys` "Treadline Facet radio" (Voice Design, category
    `generated`).
  - Model, settings and format exactly as `tools/voicegen/lines/*.json` today:
    `eleven_multilingual_v2`, `pcm_22050`, stability 0.5, similarity 0.75, style 0, speaker boost
    on. `gen-voices.sh`'s live category check (`generated` only) stays as it is.
  - A delivery that needs more room than the unit acknowledgements changes only that line's own
    `edits` (for example `max_seconds` 2.2 against the file's 1.5); the voice and its settings never
    change. Commander lines live in the same per-faction line file, `lines/<faction>.json`, as
    lines of kind `commander`.
- **Never:** a new voice, a Voice Library voice, an instant or professional clone, or a vocoder or
  robot edit. ADR 0057 §3 applies in full.
- **Settings** (`game/ui/menu/SettingsScreen.gd`, `MenuPrefs.gd`; ADR 0042 `settings` section):
  - a sixth bus `Commander` (sent to Master) in `default_bus_layout.tres`;
  - a slider "COMMANDER" after VOICES (`SettingsScreen.gd:84-87`), save key `commander_step`
    (0-10, default `default_commander_step` 10 in `data/audio_settings.tres`);
  - a toggle "COMMANDER VOICE" ON/OFF beside Vibration (`SettingsScreen.gd:91-92`), save key
    `commander_voice` (bool, default ON); OFF mutes the bus and the queue takes no offers; the
    slider keeps its value;
  - the pause menu's Sound and Music switches stay as they are (ADR 0057 §9).
- **Provenance and CREDITS** (ADR 0057 §5-§7 unchanged in substance): files in
  `assets/audio/voice/<faction>/<faction>_cmd_<event>_<n>.wav`, one CREDITS row each with the same
  Author, Source and Licence cells ("AI-made with ElevenLabs (paid plan, commercial licence), no
  copyright claimed by AppCode ApS"); Notes name "(commander line, event `<id>`)". Raw responses
  and manifest entries as for the unit lines. The Licences note (`LicenceCatalog.gd:32-33`) becomes
  "Voices" / "Unit and commander voices are AI-generated with ElevenLabs."
- **Budget:** about 25 lines per side at about 1.3 s mono 22.05 kHz 16-bit is about 2.9 MB; all
  audio is about 16.1 MiB of the 20 MiB budget (`tests/project/test_audio_assets.gd`, M3), so
  about 19 MiB after, minus the deleted beeps. A row that would pass 20 MiB stops and asks (Q4);
  the budget is not raised silently.

## 5. Original wording and the screen
Rules: English only, at most 6 words and about 2.0 s per line (a per-line `max_seconds` edit); no
unit, building, strike or faction name; "Commander" as a form of address is allowed (as "Yes, commander" is). Ironward: a base chief,
dry, industrial words (yard, crew, frame, iron). Facet: an operations controller, exact, clean
words (grid, site, charge, field). Michael picks the shipped texts (CV7 gate); 2-3 candidates each:

| Event | Ironward candidates | Facet candidates |
| --- | --- | --- |
| `queued_structure` | "Yard's on it." / "Laying the footings." / "Crew's started the frame." | "Fabrication begun." / "Printing the frame." / "Structure in the works." |
| `queued_unit` | "Shop floor's rolling." / "Putting one together." / "On the line, Commander." | "Assembly queued." / "Fitting one out now." / "Into assembly." |
| `queued_research` | "Engineers are on it." / "Drawing boards out." | "Study under way." / "Running the models." |
| `structure_ready` | "Frame's done. Where d'you want it?" / "Structure's waiting on a spot." / "Ready to set down, Commander." | "Fabrication finished. Pick a site." / "Awaiting a site." / "Frame printed. Mark the ground." |
| `structure_placed` | "Bolted down." / "She's standing." / "Set in concrete." | "Site locked." / "Structure seated." / "Anchored and live." |
| `unit_ready` x1 | "Fresh crew rolling out." / "One more for the line." | "Fresh unit in the field." / "Another one on the grid." |
| `unit_ready` x2 / x3 / 4+ | "Two more out the door." / "Three out the door." / "A full batch out the door." | "Two new in the field." / "Three new in the field." / "A new wave in the field." |
| `cant_afford` | "Coffers are dry." / "Can't pay for that one." / "Till's empty, Commander." | "Credit short." / "Budget won't stretch." / "We can't fund that." |
| `low_power` | "The turbines can't keep up." / "Power's running thin." / "Generators are straining." | "Grid's overdrawn." / "Demand over output." / "Draw is past the grid." |
| `base_attacked` | "They're hitting the yard!" / "Shots on our works!" / "Trouble at home, Commander!" | "Hostile fire on our structures." / "Our structures are taking fire." / "Contact at the home grid." |
| `units_attacked` | "Crews taking fire!" / "A crew's in trouble out there." | "Field units taking fire." / "Contact on a field unit." |
| `building_lost` | "That one's rubble." / "They flattened one of ours." / "Down to the slab." | "One of our structures fell." / "Structure down." / "We're a structure short." |
| `research_done` | "Engineers came through." / "New kit's on the books." / "The drawings paid off." | "Study finished." / "Findings applied." / "Results in, Commander." |
| `strike_ready` | "The big one's primed." / "Strike's loaded. Your call." / "Charge is set, Commander." | "Strike charged." / "Full charge. Awaiting your mark." / "Charge peaked. Your call." |

Shipped per side (if Q4 = two variants): 2 per event, 1 for `queued_research`, `structure_placed`,
`units_attacked` and each merged bucket: about 25.

**The screen** (amends ADR 0057 §4, see the draft): (a) the web search per exact phrase as today,
recorded in each line's `screen` field; (b) a deny-list in `tools/voicegen/screen/denylist.json`,
checked by `tests/tools/voicegen/test_line_screen.gd` over every line file (unit and commander).
The text is normalised (lower case, punctuation dropped, contractions expanded: "can't" → "cannot")
and refused when it:
- equals a banned whole line: "building", "training", "cancelled", "on hold", "unit ready",
  "construction complete", "low power", "insufficient funds", "base under attack";
- contains a banned word: "insufficient", "silos", "reinforcements", "accomplished", "comply",
  "nuclear";
- contains both words of a banned pair, in any order: construction+complete, unit+ready,
  insufficient+funds, base+attack, under+attack, low+power, new+construction, unable+comply,
  reinforcements+arrived, mission+accomplished, mission+failed, cannot+deploy, silos+needed,
  research+complete, upgrade+complete, training+complete, unit+lost, structure+lost,
  building+lost, radar+online, radar+offline, select+target, not+enough, primary+building.

The list names no game, attributes nothing and is not a line set; it only refuses fragments. The
test also refuses a file whose line lacks `screen` or `approved`, and checks that every stream in
`data/audio/commander_*.tres` has a manifest entry of kind `commander` whose text passes.
The existing unit lines pass it today ("Yes, commander", "Moving now", ...).

## 6. Rows
Owners: touch-ux-dev (TUX) owns view audio and settings, as P501-P526 did; the lead generates
lines (ADR 0057 §7). Each row is one PR under about 400 production lines.

| Id | Owner | Depends | What | Tests | ~Prod lines | Gate |
| --- | --- | --- | --- | --- | --- | --- |
| CV1 | architect | - | This plan and the draft amendment (docs) | 1 docs lens | docs | Michael's answers |
| CV2 | architect + lead | CV1, answers | **Accept the amendment:** append it to ADR 0057 as a dated section (accepted text unchanged); dated notes in ADR 0058 §1 ("no commander voices"), ADR 0041 §2 (sixth bus) and §4 (chirps); GDD Audio bullet and the tutorial-chirp sentence; CLAUDE.md Legal bullet ("unit acknowledgements and commander event lines") | 1 docs lens | docs | Michael accepts |
| CV3 | TUX | CV2 | **Queue and data:** `game/view/audio/CommanderQueue.gd` (pure RefCounted: offer, merge, cooldown, stale, drops, pick, cut rule, rotation), `CommanderVoiceSettings.gd`, `CommanderEventDef.gd`, `CommanderLineSet.gd`, `CommanderLineList.gd`; `data/audio_commander_settings.tres` (the §2 table), empty `data/audio/commander_fossil.tres`, `commander_renew.tres`; `.github/workflows/balance.yml` gains `!data/audio/**` (today `data/audio/voices_*.tres` already triggers balance runs) | `tests/view/audio/test_commander_queue.gd` (new: priority, oldest on tie, cooldown drop, merge count, stale, drops, gap, cut only at 5, rotation, 10k offers keep array sizes), `test_commander_settings_data.gd` (every id has a def, numbers in range) | ~250 | - |
| CV4 | TUX | CV2 | **Watch:** `game/view/audio/CommanderWatch.gd` (pure RefCounted on a `MatchSnapshot`): E2, E3, E4 (buckets, free-harvester skip), E8, E9; baseline per `match_serial`; the faction of the local player; the ready-structure rule moved to one static both BuildButton and the watch call | `tests/view/audio/test_commander_watch.gd` (new, fake snapshots: own vs enemy, flags 1/2/3 silent, restore baseline silent, bit edges, same-tick harvester) | ~220 | - |
| CV5a | TUX | CV3 | **Bus and player:** bus `Commander` in `default_bus_layout.tres`; `AudioService.commander_lines` (a second `LinePlayer` with a bus argument), `music_duck_db`, `set_commander_step`, `set_commander_enabled`, `BUS_COMMANDER`; `LinePlayer` ducks Music and Sfx by its arguments | `tests/view/audio/test_audio_service.gd` (+bus, step 0, OFF, mute reasons), `test_line_player_duck.gd` (new: hold and release of both offsets) | ~110 | - |
| CV5b | TUX | CV4, CV5a | **Wiring:** `game/view/audio/CommanderVoice.gd` (Node: watch per tick, the signals of E1, E5, E6, E7, E10, the queue, plays through `commander_lines`, `line_started(priority)`); `main_view.gd` exports and wiring; `BuildSidebar.refused`; `AttackCues.on_building`; `UnitVoices` speech lock (no line while the commander speaks, cut on `line_started` ≥ 5); the old chirps still play while a side's set is empty | `tests/view/audio/test_commander_voice.gd` (new, fake service and clock, fake signals: local only, one at a time, unit line dropped and cut, ducks set, muted drops, start quiet, empty set plays nothing and the chirps stay); `test_unit_voices.gd` (+lock) | ~320 | - |
| CV6 | TUX | CV5a | **Settings:** COMMANDER slider, COMMANDER VOICE toggle, `MenuPrefs` keys `commander_step`, `commander_voice`, applied at boot; HOW_TO_PLAY `menus-settings` text (id unchanged) | `tests/ui/menu/test_settings_screen.gd` (+rows at `ScreenSizes.ALL`, both orientations, label fit, saved and restored), MenuPrefs round trip | ~100 | lead |
| CV7 | lead (+ art-director screen) | CV2 | **Tool and screen:** `VoiceLines.gd` kind `commander` with `event` (and `count_min` for buckets), checked against the settings' ids; `tools/voicegen/screen/denylist.json`; `test_line_screen.gd`; the chosen texts as `commander` lines in `lines/fossil.json` and `lines/renew.json` (same voice and settings; per-line `edits` only), `screen` and `approved` fields, no audio yet | `tests/tools/voicegen/test_voicegen.gd` (+kind/event), `test_line_screen.gd` (new: each rule refuses its fixture, every shipped line passes) | ~120 | **Michael approves the texts** |
| CV8a | lead | CV5b, CV7; key and plan (ADR 0057 §2, §8) | **Ironward lines:** the existing Ironward voice (no new voice); `gen-voices.sh`, `process-voices.sh`; WAVs, raw, manifest, a CREDITS row each; `commander_fossil.tres` filled; `LicenceCatalog.gd` note; HOW_TO_PLAY `the-screen-in-battle-commander-voice` (new) | `test_voicegen_guards.gd`, `test_audio_assets.gd` (budget), `test_licences_credits.gd`, `test_line_screen.gd` | ~15 + assets | **Michael hears every line** on the phone preview (queue, place, train, low power, attack, loss, research, strike) before merge |
| CV8b | lead | CV8a's generation step done | **Facet lines** (as CV8a) | as CV8a | ~5 + assets | **Michael hears every line** |
| CV9 | TUX | CV8a, CV8b, CV6 | **The beeps go:** `UiSounds` loses items 5, 7, 8, 9, 10 (the order, ready, low-power and alert chirps and `alert_played`); a command not answered by a line keeps the button's own tick; `order_commands` gains 4, 5, 6, 7, 8, 9, 21; `BattleSounds` loses cue `unit_ready`; `audio_ui_sounds.tres`, `audio_cues.tres` fields; delete `sfx/radio/order_1-3.wav`, `alert_1.wav`, `low_power_1.wav`, `sfx/building/complete_1.wav`, `sfx/unit/ready_1.wav`, their CREDITS rows and sfxgen params; GDD Audio sentence | `test_ui_sounds.gd`, `test_game_cues.gd` (no chirp for any Command type; no placeholder tone for any cue), `test_audio_assets.gd` (no unused file, no orphan row) | ~200 (mostly removals) | lead; Michael hears a match |
| CV10 | qa-engineer | CV5b | **Proof:** a headless scripted match on a sandbox scenario through `MatchRunner` with a fake service: queue, ready, place, units, low power, a building lost and research each offer their event once, an AI's do not, a restore is silent | `tests/view/audio/test_commander_match.gd` (new) | tests only | - |

**Order and lanes:**
- Lane A (TUX): CV3 → CV5a → CV5b → CV9; CV6 after CV5a.
- Lane B (TUX or a second TUX lane): CV4 beside CV3, both from CV2.
- Lane C (lead): CV7 from CV2; CV8a after CV5b and CV7; CV8b after CV8a's generation step.
- CV10 after CV5b, beside CV8a.
- Interactions (combined tree verified once before the second merge): CV5b with any `BuildSidebar`,
  `AttackCues` or `main_view` row in flight (P861/P862 touch the HUD); CV6 with menu rows.
- **Critical path:** CV1 → CV2 → CV3 → CV5a → CV5b → CV8a → CV8b → CV9 (eight).

**HOW_TO_PLAY:** CV6 updates `menus-settings` (Commander slider and Commander voice switch). CV8a
adds `the-screen-in-battle-commander-voice`: "Play a match | An officer of your side tells you what
happens in your base: when you order a building, a unit or research, when a building is ready to
place and when it is placed, when units come out, when you cannot pay for a card, when power runs
low, when something of yours is hit out of view, when a building is lost, when research is done and
when your strike is ready. One line at a time; the music and effects dip under it. Switch it off or
set its volume in Settings (Commander voice)". Not marked Teach.

**Monetization, unaffected:** no ad on the battle screen except the pause banner; a commander line
never plays during an ad (`REASON_AD` mutes, the queue drops offers); no line names an ad, reward or
purchase.

## Test plan (what is proven headless)
- The queue rules, the watch on fake snapshots, the wiring on fake signals and a fake service, the
  settings rows and saves, the screen over every line file, the asset and CREDITS scans, the budget,
  and a scripted match (CV10); `test_sim_purity` stays green (nothing in `game/sim`).
- Not provable headless: how the lines sound, the deliveries, the screen against other games, the
  live API. Those are Michael's listening checks (CV7 texts, CV8a/b lines, CV9 match).

## Risks
- **Chatty base:** the cooldowns and merge are first guesses; Michael's match check in CV9 tunes
  them in data only.
- **Missions:** scripted spawns for the player (ADR 0056) speak `unit_ready` lines; a mission that
  wants silence needs a later flag.
- **Budget:** about 1 MiB left after the lines; Q4.
- **Similarity:** a delivery can still remind players of an announcer: the human-officer rule, the
  screen and Michael's ear.
- **Key or plan missing:** CV8a/b stop and say so; CV3-CV7 are not blocked.
- **Naming:** a "voice" in `VoicePool` is a player; new code says "lines" (ADR 0057 §9).

## Questions for Michael
Answered 2026-11-30 (about 20:50Z, relayed by the lead): **"1a 2a 3a 4a ja"**, the recommended
option each time, and "ja" accepts the amendment to ADR 0057 with the CLAUDE.md Legal bullet.
1. With Commander voice OFF: silence (the HUD still shows everything; recommended, and the beep
   files are deleted), or the old beeps back? **Answer 1a: silence; the beep files are deleted.**
2. The menu clicks (tap, back, confirm, refuse) and the repair ratchet stay (recommended: they are
   button feedback, not event beeps), or go too? **Answer 2a: they stay.**
3. "Placed" line: keep (the thud plus a short line; recommended as lowest priority), or drop (you
   just placed it yourself)? **Answer 3a: kept, at the lowest priority.**
4. Two variants per event (about 25 lines per side, about 19 of the 20 MiB audio budget;
   recommended), or one (about 13 per side)? **Answer 4a: two variants, about 25 lines per
   side.**

## Draft amendment to ADR 0057
*(To be appended to `docs/adr/0057-ai-voice-lines-elevenlabs.md` in CV2 as a dated section after
Michael accepts. The accepted text above it stays unchanged. If the lead prefers, the same text
becomes a new ADR that amends ADR 0057.)*

### Amendment 1 (2026-11-30): commander event lines
**Michael's decision (2026-11-30, relayed by the lead):** "all beep sounds go; you should hear when
you order a new building or unit, when it's ready, etc.; it should be commander speech, like the
unit acknowledgements when you tap units and order them to move". Answers to the plan's questions
(2026-11-30, about 20:50Z, relayed by the lead): **"1a 2a 3a 4a ja"**: (1) with the commander
voice off the battle is silent for these events and the beep files are deleted; (2) the menu
clicks and the repair ratchet stay; (3) the "placed" line stays, at the lowest priority; (4) two
variants per event, about 25 lines per side; "ja" accepts this amendment and the CLAUDE.md Legal
bullet.

Amends by dated notes: ADR 0057 §1, §3, §4, §5, §6, §7 and §9 (below); ADR 0058 §1 ("no commander
voices": now allowed under this amendment); ADR 0041 §2 (a sixth bus) and §4 (the chirps go); GDD
Audio; CLAUDE.md Legal (the ElevenLabs bullet).

**A1. Scope (§1).** ElevenLabs text to speech may also ship for **commander event lines**: short
spoken reports to the local player about the player's own match events, the ten events of plan
`docs/plans/2026-11-30-commander-voice.md` §2. Still excluded: mission radio (ADR 0056 §15 stands),
the tutorial, menus, narration and sound effects. A new event needs a plan row; a new kind of
speech needs a new decision.

**A2. Voices (§3).** The commander speaks in its faction's **existing unit voice**, Michael's
decision of 2026-11-30: Ironward `TN9sF9Eeyzd6JEvwAD96`, Facet `k6bUhLEaACRiFy6EuCys`, both Voice
Design (category `generated`). No new voice is made and no new `voice_id` is added; the model
(`eleven_multilingual_v2`), the output format (`pcm_22050`) and the settings (stability 0.5,
similarity 0.75, style 0, speaker boost on) are those of the unit lines, and `gen-voices.sh`'s live
category check stays. A commander line that needs a different delivery changes only its own
per-line `edits` (for example a longer `max_seconds`), never the voice or its settings. Every
commander line is in English. §3's bans apply in full.

**A3. Lines (§4).** Commander lines are English, up to about six words and 2.0 s, about 25 per faction, in
the side's character (Ironward a dry base chief, Facet an exact operations controller). §4's screen
applies, plus a **deny-list test** over every line file: banned whole lines, words and word pairs,
held in `tools/voicegen/screen/denylist.json`. The deny-list holds short generic fragments only,
names no game and attributes nothing; it is a screening tool, not a quotation of any game's line
set, so §4's "the repository never quotes those games' lines" still holds. No unit, building,
strike or faction name is spoken.

**A4. Files and credits (§5).** As §5: `assets/audio/voice/<faction id>/<faction>_cmd_<event>_<n>.wav`,
mono 16-bit 22,050 Hz, -1 dBFS peak, a CREDITS row per file with the same Author, Source and
Licence cells, the Notes naming "commander line, event `<id>`". No copyright claimed; outside ADR
0046's reservation. All audio stays inside the audio budget of `tests/project/test_audio_assets.gd`;
a row that would pass it stops and asks Michael.

**A5. Transparency (§6).** The Licences note reads "Unit and commander voices are AI-generated with
ElevenLabs." from the first build that holds a commander line.

**A6. Tool (§7).** `tools/voicegen/` gains the line kind `commander` with an `event` field, in the
existing line file of each faction (`lines/<faction>.json`), with per-line `edits` where needed. Everything else in §7 stands: no key in the repository, never in
CI, raw responses and manifest committed, Michael hears every line before merge.

**A7. In the game (§9).** View and audio only (`game/view/audio/`, `game/ui/`); no Command, sim
state, hash or `defs_hash` change; the AI never speaks. Lines play for the local player only, one
at a time, through a priority queue with per-event cooldowns, merging and stale drops (numbers in
`data/audio_commander_settings.tres`). A sixth bus `Commander` (to Master) with a Settings slider
(`commander_step`, 0-10) and a "Commander voice" switch (`commander_voice`, default on). A
commander line ducks Music 8 dB and Sfx 6 dB for its length (250 ms release). Commander and unit
lines never overlap: the first keeps playing, except that a priority-5 commander line (under attack
at the base, a building lost) cuts a unit line; a unit line is dropped while a commander line plays.
A restore plays nothing.

**A8. The beeps go (§9 "the click stays", ADR 0041 §4).** Once both factions' commander lines are
merged, the ready, low-power and alert chirps, the unit-ready blips and the radio order chirps are
removed with their files and CREDITS rows. An order no line answers keeps only its button's own
tap, or nothing. The menu interface sounds and the world sound effects keep ADR 0041's rules
(per Michael's answer 2).

**Consequences.** The battle screen speaks instead of beeping; a player who switches the commander
off gets the visual cues only (per answer 1). About 50 more AI-made files and CREDITS rows; about
3 MB of the audio budget. The risks of ADR 0057 (copyable output, a premade-like or real-person-like
timbre by chance, a delivery that reminds of another game) apply to the commander voice too; the
human-officer rule and the deny-list lower the last one.
