## P863: the HQ vehicle's fold-out in the view (ADR 0063 §9, answer 4 A)

Plan row P863 (docs/plans/2026-11-30-hq-vehicle.md). An HQ vehicle that sets up braces, hides under dust and the Headquarters pushes up out of the ground; at the swap the real HQ stands where the risen one stood, so nothing jumps. View only: no sim, no format, no golden moves.

### What changed (production about 350 lines with comments)
- **New `game/view/DeployView.gd`.** Everything comes from the snapshot (`ready_tick` against `type_deploy_ticks` on `LifeClock` match time), so a resume and a seen enemy draw the same picture.
  - `hull_step`: the brace steps in the first `deploy_brace_percent` (40), then HIDDEN from `deploy_hide_percent` (50).
  - `rise_step`: `deploy_rise_steps` (6) region trims, whole texel rows as `BuildingCollapse`'s sink, reversed. The picture moves down by the rows it hides, so the cut edge stays on the foot line (the footprint's front corner) and the roof comes up first, at ground level.
  - Dust: from the end of the bracing to the swap, a row of `deploy_dust_puffs` (7) dust puffs is born every `deploy_dust_gap_ms` (150) on the cut line, across `deploy_dust_spread_milli` (700) of the footprint's width, so the seam always stands in dust.
  - Reduced effects: no steps; the HQ shows whole at the hide with one dust puff.
  - The rise node is freed in the frame the real HQ appears (swap) or when the vehicle dies. No alpha, no new material; no cast shadow until the swap.
- **`BuildingLayer`** (+18) owns and plays it. **`UnitLayer`** turns the vehicle to the deploy heading, shows the brace step, hides it under the dust and restores the hull if the set-up ends. **`HealthBarLayer`** (+11): no bar on a hidden vehicle.
- **`LifeSettings` / `data/life_settings.tres`:** `deploy_brace_percent` 40, `deploy_brace_frames` 3, `deploy_hide_percent` 50, `deploy_rise_steps` 6, `deploy_heading_degrees` 45, `deploy_dust_puffs` 7, `deploy_dust_spread_milli` 700, `deploy_dust_gap_ms` 150.
- **Separate concern, for gdlint's 1000-line limit:** `UnitLayer` was at exactly 1000 lines. Its inner classes `Ring` and `Marker` moved to `game/view/UnitRing.gd` and `UnitMarker.gd`; `UnitLayer.Ring` and `UnitLayer.Marker` stay as preload consts, so no caller changes.

### Readings of the ADR (lead-approved)
- "The vehicle hides under the dust at half time" is `deploy_hide_percent` 50: the rise runs from 50 % to 100 %, the dust from the 40 % end of the bracing.
- The deploy heading is 45° on the grid (facing the camera); the ADR names none.

### Seam for P864 (brace art)
`DeployView.brace_part(sheet)` and `brace_frame(sheet, step)` return the hull and frame 0 (a fixture: the hull's frame of the deploy heading for all 3 steps) until the vehicle's sheet has a `brace` part with `deploy_brace_frames` frames per direction; then they return it with no code change. P864 also dresses the hull sprite for that part's scale and origin and re-places the vehicle damage overlays if its frames differ from the hull's.

### Tests
New `tests/view/test_deploy_view.gd` (11 cases):
- the brace and rise steps per progress, numbers from the settings;
- the turn to the deploy heading; the hide at half time and the hull back if the set-up ends;
- six region trims with the foot fixed and each step showing more rows;
- whole at the swap, matching the real building's body; a real `Deploy.finish` with DIED flag 6 leaving no trace;
- rows of dust on the cut line from the end of the bracing to the swap; reduced: no node before the hide, whole at once, one puff;
- a resume draws the same picture as a match that played up to it; an enemy in set-up through the fog;
- a vehicle dying in set-up frees its rise; the same picture at all six `ScreenSizes.ALL`;
- the frame path allocates nothing (source scan) plus a 200-frame object count.

`tests/view/test_life_settings.gd` gains the eight field names (the only pin that moved).

### VERIFY SUMMARY
```
===== VERIFY SUMMARY =====
godot:  4.7.2.stable.official.ed1daf0bf
commit: 11a158902
tests:  not run here (--no-tests; the shard jobs run them)
smoke:  19 s (run-sim-smoke.sh --matches 3)
RESULT: GREEN
```
Suites run alone, all green: test_deploy_view 11, test_life_settings 6, test_unit_layer 16, test_health_bars 15, test_building_collapse 16, test_air_layer 18; round 1 also ran test_life_frames, test_life_purity, test_ring_size, test_dock_view, test_unit_layer_rows, test_unit_layer_turn, test_selection_rings, test_global_class_new_scan, test_fog_hiding, test_health_bar_frames, test_health_bar_hits and test_effects_layer_died_flags.

Combined tree with #949 (P862) on main: merges clean; test_deploy_view 11, test_deploy_marker 9, test_deploy_feedback 7 and test_unit_layer 16 green; verify.sh --no-tests GREEN (1b2fe41be).

### How to test it on the phone preview
1. Skirmish as Ironward. Build a radar, then the Spudder (Vehicles tab).
2. Select it, tap DEPLOY, place the ghost on open ground and tap the check mark.
3. When it arrives it turns toward you and braces, dust rises along the front of the footprint and the Rigworks pushes up out of the ground in six steps; at the end it is a normal Headquarters with no jump.
4. Repeat as Facet with the Hubcar (the Grid Hub rises). Check both orientations, and with reduced effects on (one puff, the HQ appears whole at half time).

Frames: `docs/proof/p863/round2/` on `claude/p862-p863-proof` (fossil and renew, landscape and portrait, 20 %, 50 %, 80 % and swapped, plus `contact_landscape.png` and `contact_portrait.png`).

### Follow-ups
- `UnitLayer.gd` is at 996 of gdlint's 1000 lines: the next row that touches it must split it further first.
- A vehicle hidden under the dust can still be tapped for about 1.2 s (`is_shown` unchanged, pinned by test_fog_hiding): on the lead's list.
- The brace frames are fixtures until P864.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

https://claude.ai/code/session_01HjLrYKMjjMs7AmsBrr5vVf
