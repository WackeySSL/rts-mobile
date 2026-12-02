# P888 proof (round 2): muzzle flash, launch puff, impact flash

Before = a9e4cd542 (P883 base). After = e59d73806 (P888 round 2). Captured with
`tools/capture/projectile_capture.tscn --phases=shot,impact` (phases on this proof branch only): the
capture stops on the tick whose events hold the SHOT or the IMPACT, so each flash is at age 0 (full).
Cases tank, breaker, artillery, landscape 2560x1440 at zoom 1.0 and 0.75; one portrait (breaker,
1440x2560). Sheets: top row shot, bottom row impact; columns before/after at zoom 1, then at 0.75.
`crop4x-*`: 4x crops at zoom 1 (left before, right after). Only age 0 is shown; the fade is pinned
by tests (muzzle 40 ms hold, gone at 100; impact 20/80).

Honest read:
- Tank muzzle: the flash now starts on the barrel tip and bursts outward along the barrel line; a
  hot white-yellow core with an orange rim. Punchy, about the old star's size, no gap. It reads more
  ragged (a spray) than the old tidy star.
- Artillery muzzle: base at the barrel end after the default offset was cut to 2 px; sits on the tip.
  A white blob with a small orange rim; a little small and less shaped than the tank's.
- Breaker (launcher) muzzle: starts at the launcher's mouth; reads as a white-yellow burst. The
  launch puff is a light grey ball just behind it, neutral now. The old muzzle smoke (unchanged
  code, `muzzle_smoke_*`) already shows a grey puff above the muzzle, so the two overlap into two
  grey balls; the launch puff mostly doubles it and could go (Michael's call).
- Impact flash: a soft, round orange-yellow glow at the foot of the dust; no edges, no cut-out look.
  Tank and artillery (28 px) are small but readable; the rocket's (39 px) is the best. Might want a
  little more size (0.4-0.45) if it should be seen at zoom 0.75.
- Portrait: same as landscape (checked on the breaker sheet).
