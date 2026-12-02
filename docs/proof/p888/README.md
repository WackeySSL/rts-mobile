# P888 proof: muzzle flash, launch puff, impact flash

Before = a9e4cd542 (P883 base). After = 4104647ea (P888). Captured with
`tools/capture/projectile_capture.tscn --phases=shot,impact` (the phases exist on this proof branch
only): the capture stops on the tick whose events hold the SHOT or the IMPACT, so each flash is at
age 0 (full). Cases tank, breaker, artillery; landscape 2560x1440 at zoom 1.0 and 0.75; one portrait
(breaker, 1440x2560). Sheets: top row shot, bottom row impact; columns before/after at zoom 1, then
before/after at zoom 0.75. `crop4x-*` are 4x crops of zoom 1 (left before, right after).
Only age 0 is shown: the fade (40 ms hold, gone at 100 ms; impact 20/80 ms) is pinned by tests.

Honest read:
- Muzzle flash: reads as a hot white-yellow spurt with an orange halo along the shot. It sits a few
  px past the barrel tip (the 31 px reach was made for the old star's centre) and the jet is a ragged
  streak, less of a punch than the old eight-ray star. Size is about right, not too big.
- Launch puff (breaker): a pinkish-grey ball above and behind the flash. Reads as smoke, but it is
  a bit large and pink for 26 px; 18-20 px or a greyer tint would sit better.
- Impact flash: too big for the rocket (112 px dust x 0.6): a pale ragged blob covers a third of the
  dust and hides its first frames. The tank's (48 px) reads as a short flame and is acceptable but
  tall. A scale of about 0.35 and a shorter core would fit.
- Duration cannot be judged from a still; 20/80 ms for the impact is short enough not to linger.
