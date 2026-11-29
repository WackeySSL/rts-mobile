# M3: 12 in-match tracks (proof only; Michael hears and screens every one)

Made on 2026-11-29 with ElevenLabs Music (`POST /v1/music`, `music_v2_5` composition plans,
`mp3_44100_128`), in the style of the picked `music-v1`. Michael asked at 20:55Z: "lav mere musik
som dette til inde i selve spillet, lav 12 forskellige numre man kan vælge imellem inde i spillet i
forskellige hastigheder og beats som passer til spillet" (make 12 more tracks like this one for use
inside the game, to choose between, at different tempos and beats that suit the game).
- **Rules:** the plan guard passed (tier `creator`, status `active`), no names in any prompt (only
  genre, tempo, instruments and mood; vocals, choirs and lyrics excluded), development use under
  the **release gate of ADR 0058 §8 check 6**. The key was never printed.
- **Structure:** each track has a 4-bar `[Intro]`, a `[Loop A]` and a `[Loop B]` that returns to
  A and ends on the downbeat. The section lengths are whole 4/4 bars at the prompted tempo, so the
  **nominal loop runs from the end of the intro to the end of the file**. Whether the model kept the
  tempo, and so whether the seam is clean, has not been checked; M4 trims each chosen track to a
  measured bar and tests the seam.
- **Size:** the two figures are the Ogg Vorbis sizes at the musgen encoding (`-q:a 3`) and at
  `-q:a 0`. All 12 together are **19.6 MB at q3** and **11.6 MB at q0** (about 1 MB
  each, the lead's budget), added to the APK and to the web download. Nothing is in `assets/` yet.
- **Credits:** the account's `character_count` went from 3,966 before to 20,453 after, so about
  **16,500 credits** for the 12 (the count can lag). Two extra requests from a script glob error were
  refused with HTTP 422 (validation) and made nothing.
- **Screening:** no one has listened yet. Michael hears every track and screens it for resemblance to
  known game music before any track ships.

| File | Working title | BPM (prompted) | Feel | Nominal loop | Length | LUFS | Seed | Song-Id | Ogg q3 / q0 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `t01.mp3` | Cold Derricks | 95 | slow tense build | 10.104 s to 121.248 s (2526 ms bars) | 121.3 s | -13.5 | 3001 | d0qEJdC3IiKzTfGlDmDk | 1.54 / 0.92 MB |
| `t02.mp3` | Dust Line | 100 | slow tense, sparse | 9.600 s to 120.000 s (2400 ms bars) | 120.0 s | -17.0 | 3002 | A3G76sOPBTKErw4dpOAD | 1.51 / 0.87 MB |
| `t03.mp3` | Iron March | 115 | mid march | 8.348 s to 118.959 s (2087 ms bars) | 119.0 s | -10.9 | 3003 | 7SPnHOxQludsbgKt6nJE | 1.72 / 1.02 MB |
| `t04.mp3` | Grid Down | 120 | mid march, electronic | 8.000 s to 120.000 s (2000 ms bars) | 120.0 s | -12.0 | 3004 | LSe5VFHZYX4fF28I8Bpb | 1.71 / 1.04 MB |
| `t05.mp3` | Ridge Assault | 132 | driving rock | 7.272 s to 119.988 s (1818 ms bars) | 120.0 s | -11.2 | 3005 | dN9zchKsAciIogDoMnXZ | 1.71 / 1.01 MB |
| `t06.mp3` | Flare Stack | 138 | driving rock, industrial | 6.956 s to 119.991 s (1739 ms bars) | 120.0 s | -11.3 | 3006 | PXUJN6cqzTQ0ziJrhZNk | 1.68 / 1.00 MB |
| `t07.mp3` | Breach Point | 148 | fast action | 6.488 s to 120.028 s (1622 ms bars) | 120.0 s | -13.2 | 3007 | SLPdOQL90TwmEo6fFLjk | 1.75 / 1.04 MB |
| `t08.mp3` | Overcharge | 152 | fast action, electronic | 6.316 s to 120.004 s (1579 ms bars) | 120.0 s | -10.6 | 3008 | cTmb8AfnbnWioskVZI01 | 1.71 / 1.02 MB |
| `t09.mp3` | Turbine Pulse | 124 | electronic pulse | 7.740 s to 119.970 s (1935 ms bars) | 120.0 s | -13.3 | 3009 | TtVHD5DGgCcavGu72GPs | 1.57 / 0.94 MB |
| `t10.mp3` | Pumpjack Stomp | 105 | heavy stomp | 9.144 s to 118.872 s (2286 ms bars) | 119.0 s | -11.2 | 3010 | XdlqvHte2ujDXkWvAB1Y | 1.67 / 0.98 MB |
| `t11.mp3` | Low Pressure | 90 | dark ambient-percussive, quiet phases | 10.668 s to 120.015 s (2667 ms bars) | 120.1 s | -17.5 | 3011 | xUYrtVhN5TnmsBSI7G9o | 1.43 / 0.82 MB |
| `t12.mp3` | Last Reserve | 140 | heavy industrial, climax | 6.856 s to 119.980 s (1714 ms bars) | 120.0 s | -10.6 | 3012 | FgQnP1mn7E5s7DqXDbD1 | 1.64 / 0.97 MB |
