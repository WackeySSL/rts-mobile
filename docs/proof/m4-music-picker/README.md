# M4: Battle music picker (proof only, never merged)

Branch `claude/m4-music-picker`. Settings > BATTLE MUSIC opens this list: Shuffle (the default)
and the 12 M3 tracks by working title, one ON/OFF button each (48 dp), exactly one ON. Shot on the
`android_6in` profile (2400x1080 and its portrait twin 1080x2400) with "Iron March" chosen. The
12 rows come from `data/music/match_tracks.tres` with stand-in streams, because the M3 files are not
in `assets/` yet; a shipped build shows the entry only once a track file is present.

- `m4-music-picker-portrait.png`: every row fits.
- `m4-music-picker-landscape.png`: the list scrolls (bar at the right edge).
