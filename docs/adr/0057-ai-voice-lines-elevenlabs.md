# ADR 0057: AI-made voice lines (ElevenLabs) for unit acknowledgements

**In short, for Michael:** when you select units or give them an order, they answer with a short
spoken line such as "Yes, commander" instead of the click. The lines are made with ElevenLabs'
AI voices on a paid plan, using your API key, which only the environment's network settings
hold. Only ElevenLabs' own stock voices or voices designed from a text description are used:
never someone else's voice from the Voice Library and never a voice meant to sound like a real
person, an actor or another game. The lines are our own, short and generic, and are checked
against other games' well-known lines. Each file gets an `assets/CREDITS.md` row marked AI-made,
AppCode ApS claims no copyright on them, and the Licences screen says the unit voices are
AI-generated. You hear every line before it is merged. The click stays until the lines exist.

Status: **accepted, 2026-11-29** (Michael's decision below, relayed by the lead the same day).
The conditions in the Decision (§1 to §9) are the lead's brief, written from the ElevenLabs pages
the lead fetched on 2026-11-29; Michael sees them with the first lines (row V2), and a condition he
changes is changed by a new ADR. Written by the architect on branch `claude/adr-0057-ai-voices`
(base `main` at 4448848f). Plan: `docs/plans/2026-11-29-unit-voices.md` (rows V1 to V3).

Amends by dated notes (the accepted texts stay):
- ADR 0041 §7 ("Not allowed: ... AI audio from outside tools") and §2 (four buses): ElevenLabs
  voice lines under this ADR are allowed, and a fifth bus `Voice` is added (§9 here).
- ADR 0041 §4, the `CommandQueue.submitted` row ("the order acknowledgement chirp"): the chirp is
  replaced by a voice line once a faction's lines exist (§9 here).
- ADR 0046 item 2 (own audio is all rights reserved): ElevenLabs files are outside it (§5 here).
- GDD, Audio: "short radio chirps and mechanical sounds instead of voice acting" now has an
  exception for unit acknowledgements (dated note there).
- CLAUDE.md, Legal: a new bullet (this PR).

ADR 0051 (Figma AI art) is the pattern; it is not changed. ADR 0056 (missions, proposed on
`claude/p700-missions-plan`) keeps its §15 "Text only, no voice".

## Michael's decision (2026-11-29)
- The battlefield click on an order is replaced by voice acknowledgements: "Yes, commander" and
  other short human lines. His words: "Det må godt være yes commander og andre menneske lyde for at
  enhederne flyttes." (It may well be "yes commander" and other human sounds when the units are
  moved.)
- Where the voices come from: **AI voice (text to speech).**
- Who makes the files: **he gives the lead an API key** to the service, and the lead generates
  every line and plays them to him before merge.
- **The click stays until the voices are ready.** The voice rules (when a line plays, the
  cooldown, one line per group order, a Voices volume slider in Settings) are built first.
- The service is ElevenLabs. Michael adds the key himself as a network secret on the cloud
  environment, for host `api.elevenlabs.io` and header `xi-api-key`. The key is never in the
  repository, the chat or a log.

