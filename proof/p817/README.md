# P817 fields drawn per cell: look gate (Michael)

Code: branch `claude/p817-fields-per-cell` (P811's base, with P816's brine art). These are the
real game drawing the fields itself, with no overlay laid by a tool.

- `fields_landscape.png` (2560x1440) and `fields_portrait.png` (1440x2560), both at 2x.
  - Rows: a cross match (Ironward vs Facet), an Ironward mirror and a Facet mirror, all on Kestrel
    Flats.
  - Columns: zoom 1.0 on the north home (11,11), with its two home fields; zoom 2.0 on the 4x4
    middle field (44,22).
  - Fog and HUD are off.
- Cross match: every ore cell is drawn by its kind in the 2x2 block chequer (ADR 0061 §2).
  - FOSSIL cells take their field's oil or gas from the map's `field_kinds`: the west home field is
    gas, the east one oil.
  - LITHIUM cells are brine.
  - Each field has a wellhead on its FOSSIL cell nearest the middle and a brine intake on its
    LITHIUM cell nearest the middle.
- Ironward mirror: today's look. Oil and gas per field, wellhead only.
- Facet mirror: brine throughout, intake only.
- Made with `tools/field_shots.gd` (a dev scene, kept out of the game repo):
  `--scenario=<res> --zoom=<z> --centre=x,y --out=<png>`.
