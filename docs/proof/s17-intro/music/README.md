# Intro and menu music: 3 ElevenLabs Music previews (proof only; Michael picks one)

Made on 2026-11-29 through `POST /v1/music` (`output_format=mp3_44100_128`), on the Creator plan,
under Michael's decision of 20:50Z: "lige nu er spillet kun til individual use så det er okay"
(right now the game is for individual use only, so it's okay). This is development use. **The
release gate in ADR 0058 §8 must be met before any public or commercial distribution.** The plan
guard passed before the requests (tier `creator`, status `active`). The key was never printed.

| File | Request | Seed | BPM (prompted) | Character | Length | Loudness | Song-Id |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `music-v1.mp3` | `music-v1.json` | 1251 | 125 | industrial rock march: metallic hits, marching snare, distorted power chords | 84.0 s | -11.0 LUFS | XCipx9qGe3MKF9140KDN |
| `music-v2.mp3` | `music-v2.json` | 1302 | 130 | more electronic: a pulsing synth-bass arpeggio, big gated drums, synth stabs | 84.0 s | -13.7 LUFS | zexcvLWkLcvgNBVmPeIo |
| `music-v3.mp3` | `music-v3.json` | 1223 | 122 | heavier stomp: anvil-like percussion, low brass-like synths, a snare roll intro | 84.0 s | -13.0 LUFS | OfcdGlL1hSTkXkUCAJv9 |

**Structure** (a `composition_plan` on `music_v2_5`), the same for each:
- `[Intro]` 0 to 20 s: builds up, and plays under the intro film.
- `[Main]` 20 to 52 s: full energy.
- `[Loop]` 52 to 84 s: the same groove, asked to end on the downbeat so it loops to its own start.
  This is the menu loop (row M2), which joins it with no gap.

**Prompt rule:** genre, tempo, instruments and mood only. No game, studio, composer, track, album,
label or artist is named (ADR 0058 §9; Music Terms §2.1). Each request names its section styles and
excludes vocals, choirs and lyrics.

**Screening:** no one has listened to these yet. The lane cannot judge by ear whether a track sounds
like a known piece. Michael and the lead listen before a pick, and a track that sounds like any game
soundtrack is discarded. The Loop section's join is also only checked by ear (M2 trims it to a bar).

**Credits:** `character_count` read 501 before and after the three requests, and again 20 s later.
Music use did not show in that count yet. The pricing FAQ says Eleven Music "uses about 900 per
minute", so the estimate is about 3 x 1.4 min x 900 = about 3,800 credits. Michael's usage page
shows the real figure.