## Context
- Today every own order plays the order chirp on the Ui bus (`UiSounds._on_submitted`, ADR 0041
  §4; the chirps take turns from `data/audio_ui_sounds.tres`'s `order_streams`). Selection makes no
  sound. A restore replays the log through `submit_logged`, which emits no `submitted`, so a resume
  is silent (ADR 0042 §6).
- The rules until today: audio is CC0, CC-BY or made in this repository (`tools/sfxgen/`,
  `tools/musgen/`), and "no AI audio from outside tools" (ADR 0041 §7; GDD Audio). The only allowed
  AI is Figma's for art (ADR 0051), marked "AI-made with Figma AI, no copyright claimed by AppCode
  ApS" and excluded from `assets/LICENSE.md`'s reservation.
- The two sides (GDD, ADR 0049): **Ironward** (faction id `fossil`), heavy, robust, slow, riveted
  steel and flare stacks; **Facet** (id `renew`), fast, precise, fragile, ceramic and glass. Invented
  blocs with no geography, flags or real insignia.
- ElevenLabs' terms, as the lead fetched them on 2026-11-29:
  - https://elevenlabs.io/terms-of-use: Free Users "may only use the Services for non-commercial
    purposes"; a Paid User "may use the Services for commercial purposes", subject to the
    Prohibited Use Policy; "as between you and ElevenLabs, you retain all rights in and to your
    Output"; Output may not be unique across users; the Voice Library has its own addendum.
  - https://elevenlabs.io/pricing: the Starter plan and above include a "Commercial License".
  - https://elevenlabs.io/use-policy: it forbids "Cloning, synthesizing, or impersonating the voice,
    identity, or likeness of any living individual without their explicit and informed consent",
    and infringing IP or publicity rights. Under "AI Transparency": disclose AI "where required by
    law or where failing to do so would materially mislead". Do not remove ElevenLabs watermarks,
    metadata or provenance signals. It mentions the EU AI Act.
- The existing audio pipeline (CREDITS rows, `tests/project/test_audio_assets.gd`): sound effects
  are mono 16-bit WAV at 22,050 or 44,100 Hz that never reach full scale; recorded effects are
  trimmed, faded and peak-normalised to -1 dBFS; sfxgen output is mono 22.05 kHz 16-bit at -1 dBFS.
  All audio stays inside 12 MB. There is no loudness (LUFS) target anywhere; levels are set by
  peak plus each cue's `volume_db` in data.

## Decision

### 1. Scope
- AI voice is allowed **only for unit voice lines**: the acknowledgement when the local player
  selects own units and when an own order is given to them.
- Mission radio messages (ADR 0056 question 12) may use AI voice later only by a **new decision**
  (a new ADR or a dated amendment that Michael accepts). Until then ADR 0056 §15's text-only rule
  stands.
- Music, sound effects, the interface sounds and art keep their current rules (ADR 0041 §7,
  ADR 0051). No AI audio for anything else, from ElevenLabs or any other tool.

### 2. Account and plan
- The account belongs to **AppCode ApS** and is held by **Michael**. Only a **paid** plan with the
  commercial licence (Starter or above, per the pricing page) may generate a line that ships.
  A line generated on a free plan, or before the paid plan began, never ships; it is generated
  again.
- Each manifest entry records the generation date and the plan Michael names for that session
  (row V2 asks him). Whether the rights in Output made on a paid plan survive a later downgrade
  is not in the pages the lead fetched: Phase 7's release checklist reads the terms again before
  launch.
- The key is Michael's; the lead uses it only through the proxy (§8). If the dashboard offers key
  restrictions (allowed endpoints, a credit cap), Michael is asked to give the key only text to
  speech, voice reading and Voice Design, with a cap.

### 3. Voices
- Allowed: ElevenLabs' **premade** voices and voices made with **Voice Design** (generated from a
  text description) in AppCode ApS's own account. Voice Design is preferred, because a premade
  voice is shared by every user and may already be known from other products (Output is not
  unique across users).
- Never a **Voice Library** voice shared by another user (its addendum adds terms and the voice is
  a person's), never an instant or professional **clone** of anyone (Michael and the team
  included: a clone is outside this decision), and never a voice meant to sound like an actor, a
  celebrity, a character or any game's voice.
- A voice description or prompt **names no game, studio, actor, character, film or brand**, asks
  for no "style of" anything, and asks for **no national or regional accent**: the factions have no
  geography (GDD), and an accent per side would echo a well-known game's stereotyped sides.
  Character comes from timbre, pace, energy and the radio edit.
- The tool refuses a voice whose type is not premade or Voice Design. ElevenLabs' voice object
  carries a category field (for example `premade`, `generated`, `cloned`, `professional`); V2
  confirms the exact values against the live API and pins the allowed ones in the tool.
- At most two voices per faction, so a side sounds like one unit type's radio crew.

### 4. Lines
- Original, short, generic radio phrases of one to four words, about **6 to 8 per faction**, split
  into select lines and order lines. Lane s9 writes the list; this ADR sets the rules.
- **Ironward:** heavy and industrial: low, steady, unhurried, a little gruff. **Facet:** fast and
  precise: clipped, calm, exact. Words and voice both follow the side (GDD).
