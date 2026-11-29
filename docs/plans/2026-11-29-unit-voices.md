# Plan: Unit voice lines

Date: 2026-11-29. Author: architect, on branch `claude/adr-0057-ai-voices` (base `main` at
4448848f).

Decision: `docs/adr/0057-ai-voice-lines-elevenlabs.md`, **accepted** 2026-11-29 (Michael's
decision, relayed by the lead). Lane s9 plans V1's exact behaviour and the list of lines; this plan
keeps V1 high-level and leaves those rules to its row.

It builds on ADR 0041 (AudioService, buses, `VoicePool`, `UiSounds`' order chirp), ADR 0042 (the
save file's `settings` section), ADR 0043 §5 and §7 (Settings and Licences screens) and ADR 0051
(the AI-made CREDITS pattern).

## Goal
Michael, 2026-11-29: "Det må godt være yes commander og andre menneske lyde for at enhederne
flyttes." Units answer the local player's selections and orders with short spoken lines instead of
the order chirp. The chirp stays until the lines exist.

ROADMAP: no checkbox; this extends Phase 5's finished audio. Scope guard (to the lead's follow-up
list, not these rows): mission radio voice (ADR 0056 question 12, needs a new decision), spoken
unit names, translated lines, per-unit-type sets, voiced tutorial.

## Affected modules
- `game/view/audio/` (`UiSounds` or a new sibling for lines, `VoicePool` for the line player),
  `game/ui/menu/` (`SettingsScreen`, `MenuPrefs`), `default_bus_layout.tres` (bus `Voice`).
- `data/`: a view-side line-set `.tres` per faction (or one table keyed by faction id) and
  `data/audio_settings.tres` (the Voices default step and the line rules' numbers).
- `tools/voicegen/`, `scripts/gen-voices.sh`, `assets/audio/voice/fossil/`,
  `assets/audio/voice/renew/`, `assets/CREDITS.md`, `assets/LICENSE.md`, `export_presets.cfg`.
- Never `game/sim`, `native/`, `game/ai` or `game/core` beyond reading `CommandQueue.submitted`.

## Command and data changes
- No Command, no sim state, no hash, no `defs_hash` change. The view listens to
  `CommandQueue.submitted` (already there) and to the local selection.
- New view data: the line sets (streams per faction, select and order lists) and the rule numbers
  (cooldown, priority, level). Empty sets on V1's merge.
- Save: `settings/voice_step` (int 0-10), default in `data/audio_settings.tres`.

## Test plan (what is proven headless)
- V1, under the dummy audio driver on scripted selections and Commands: an empty set plays the
  order chirp and no line; a filled set (fixture streams in `tests/`) plays one line and no chirp;
  a group order of N units plays one line; the cooldown and the no-overlap rule hold; the rotation
  is fixed (no random generator); an enemy's or the AI's Command plays nothing; `submit_logged`
  plays nothing; combat cues never steal the line player; the Voices step sets the `Voice` bus,
  is saved and restored, and step 0 mutes; no allocation per frame (the existing guard pattern);
  `test_sim_purity` stays green.
- V2: the processing step on fixture audio (trim, fades, normalise to -1 dBFS, resample, radio
  edit) is deterministic and `--check` finds a changed file; the line files and manifest are
  complete (every shipped WAV has an entry and a CREDITS row with every field of ADR 0057 §5); the
  asset scans accept `assets/audio/voice/` with the ElevenLabs marking and nothing else; no
  workflow names `gen-voices` or `tools/voicegen`; `tools/voicegen/` is in every export exclude
  filter; the tool's source holds no key option and no header write (a scan).
- V3: the Licences screen shows the AI voice line whenever a voice file exists.
- Not provable headless: how the lines sound, the screen against other games, the live API. Those
  are Michael's listening check and the lead's screen.

## Rows
| Row | What | Depends | Blocked on |
| --- | --- | --- | --- |
| V1 | **The voice-acknowledgement system** (view and audio only, never `game/sim`): select and order lines, one line per group order, cooldown, rotation, no overlap, priority against combat sounds; per-faction line sets in data (empty at merge); the Voices slider in Settings with its save key `voice_step` and the `Voice` bus; the order chirp kept while a faction's set is empty; tests. Exact rules from lane s9. | ADR 0057 merged | lane s9's behaviour notes |
| V2 | **`tools/voicegen` and the first lines** for both factions: the fetch script and the processing tool (ADR 0057 §7), the line files and manifest, 6 to 8 lines per faction from s9's list after the screen, the WAVs, a CREDITS row per file, the `assets/LICENSE.md` exclusion, the three asset tests extended, the export exclusion, the CI scan; **Michael's listening check** on the phone preview before merge. May split into V2a (tool, no files) and V2b (lines). | V1 | Michael's key in the network secrets; his plan tier |
| V3 | **The credits line** on the Licences screen: "Unit voices are AI-generated with ElevenLabs." Plus `docs/HOW_TO_PLAY.md` only if a control changes (none should: the Voices slider is a setting, not a control; the lead decides if it needs an entry). | V2 (or with V2b) | - |

V1 and V2a can run in parallel lanes (V2a touches only `tools/`, `scripts/` and tests). V2b waits
for both and for the key. V3 lands with or after V2b, never before a shipped line.

## Risks
- The key is missing or refused: V2 stops and says so; nothing else is blocked.
- A line or its delivery resembles another game's: the screen in ADR 0057 §4, and Michael's check.
- A designed voice resembles a real person by chance: Michael's check; regenerate.
- The asset tests reject the new marking or folder until V2 edits them; V1 ships no voice file, so
  V1 is not affected.
- Naming: `VoicePool`'s "voices" are players; the new code says "lines" (ADR 0057 §9).
- Text to speech is not repeatable: the raw responses and the manifest are the only record, so
  they are committed with the files.
- Credits: each regeneration costs ElevenLabs credits; the lead regenerates only rejected lines.
