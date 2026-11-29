---
name: project-exit-unload-decisions
description: P790 plan (2026-11-29): ADR 0060 PROPOSED (factory gate + view-only drive-out, dock arm) and ADR 0061 PROPOSED (oil/lithium chequer fields), rows P790-P822
metadata:
  type: project
---
# Exit, unload and lithium (branch claude/exit-unload-plan, base 23ad621b)

- ADR 0060 PROPOSED: drive-out view-only (B) + SPAWNED slot 6 = producer id (events unhashed, no golden); rig node slides from a `door` emitter at the unit's own speed (pick/ring/bars follow; amends ADR 0027 §1); one-shot sheet parts `door`/`door_e` (hidden at rest, BuildingDoors.gd, timings in life_settings.tres); dock view rule (own UNLOAD+home, others still within dock_view_milli of own-owner bay); unload kept at 20/18 ticks (Q2), P806 dock_ticks conditional; ADR 0033 A4 east doors drawn here (P195c-2 never merged).
- ADR 0061 PROPOSED: HarvestKind FOSSIL/LITHIUM, UnitDef.harvest_kind; ore_kind = (col+row)%2 derived at load, NOT hashed (like facing); one kind in match (mirror or no factions) -> ore_mixed 0 = today; ore_mixed_percent 200 doubles start/max/regrow units so per-field income = today; mapgen 4x3 fields, VERSION 6; ids stay, display names change (Salt Hall / Brine Runner recommended).
- Facts: all shipped play maps' fields split exactly by the chequer (perf_bases and mapgen 3x3 do not); no kernel touches ore/harvest/production (kernels = FLOW, TARGETING, SEPARATION, INTEGRATE, FOG); next free golden exception 31.
- Pitfall: on main no building PNG ships yet (P644a2 png-atlas unmerged), so "Ironward is 3D-baked" means tooling + approved look only; Ironward gate goes SVG first.
- Pitfall: GroundLayer.gd:266 reads ore_cell_max from RulesDef, not the snapshot; any effective-cap change must go through the snapshot.
- Pitfall: data/help/how_to_play.tres:479 says enemy tankers show a cargo bar, contradicting UF1.
- Pitfall: the coordinator widened scope twice mid-task (part 3, then part 3 as a sim change); put each sim decision in its own ADR (0061) rather than growing the view ADR.