- **No line list copied or adapted from any game.** The screen (lead and art-director, recorded in
  the CREDITS row) checks each line and the set as a whole against the well-known acknowledgement
  sets of Command & Conquer and Red Alert units (every game of both series) and of other RTS
  series (StarCraft, Warcraft, Age of Empires, Company of Heroes, Dune and similar): a line that is
  a known catchphrase, a joke line or a character's signature, or a set that matches theirs in its
  phrases, order or delivery, is replaced. The screen searches each exact phrase with "RTS" and
  the series names before the line is generated. The repository never quotes those games' lines.
- "Yes, commander" alone is a generic phrase and is allowed. Plain military radio words
  ("Moving", "On my way", "Acknowledged") are allowed one at a time; the screen judges the set.
- No line names a real person, place, nation, brand or another game's faction or unit; unit
  names come from `data/units/` (ADR 0049) and are not spoken in version 1.
- English only in version 1. Lines are not translated; another language is a new row.

### 5. Files, formats and credits
- Files: `assets/audio/voice/<faction id>/<line id>.wav`, so `assets/audio/voice/fossil/` and
  `assets/audio/voice/renew/`. Mono, 16-bit WAV at 22,050 Hz (speech after the radio edit needs
  no more; 44,100 Hz only if the plan offers no 22,050 Hz output), trimmed to the speech with
  2 ms fade in and a short fade out, peak-normalised to **-1 dBFS** like every effect row. Lines
  are matched in level by ear at Michael's check and by each set's `volume_db` in data, as the
  effects are; no LUFS target is introduced. A line is at most about 1.5 s.
- Budget: about 16 lines at about 1 s mono 22.05 kHz 16-bit is under 1 MB before import
  compression, inside ADR 0041's 12 MB.
- Allowed edits: trim, fades, resample, peak normalise, and an optional light radio edit (a band
  pass, at most gentle saturation). Nothing whose purpose is to change or hide where the audio
  came from (§6).
- **CREDITS row per file**, following ADR 0051 §4's AI rows:
  - File: the path. Author: "ElevenLabs text to speech, directed by AppCode ApS". Source:
    "ElevenLabs API (text to speech), account of AppCode ApS".
  - Licence: **"AI-made with ElevenLabs (paid plan, commercial licence), no copyright claimed by
    AppCode ApS"**.
  - Notes: the voice name and type (premade or Voice Design; for Voice Design the description
    used), the voice id, the model id, the voice settings, the output format, the date, the plan,
    **the exact line text**, every edit (trim, fades, radio edit with its numbers, resample,
    normalise), and "Screened: no match to another game's lines" with who screened and when.
- **No copyright claimed by AppCode ApS**, mirroring ADR 0051 §5, and the files are outside ADR
  0046's "all rights reserved". Why: ElevenLabs' "you retain all rights in and to your Output" only
  settles rights *between us and ElevenLabs*; it does not make the output a protected work, and
  output made by a machine from a two-word prompt has little or no human authorship under EU
  copyright law. Output may also not be unique across users, so another user may hold near-equal
  audio; a reservation we could not enforce would mislead readers of `assets/LICENSE.md`. The line
  texts are too short to be works. The game's name, logo and own-made assets stay protected.
- `assets/LICENSE.md` gains the ElevenLabs marking beside the Figma AI one in its AI-made
  paragraph, in V2 with the first files.

