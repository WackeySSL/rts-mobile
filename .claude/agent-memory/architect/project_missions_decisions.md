---
name: project-missions-decisions
description: ADR 0056 PROPOSED 2026-11-29 (P700, branch claude/p700-missions-plan): single-player missions, sim-side trigger table, rows P700-P719, Phase 5b, 12 questions
metadata:
  type: project
---
# Missions (ADR 0056 proposed 2026-11-29)

- Michael 2026-11-29: "missions that can be completed"; 2026-11-28: fixed maps only for missions. GDD "Not in version 1: campaign" conflicts: proposed edit keeps "a full story campaign" out, chapter 1 in; ROADMAP new Phase 5b (own gate, parallel to Phase 6), question 1.
- Script runs in the sim: `Mission.run` inside PRODUCTION after Production.run, before Outcome.run (no new probe phase, no kernel, no new Command); lose before win; cadence `check_period_ticks` in MissionRulesDef (not rules.tres, so no RULE_SCALARS pin or balance run).
- Spawned waves/reinforcements get an arrival order written like a rally (sim rule); ORDER never on the local player's group (data test). Rejected: Node director, director as AI seat, mission orders as recorded Commands (replay double/pending-queue hash), script files.
- STATE_FORMAT 9, section `mission`, HASH_OTHER_SECTIONS 10, exception 29 (P701 re-pins every golden); next free 30. No new World.Stat (would move STAT_COUNT in world_access.h).
- AI: PlayerView public mission facts + own scripted rows; OpponentAi leaves scripted rows until idle (home squad takes every combat unit otherwise); TutorialAi gains FLAG/OBJECTIVE triggers and PLACE (also used by the test bot).
- Meta: MissionDef/MissionCatalog/MissionProgress in game/meta, save section `missions`, XP first win 120 + 30 per new star, trophy kinds MISSIONS/STARS; stars computed Node-side from end snapshot.
- Chapter 1 "The Treadline" (Ironward): c1m1 Cold Start, c1m2 Ridge Watch, c1m3 Ford Run, c1m4 Silent Relay, c1m5 Wind Gap, c1m6 The Treadline; 1 and 4 flat (start early), others wait for P691 + P689b + P686b + P687b.
- Start at acceptance: P701 (sim) and P707 (meta) in parallel. Shared: MatchSetup.VERSION with P695, perf_gate.tres with P692 (exception 28).
- Pitfall: GDD/data name the orange side "Ironward" (ADR 0049's Nordværn was reverted in data); check `data/factions/*.tres` display_name before writing faction names.
- Pitfall: the worktree isolation refuses complex inline python in Bash; write the script to the scratch dir and run `python3 -I script path`.
