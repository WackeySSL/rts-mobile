# ElevenLabs Music provenance (`tools/elevenmusic/`)

The record of every ElevenLabs Music file that ships (ADR 0058 §9; plan rows M1 to M3): the menu
and intro track (`menu`) and the 12 in-match tracks of `data/music/match_tracks.tres`. Nothing
here runs: music is generated with the ElevenLabs API by the lead under the plan guard, and the
files are trimmed and encoded by hand as each manifest entry says. Every export preset leaves this
folder out.

- `manifest.json`: one entry per shipped file: path, track id, Song-Id, seed, model, request, the
  measured tempo and bar, the loop start and end in samples, the edits, who picked it and who
  screened it, and **`music_licence`**. While it says `creator-dev`, the release gate of ADR 0058 §8
  check 6 is not met, and row R1's release check refuses the build.
- `requests/<file>.json`: the exact request body sent to `POST /v1/music`. It names only genre,
  tempo, instruments and mood, never a game, studio, composer, track or artist.

The loop points come from a beat analysis of the decoded track: the tempo from the onset
envelope, the bar phase from a comb over the bar lines, and the loop as the pair of bar lines
(4-bar multiples) whose preceding bars sound most alike. `tests/view/audio/test_music_assets.gd`
and `tests/view/audio/test_match_music_assets.gd` pin them and check each seam by decoding across
it. The in-match loop starts sit on whole 10 ms (whole samples at 44.1 kHz), because the catalog
stores them in milliseconds.
