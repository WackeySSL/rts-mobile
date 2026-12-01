# Voice line tool (`tools/voicegen/`)

Makes the unit voice lines (ADR 0057, plan `docs/plans/2026-11-29-unit-voices.md`) with ElevenLabs
text to speech. **It never runs in CI**: no workflow names it (a test in
`tests/tools/voicegen/test_voicegen_guards.gd` fails if one does), and every export preset leaves
`tools/voicegen/*` out of the build.

## Files
- `lines/<faction>.json`: one line file per faction (`fossil`, `renew`). It holds the model id,
  the output format (`pcm_<rate>`: raw 16-bit mono PCM), the voices (id, name, type `premade` or
  `generated` for Voice Design, and the Voice Design description), the voice settings, the edits
  and the line list (`id`, `text`, `kind` `select`, `order`, `commander` or `annoyed`, `voice_id`).
  An `annoyed` line (UV1: the same own unit tapped again and again) names its `units`: `any`,
  `vehicle` or `infantry`. A
  `commander` line (ADR 0057 Amendment 1) also names its `event` (one of `CommanderEventDef.IDS`)
  and, for `unit_ready` only, may name `count_min` (1 to 4, 4 = four and more). A line may lay its
  own `settings` or `edits` over the file's (a commander line that needs more room changes only
  its own `max_seconds`; the voice and its settings stay the side's). Every number the processing
  uses lives here.
- `screen/denylist.json`: the deny-list screen every line's text passes (`LineScreen.gd`, checked
  by `tests/tools/voicegen/test_line_screen.gd`): banned whole lines, words and word pairs, short
  generic fragments that name no game. It is on top of the web search per exact phrase that each
  line's `screen` field records.
- `raw/<faction>/<line>.pcm`: the untouched API response; `<line>.meta.json`: date, plan tier,
  request and history ids, the voice's live category. Both are committed: text to speech cannot be
  repeated, so they are the record.
- `manifest.json`: one entry per shipped file (line, text, voice, model, settings, format, edits,
  date, plan, request and history ids, the raw and the shipped SHA-256). Written by the process
  step, never by hand.
- A line's `container` edit (`wav` when absent, or `ogg`): the commander and annoyed lines ship as
  Ogg Vorbis (Michael, 2026-11-30; ADR 0057 Amendment 1, A4): the processed WAV goes through
  `ffmpeg -c:a libvorbis -q:a 3 -ac 1` with the bitexact flags (`--ffmpeg PATH` or
  `VOICEGEN_FFMPEG`; exit 5 when it or libvorbis is missing). Its manifest entry adds
  `processed_sha256`, the processed WAV's hash and the line's record; `--check` compares that and
  that the `.ogg` exists, needs no encoder, and never compares the Ogg's bytes.
- `assets/audio/voice/<faction>/<line>.wav` (or `.ogg`): the shipped lines (mono, 16 bit, 22,050 Hz, peak at
  the line file's `peak_dbfs`).

## Edits (`edits` in a line file)
`out_rate` (22050 or 44100), `trim_threshold_dbfs` and `trim_pad_ms` (trim to the speech),
`fade_in_ms`, `fade_out_ms`, `peak_dbfs` (below 0), `max_seconds`, and `radio`: `null` or
`{"low_cut_hz", "high_cut_hz", "drive"}` (one-pole band pass and gentle tanh saturation; 0 turns
each part off). Order: resample, radio, trim, fades, normalise.

## How the lead runs it
The key is never in the repository, the chat, a log, a file, a command line or a variable. The
session's proxy adds it to requests for `api.elevenlabs.io` from the environment's network secret.

1. Fill the line list in `lines/<faction>.json` (screened first, ADR 0057 section 4).
2. `bash scripts/gen-voices.sh --dry-run`: prints each request; no network call.
3. `bash scripts/gen-voices.sh` (or `--line ID`): first reads the plan
   (`GET /v1/user/subscription`, only `tier` and `status`) and **stops** on a free or unknown tier,
   a status other than `active` or a failed call. Then it checks each voice's live category against
   its type, and only then sends one text-to-speech request per line. It logs the line id, the HTTP
   status and the byte count; a 401 or 403 stops it ("key missing or refused"). Each request costs
   credits: fetch a line again only when Michael rejects it.
4. `bash scripts/process-voices.sh`: writes the WAVs and `manifest.json` (no network call).
5. Add a CREDITS row per WAV (ADR 0057 section 5) and play every line to Michael before merge.

`bash scripts/process-voices.sh --check` writes nothing and names every WAV or manifest that does
not equal the processed raw files. Like `gen-sfx.sh --check`, the bytes are equal on one platform
and Godot version (the radio edit uses the C library's `tanh`), so it is a local tool, not a CI gate.
