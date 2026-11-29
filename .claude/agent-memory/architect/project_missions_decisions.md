---
name: project-missions-decisions
description: ADR 0056 PROPOSED 2026-11-29 rev 2 (P700, branch claude/p700-missions-plan): missions as a sim trigger table, Q1-3 decided (launch, a chapter per side, creative kinds), captives/items/visit/plant/unseen/claim, rows P700-P732, open Q4-Q15
metadata:
  type: project
---
# Missions (ADR 0056 proposed 2026-11-29, revision 2 same day)

- Michael 2026-11-29: "missions that can be completed"; 2026-11-28: fixed maps only for missions. Rev 2 answer: more creative, rescue captives + find something, both sides, different missions, ship at launch -> Q1 A (Phase 5b before launch), Q2 a chapter per side, Q3 more kinds.
- Script runs in the sim: `Mission.run` in PRODUCTION after Production.run, before Outcome.run, plus `Mission.remove_step` in REMOVE after Carry.perish / around remove_dead (row removals the same tick, no kernel sees hp 0). No new Command, kernel or probe phase; cadence `check_period_ticks` in MissionRulesDef.
- Captives = passenger records of an enemy holding building (barracks copy, no build tab), seeded at load with pass_owner = local player; freed by GUARDS/BREACH/RELEASE via public `Carry.unload_from`; extraction mark `Mission.EXTRACTED` -4 (DIED flag 4), claim `Mission.CLAIMED` -5 (flag 5, re-insert same id after remove_dead). Freed captives are player rows (Q14 A), one arrival MOVE to muster.
- Items: item_* table (state, x, y, holder, found mask), found by reach, lowest-id pick-up, one per unit, drop at last check position, `Event.ITEM` 9; no holder slowdown (kernel). Fixed place (Q15 A).
- Main goal kind = first PRIMARY objective's kind, unique per chapter (catalog test). Ch1 Ironward "The Treadline": Cold Start BUILD, Night Crew RESCUE, Ridge Watch HOLD_AREA, Black Box DELIVER, The Treadline DESTROY_ALL. Ch2 Facet "Still Air": Silent Parks VISIT, Open the Yard RESCUE, Salvage CLAIM, Quiet Charge PLANT, Still Air DESTROY_GROUP. 6+6 adds Ford Run (convoy P725) + Glass Farm.
- Scope: 4+4/5+5/6+6 = 28/31/32 rows (rev 1: 19), critical path 10/11/11 with two content lanes (one lane 12/14/14; rev 1: 9). Recommended 5+5. Senders FIELD COMMAND / GRID CONTROL.
- STATE_FORMAT 9, section `mission`, HASH_OTHER_SECTIONS 10, exception 29 (P701 declares ALL mechanic arrays at size 0 so P720-P725 move no golden or defs_hash); next free 30. No new World.Stat.
- Pitfall: GDD/data name the sides "Ironward"/"Facet" (faction ids fossil/renew); check `data/factions/*.tres` display_name before writing names. "Dead Calm" is a film title: renamed Silent Parks.
- Pitfall: the worktree isolation refuses complex inline python in Bash; write the script to the scratch dir and run `python3 -I script path`.
- Pitfall: adding an array to a hashed or defs list later moves every golden/defs_hash (frozen replays): declare a feature's arrays all in its first data row.