### 6. Transparency and provenance
- The Licences screen (ADR 0043 §7, the game's credits) carries the line "Unit voices are
  AI-generated with ElevenLabs." (row V3), in the shipped build from the first build that holds a
  line. The store listing names AI-made voice content if the store's policy asks (Phase 7 release
  checklist, beside ADR 0051's art note).
- Provenance is kept: the files keep any metadata, watermark or provenance signal the API returns
  (none is stripped on purpose); the manifest keeps each line's request details and, when the API
  returns them, its request or history id; the untouched API response of each shipped line is kept
  in the repository (§7). If the API's response carries metadata that the shipped WAV cannot carry,
  V2 stops and asks the lead before choosing a format.
- The EU AI Act is the policy's reference. The architect's reading (not fetched by the lead, to be
  checked in Phase 7): the Act's machine-readable marking duty is the provider's (ElevenLabs), and
  the deployer's disclosure duty covers deep fakes of real people, objects, places or events, which
  fictional unit lines are not. The credits line and the CREDITS rows disclose it anyway, which
  also meets the policy's "would materially mislead" test.

### 7. How the lead generates the lines (`tools/voicegen/`)
- A small, reviewed tool in `tools/voicegen/` (MIT, like `tools/sfxgen/`), in two parts:
  - **fetch** (`scripts/gen-voices.sh`): sends one text-to-speech request per line to
    `https://api.elevenlabs.io` through the session's proxy, which adds the `xi-api-key` header. The
    script holds no key: it reads no key variable or file, has no key option, never sets that
    header, never prints request or response headers (no verbose transfer mode) and logs only the
    line id, the HTTP status and the byte count. A 401 or 403 means "key missing or refused": it
    stops and says so (CLAUDE.md: never work around a missing secret). It stores the untouched
    response per line under `tools/voicegen/raw/<faction id>/`.
  - **process** (GDScript, run headless like `gen_sfx.gd`): turns the raw responses into the
    shipped WAVs (§5's edits, all numbers from the line files) and writes the manifest. It is
    deterministic, so `--check` proves the shipped files equal the processed raw ones without a
    network call, and its tests run on fixture audio in `tests/`.
- Inputs: one line file per faction under `tools/voicegen/lines/` (line id, text, select or order,
  voice id and type, model id, voice settings, output format, edits). Manifest:
  `tools/voicegen/manifest` (format chosen in V2), one entry per shipped file: line id, text,
  voice id, voice name and type, model id, settings, output format, date, plan, request or history
  id, the raw file's SHA-256 and the shipped file's SHA-256. Fetching a line again replaces its
  entry; text to speech is not repeatable, so a shipped file is only ever replaced on purpose.
- `--dry-run` prints the request bodies (line text, voice id, settings) without a network call;
  `--line ID` fetches one line. Generation costs credits, so the lead fetches each line once and
  again only for a line Michael rejects.
- **Never run in CI**: no workflow calls it, and a project test fails if a workflow names
  `gen-voices` or `tools/voicegen`. `tools/voicegen/` is excluded from every export preset.
- **Michael's check before merge** (the look and sound rule): the V2 PR lists every line's text;
  the lead plays them to him on the phone preview (selecting and ordering units of each side), and
  the PR merges only after his answer. A rejected line is regenerated or replaced.

### 8. Security
- The key lives only in the cloud environment's network secrets (host `api.elevenlabs.io`, header
  `xi-api-key`), added by Michael. CLAUDE.md's secret rule applies in full: the key is never read,
  printed, logged, committed, pasted into the chat or written into a file, a command line or an
  environment variable by any agent. No agent asks Michael to paste it.
- Nothing in the repository depends on the key: the game, the tests, verify.sh and CI run without
  it. Without the secret, V2 is blocked and says exactly that.
- A key that leaks is revoked by Michael in the ElevenLabs dashboard; the tool needs no change.

### 9. Where it lives in the game (high level; V1's row holds the exact rules)
- View and audio only: `game/view/audio/` and `game/ui/`. `game/sim` and `native/` never know about
  voices; no Command, no hash, no `defs_hash` change; the AI never plays lines.
- A line plays for the **local player's own** selections and own Commands only, at most **one line
  per group order** (one `submitted`, whatever the group size), with a cooldown, a rotation through
  the set without a random generator (as ADR 0041 §4's variants), **no overlap** (a line never
  starts over another line), and a priority that keeps combat sounds from cutting a line. A
  restore (`submit_logged`) plays nothing, as today.
- Per-faction line sets in data (a view-side `.tres` beside `data/audio_ui_sounds.tres`; view data,
  never loaded by `game/sim`, not in `defs_hash`); the local player's side picks the set.
- A fifth bus **`Voice`**, sent to Master, set by a **Voices** slider in Settings (step 0-10 like
  Sound and Music, save key `voice_step` in the `settings` section, ADR 0042), step 0 mutes it.
  The pause menu's Sound and Music chips stay as they are.
- **The click stays until the voices are ready:** while a faction's set is empty, an order plays
  the order chirp as today; once it has lines, the line replaces the chirp for that faction.
  Selection stays silent until then.
- Naming: in ADR 0041's code a "voice" is a pooled player (`VoicePool`, `world_voices`,
  `ui_voices`). The new code calls the spoken files **lines** and their sets **line sets**, and
  keeps "voice" for the pool and the bus.

