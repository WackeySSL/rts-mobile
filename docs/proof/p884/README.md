# P884 proof: the missile smoke trail

Each sheet: left is before (origin/main `c8bd9f562`), right is after (branch `claude/p884-trail-wt`,
head `7f9921d13`). Both sides are 2x crops (nearest) of the 2560x1440 shot (device scale 2), centred on
the missile. Made with `tools/capture/projectile_capture.tscn`; on this branch only the tool got two
proof flags: `--ticks=N` (flight ticks of the shot) and `--after=K` (K ticks after the shot has landed).

| Sheet | Case |
| --- | --- |
| `breaker-mid-zoom100.png`, `breaker-mid-zoom075.png` | breaker missile, 7 ticks in flight |
| `breaker-late-zoom100.png`, `breaker-late-zoom075.png` | breaker missile, 11 ticks in flight (late) |
| `breaker-after-zoom100.png` | breaker, 2 ticks after impact (the fade) |
| `wildcatter-late-zoom100.png`, `wildcatter-late-zoom075.png` | wildcatter rocket, 6 ticks, the last tick of its flight |
| `wildcatter-after-zoom100.png` | wildcatter, 2 ticks after impact |
| `breaker-portrait-zoom100.png`, `breaker-portrait-zoom075.png` | breaker, 1440x2560 portrait, 9 ticks |

## Honest read

- It reads as a soft, continuous ribbon of warm-grey smoke at zoom 1.0 and 0.75, in landscape and portrait.
  Puffs overlap enough that no single dot shows. It starts at the nozzle (over the flame) and tails off to
  nothing at its far end, which is what the plan asks for.
- Weight: about right for a late shot; slightly heavy and a little dark/brown at the thick middle at zoom 1.0
  (late flight, the ribbon is about 14 px wide and 90 px long). The edge shows a mild lumpiness from the flipbook
  frames. If Michael finds it heavy: `proj_trail_alpha` (0.55) or `proj_trail_tint` in `data/life_settings.tres`.
  It is not too light.
- Mid flight at zoom 0.75 is a shorter ribbon, as the missile has flown less; fine.
- The wildcatter trail is drawn under the target building (it is before the bodies in the layer, and the building
  is a sprite over the layer): correct, but the trail seems to end at the building.
- After impact (2 ticks, about 130 ms), the breaker's trail is mostly hidden under the impact dust; only a small
  tail shows on the left of the cloud. The fade itself is better seen in the unit tests (the tail ends within the
  trail time). A frame 4-5 ticks after impact would show it better, but the dust is then also there.
- Sand: the shot map (`skirmish_kestrel_flats`, origin tile 20,30) has grass only under every shot; there is no
  sand under a shot, so "trail on sand" is not shown. The trail tint (#8C8075 at alpha up to 0.55) is darker
  than the sand (luma 186) and the grass (127), so it should read on both, but this is not pictured.
- The launch shots (`a-*-launch-*` in the capture dir, not committed) show a single puff: the trail needs motion.
