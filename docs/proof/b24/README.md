# Look proof: B24 Heavy Yard south shutter in KRITISK (Ironward), gate: Michael

The rule (lead, 2026-12-01): a gate burns like the wall it sits in. The south roller shutter
of the Heavy Yard sits in an intact front wall under a charred lintel, so in KRITISK it is
charred (`char 100`), not hidden. The east gate (P809a) sits in the torn east wall and is
hidden with it (Michael's choice B).

- Before: main `73b0be45b`.
- After: `claude/b24-shutter-char` @ `859dc490a`.

Only `vehicle_factory_dmg2.png` changes. It stays 284x194 px, and only its pixels change.

Proof only, not for merge.

## What to look at

The shutter's slats and seams and the drum over it go from light grey to charred dark. The
torn walls, the rubble, the chimney and the hazard stripes are unchanged.

- `b24-kritisk-{landscape,portrait}-z{1,2}-before-after.png`: the yard in the match view,
  cropped, before | after. Start with these.
- `b24-dmg2-before-after-diff.png`: the baked dmg2 frame, shown 2x nearest, in three panels:
  main | B24 | the changed texels. 1814 px change, all in the south shutter.
- `door-{before,after}-{landscape,portrait}-z{1,2}-kritisk.png`: the full screens, 1280x720
  and 720x1280.

## How they were made

The shots were taken by s4 in the real match view (`scenes/main.tscn`, the Curlew Crags
Ironward mirror):

1. A Heavy Yard for player 1 was placed facing SOUTH on open ground.
2. Its hp was set to 25 % (KRITISK), and fog was off.
3. The camera was centred on the yard, and the screen was captured about 90 frames later.

Before and after used the same script, spot and zooms.

The flames, smoke and spark differ a little between before and after. They were captured at
a different moment of their loop. No effect code changed, so this is not part of B24.
