---
name: project-atlas-budget-decisions
description: P740 (2026-11-29) sorted-page budget plan + ADR 0027 amendment PROPOSED: lit-only relief band (dim as draw colour), budget per match class, rows P740-P745
metadata:
  type: project
---
# Sorted-page budget (P740, ADR 0027 amendment proposed 2026-11-29)

- Branch `claude/atlas-budget-plan`, base de2a2026; plan `docs/plans/2026-11-29-atlas-budget.md`.
- Measured: frames 2768 (TODAY_CROSS), band main 764, with P688c r3b pieces 798 (lead's 826 was an earlier round), lit-only 454, no props 687/390; area bound 745. P688c fits now at cap 816.
- Primary E1: relief pieces as RenderingServer canvas items under the row nodes, dim = per-command colour (k,k,k,1), k = 1 - shade/255, band lit only (-344 rows), cap 768 -> 640 lit. Rows P741 (canvas items, still dim regions) -> P742 (lit only) -> P743 (page per match class test: flat skirmish, relief skirmish per look, each mission; mission_only data test) ; P744 joint packing and P745 frames_of alias conditional.
- Rejected: second sorted page (+1 call per switch, +90..210 on relief), budget 4096 (runtime fit drops to 0.875, triads vary 40), 8192 page (GLES3/WebGL2 guarantee 2048). 3840 stays Michael's reserve.
- WorldSort.bake already filters by scenario art ids; all 48 index sheets are in the two faction rosters, so (b) frees nothing for skirmish, only for missions.
- Pitfall (measured 4.7.2 Compatibility, xvfb): alternating modulate/self_modulate in a y-sort = 1 call per switch (150/150), so ADR 0055 §9's "dim by self_modulate" lever is wrong; per-command colour in _draw() or RID canvas-item rects keeps 1 call. Probe = scratch project + RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME at frame 6.
- Pitfall: atlas memory follows rows used (RuntimeAtlas sizes the image to its shelves), 16 KiB/row; the 3584 rule is a test budget, the runtime limit is 4096 minus the band reserve.
