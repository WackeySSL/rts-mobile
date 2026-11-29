---
name: project-missions-decisions
description: ADR 0056 ACCEPTED 2026-11-29 rev 3 (P700, branch claude/p700-missions-plan): missions as a sim trigger table, two chapters of six (Ironward/Facet), captives/items/visit/plant/unseen/claim/convoy, rewarded retry, no resume, named commanders, rows P700-P733
metadata:
  type: project
---
# Missions (ADR 0056 accepted 2026-11-29, revision 3)

- Michael 2026-11-29: rev 1 Q1-3 answer "more creative, rescue + find, both sides, different, at launch"; rev 2 Q4-15 answer "A til alle, C på 9, B på 10, B på 12, B på 13". P700's acceptance (GDD Missions section, ROADMAP Phase 5b, dated notes in ADR 0007/0036/0039/0042/0044/0045/0054) is done in the same PR.
- Script runs in the sim: `Mission.run` in PRODUCTION before Outcome.run, plus `Mission.remove_step` in REMOVE around remove_dead. No new Command, kernel or probe phase.
- Captives = passenger records of an enemy holding building (barracks copy, no build tab), freed by GUARDS/BREACH/RELEASE via `Carry.unload_from`, become player rows (Q14 A); `Mission.EXTRACTED` -4 (flag 4), `Mission.CLAIMED` -5 (flag 5, same-id re-insert). Items: item_* table, one per unit, drop at last check position, `Event.ITEM` 9, fixed place (Q15 A).
- 6+6 (Q13 B, against my 5+5): Ironward c1m1 Cold Start BUILD, c1m2 Night Crew RESCUE, c1m3 Ridge Watch HOLD_AREA, c1m4 Ford Run REACH_AREA (convoy P725), c1m5 Black Box DELIVER, c1m6 The Treadline DESTROY_ALL; Facet c2m1 Silent Parks VISIT, c2m2 Open the Yard RESCUE, c2m3 Glass Farm SURVIVE, c2m4 Salvage CLAIM, c2m5 Quiet Charge PLANT, c2m6 Still Air DESTROY_GROUP. 33 rows after P700, critical path 11 (two content lanes) / 14.
- Q9 C: rewarded `mission_retry` on a lost mission's result only (P733, monetization-dev): AdLedger pending grant -> MatchSetup.bonus_starting_credits (existing bonus_credits path, max 500), `assisted` = no third star; missions never take the menu start bonus.
- Q10 B: missions never resume (ResumeStore refuses like a lesson); MatchSetup.VERSION 2 still needed because MenuFlow.restart round-trips to_dict; a mission restart keeps the mission seed.
- Q12 B: commanders proposed Ada Ferrow (Ironward) and Teo Saarel (Facet), names in data/missions/text_en.tres, Michael may change; text only (ADR 0057 covers unit lines only; voice needs a new ADR).
- STATE_FORMAT 9, exception 29 (P701 declares ALL mechanic arrays at size 0); next free 30. Start now: P701, P707, P728, P729.
- Pitfall: sides are "Ironward"/"Facet" (ids fossil/renew); "Dead Calm" is a film title (renamed Silent Parks).
- Pitfall: worktree isolation refuses complex inline Bash (loops, heredoc scripts with mkdir); write scripts with the Write tool into the scratch dir and run `python3 -I script args`.
- Pitfall: adding an array to a hashed or defs list later moves every golden/defs_hash: declare a feature's arrays in its first data row.
- Pitfall: MenuFlow.restart re-seeds non-lesson matches and round-trips MatchSetup.to_dict; any new setup field must be in the dict.
