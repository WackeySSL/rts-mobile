# P764 proof: smoke, soot and dust of the life rings on the baked flipbooks

Code is on branch `claude/p764-life-rings` at 33f5f0a3c. These are in-game captures of the real
main scene (Compatibility renderer, under xvfb). The runner was paused, the state was written into
the World and the match was ticked by hand. Each sheet has a BEFORE row (main, eea621bbf) and an
AFTER row (P764). Flames, steam, sparks and glow are unchanged until P771.

- `*-a_damaged_buildings-sheet.png`: a SKADET barracks (smoke) and a KRITISK factory (soot and
  flames).
- `*-b_burning_vehicle-sheet.png`: two KRITISK tanks (soot).
- `*-c_collapse-sheet.png`: a building collapse, with the dust and then the crater smoke over 8 s.
- `*-d_tanks_firing-sheet.png`: muzzle puffs.
- `*-e_stack_smoke-sheet.png`: the stack smoke of a power plant and a refinery.
