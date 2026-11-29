# Narrator: 3 Voice Design previews (proof only; Michael picks one)

Made 2026-11-29 with ElevenLabs Voice Design (`POST /v1/text-to-voice/design`), after the plan guard
passed (tier `creator`, status `active`). One request returns three designed voices. There is no
Voice Library voice and no clone. `should_enhance` was false, so the description below was used as
written.
- **Model:** `eleven_multilingual_ttv_v2`. **Seed:** 58. **Format:** `mp3_44100_128`.
- **Description:** "A calm, low, middle-aged narrator with a neutral English accent that does not
  place him in any country or region. Measured documentary pace, warm but serious, a little gravel
  in the voice, very clear diction. Understated, not a movie-trailer voice. Studio quality, no
  background noise."
- **Text** (approved lines 1 and 5, in one take): "High above the valleys runs the Treadline: a worn
  strip of highland, and under it, the deep fields. ... Oil and gas against wind and sun. Choose
  your side."

| Voice | Full take | Line 1 | Line 5 | Length | generated_voice_id |
| --- | --- | --- | --- | --- | --- |
| 1 | `narrator-v1.mp3` | `narrator-v1-line1.mp3` | `narrator-v1-line5.mp3` | 10.2 s | Ta6uZbMoajT9aL7EM4zy |
| 2 | `narrator-v2.mp3` | `narrator-v2-line1.mp3` | `narrator-v2-line5.mp3` | 12.0 s | nAMsIQnDR2hOdnE6xBC |
| 3 | `narrator-v3.mp3` | `narrator-v3-line1.mp3` | `narrator-v3-line5.mp3` | 12.1 s | ykYKx9Ifabj5WuyL1J4I |

- **The line files** are cut from the full take at the longest pause between 4 and 9 s
  (ffmpeg silencedetect, -35 dB), with stream copy and no re-encode. The full take is the
  reference: if a cut sits a syllable off, judge by the full take.
- **The credit count** (`character_count`) read 346 before and right after the request. Either the
  previews did not show in the count, or it updates later.
- **After Michael's pick,** that preview becomes a saved voice through
  `POST /v1/text-to-voice` with its generated_voice_id. ElevenLabs keeps previews only for a limited
  time, so if the id has expired, the same description and seed are run again. The five lines are
  then made through `tools/voicegen/` (ADR 0057 §7), and Michael hears every line.
