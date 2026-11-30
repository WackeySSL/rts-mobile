---
name: project-radar-satellite-decisions
description: ADR 0062 (accepted 2026-11-30): radar needs a complete, online radar building and no low power; satellite is a research item; plan rows P840-P849
metadata:
  type: project
---

- ADR 0062 PROPOSED 2026-11-30 on `claude/plan-radar-satellite` (base d44c07ca), plan `docs/plans/2026-11-30-radar-and-satellite.md`, rows P840-P849, exception 33. Michael's A (radar only with a complete, online radar building and no low power) and B (satellite = research, needs a standing space centre) are final; 7 questions (face vs hide, charge-after-research, no button before research, legal awareness, tap nudge, touch-ui-rules text, 1 500 / 900 ticks).
- Radar state: derived `Radar.state` (ON/NONE/LOW_POWER/BLACKOUT) in game/sim, captured into `MatchSnapshot.radar_state` per publish; not hashed, not in PlayerView (the full map shows only the player's own fog, so the AI loses no knowledge). Data gate: a World with no `type_radar` 1 keeps the radar on (frozen arena, controls_test), so no rule int and no defs_hash move. The scope keeps its 56 dp rect (HudCorners places the pill, toast and map from it); reason sign + ring by `radar_dark_until`.
- Satellite: `UpgradeDef.Stat.SATELLITE` with `requires` = `applies_to` = the space centre; lock read in COMMANDS (Strike) only; `Upgrades.finish` restarts the listed rows' charge; kept for the match like every upgrade (bits are never cleared; ADR 0036 §10). The AI's existing `_queue_research` researches it from data alone; firing is new (no AI ever sent a REVEAL SUPERWEAPON; P252 never merged).
- Pitfall: ADR 0023 §8/§13 and ADR 0025 Q5 explicitly refused "radar unlocks the minimap / low power shuts it" as C&C's; a later Michael decision overriding an accepted legal-screen row must be named in the supersede list and surfaced as an awareness question, not silently applied.
- Pitfall: `xargs git grep ... -- docs/` appends the revs after `--` (they become paths); pass the revs before `--` (split the branch list and use `$(cat chunk)`). Lane P numbers also live in commit messages and branch names (P791-P819 were in commits before their plan's docs).
- Pitfall: research types are appended after every unit type, so a new upgrade shifts only the second listed faction's research types and upgrade bits, never row type indexes; the faction order follows the scenario's player order, not "Ironward first".
- ADR 0062 ACCEPTED 2026-11-30 (P840): Michael "Ja til anbefalingerne", all seven answers as recommended.
- Pitfall: a radar building without power is still dark (low power); mission and lesson scenarios need power made >= power used.
- P843's exception 33 (a) also re-pins test_relief_flat_maps ROWS (added by P791), not only REST.
