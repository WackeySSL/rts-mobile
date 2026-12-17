# Row 255 CRUSH2 shots: a squad run over (proof branch, never merged)

`claude/crush2-fx` in the real main scene at zoom 2, 1280x720, captured by `tools/crush_capture.gd`. An enemy
rifle squad dies next to an own tank. CRUSH1 (the sim) is not merged, so the capture puts the CRUSHED record into
that tick's events before the DIED, as ADR 0070 section 5 says the sim will.

`shots/crush_sheet.png`, three rows at 0, 134, 335 and 603 ms after the death:

- **plain**: today's infantry death, the grey puff fading in place (what every other DIED still plays).
- **crush**: the same puff pressed flat and wide on the ground (1.6 x as wide, 0.4 x as tall, gone at 700 ms),
  with a brown puff of our dust flipbook rising from the spot (gone at 600 ms).
- **reduced**: Reduced effects on: the flat puff only, no dust.

The large dust plume in all three rows is the tank's own cannon impact, not the crush.

Sound: a heavy thud (our credited `sfx/impact/heavy_*`, pitched down) over the squad's own foot death sound.
