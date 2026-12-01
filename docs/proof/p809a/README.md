# Look proof: P809a Heavy Yard east gate, baked (Ironward) — gate: Michael

s6's east roller shutter (model on `claude/p809a-heavy-yard-east`) baked by `tools/prerender`: the
hull with the shut east shutter and the `door_e` part's three opening frames
`vehicle_factory_door_e_f0-f2.png` (no team paint). A Heavy Yard facing EAST (the left half of a
map) drives out of this gate. Proof only, not for merge.

- `p809a-baked-zoom1.png`, `p809a-baked-zoom2.png`: today's (#952) hull, then the new hull shut,
  f0, f1, f2 of the east gate, Ironward orange.
- `p809a-baked-door-zoom1-x3.png`: the east gate crop at zoom 1, 3x nearest.
- `p809a-ingame-<landscape|portrait>-z<1|2>-sequence.png`: the match view, a Heavy Yard facing EAST
  builds a light tank: shut, opening f0, f1, f2 (the tank in the gate), closing f1, f0. Full
  screens: `ingame-*.png`.
- **KRITISK**: `p809a-dmg2-before-after-diff.png`: dmg2 of #952 | the first bake (the east shutter,
  drum and lintel whole in front of the torn wall) | the shipped bake (s6's `gate_e` group,
  `dmg2 0 gate_e char 100`: the gate charred dark) | the texels it changes from #952, red: only the
  east gate (3566 px, bbox 163,99-229,188); the broken teeth are kept. Hull, shadow, the door frames
  and the card are byte-identical between the two bakes.
