# M4: Battle music playlist (proof only, never merged)

Branch `claude/m4-music-picker`. Settings > "BATTLE MUSIC: n OF m ON" opens this list, one row per
track: the title, a PLAY button (it reads STOP with a square while that track plays) and ON/OFF.
ON/OFF picks the tracks a match shuffles between: all are ON by default, and the last ON one cannot
be switched off ("KEEP AT LEAST ONE TRACK ON"). Shot on the `android_6in` profile (2400x1080 and
its portrait twin 1080x2400) with Iron March previewing (STOP) and Dust Line and Overcharge OFF.
The 12 rows come from `data/music/match_tracks.tres` with stand-in streams, because the M3 files
are not in `assets/` yet.

- `m4-music-picker-portrait.png`: every row fits.
- `m4-music-picker-landscape.png`: the list scrolls (the bar is at the right edge).