Note, 2026-11-30 (row UV1, Michael's lines of that day): the same own unit tapped again and again
(the 4th tap in a row, each within 3 s of the one before; numbers in `UnitVoiceSettings`) answers
with an annoyed line instead of nothing: a select acknowledgement, inside §1's select-and-order
scope, under every rule of this section (one line at a time, own units only, a fixed turn). The
lines are per side and per unit class (any, vehicle, infantry), screened as §4 says, and ship as
Ogg (Amendment 1, A4).

## Consequences
- Units answer with spoken lines; the battlefield feels manned. The tutorial, missions and
  menus stay text with chirps.
- The project depends on a paid ElevenLabs plan only while lines are made; shipped files need no
  account at run time.
- New paths and rules for later rows: `assets/audio/voice/`, the `Voice` bus, `voice_step`,
  `tools/voicegen/` (excluded from export), a CREDITS marking that the asset tests must accept:
  `tests/project/test_audio_assets.gd` (a third folder and the new licence),
  `tests/project/test_credits_ai_rows.gd` (today every "AI-made" row must be Figma's) and
  `tests/ui/menu/test_licences_credits.gd` (its closed licence list) all change in V2.
- The risk accepted: the lines can be copied by others without recourse; a premade voice may be
  heard in other products; a designed voice can come out close to a real person's by chance; the
  screen in §4 lowers but does not remove the risk that a line or its delivery reminds players of
  another game.
- Generation costs credits, and a line cannot be made again identically: the raw responses and the
  manifest are the record.

## Alternatives considered
1. **Recorded human voices** (Michael, the team or a hired actor). Not chosen by Michael; a hired
   actor needs a contract, and a clone of a team member's voice is excluded by §3.
2. **CC0 or CC-BY voice packs.** Few fit two invented sides, and generic packs are widely reused.
3. **Synthesised "radio speech" from sfxgen.** Keeps everything in the repository but is not the
   human lines Michael asked for.
4. **Claim all rights reserved on the AI files.** Rejected in §5: unenforceable and misleading.
5. **Voice Library voices.** Rejected in §3: extra addendum terms and another person's voice.

## Open points (for the lead)
- The plan tier, and whether rights survive a downgrade (§2): asked in V2, read again in Phase 7.
- The exact category values and output formats of the API (§3, §5): confirmed in V2 against the
  live API, never assumed.
- Whether the API returns any embedded provenance metadata in the chosen format (§6): V2 checks
  the first response and stops if the WAV cannot carry it.

## Amendment 1 (2026-11-30): commander event lines
Status: **accepted, 2026-11-30** (Michael: "1a 2a 3a 4a ja", relayed by the lead). Plan:
`docs/plans/2026-11-30-commander-voice.md` (rows CV1-CV10). The accepted text above stays
unchanged; where it differs, this amendment holds for commander event lines.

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

Note, 2026-11-30 (Michael: "Ogg", plan row CV7b): commander lines, and the annoyed lines of row
UV1, ship as Ogg Vorbis instead, `<faction>_cmd_<event>_<n>.ogg` (and `<faction>_annoyed_<n>.ogg`):
mono, 22,050 Hz, the processed WAV encoded by `ffmpeg -c:a libvorbis -q:a 3 -ac 1` with the
bitexact flags, imported without a loop. The record of such a file is `processed_sha256` in the
manifest, the hash of the processed WAV the tool alone makes; the Ogg's own bytes may differ by
encoder build and are not compared. The unit lines of §5 stay WAV. As WAV the new lines would
have passed the 20 MiB budget (about 20.75 MiB); as Ogg all audio is about 16.9 MiB.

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
