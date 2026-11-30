class_name MissionGroupDef
extends Resource
## A named set of rows of one owner (ADR 0056 section 3). Rows join it through a scenario spawn
## (`SpawnDef.group`), a SPAWN action or (P720) a captive site; WorldLoad writes their ids into the
## member table at load.

## `flags` bits: the enemy AI never takes the rows into its squads; the player cannot command them.
enum Flag { AI_KEEP = 1, LOCKED = 2 }
## A member's hashed state; a member that is neither a row nor a record nor extracted is dead.
enum MemberState { LIVE = 0, EXTRACTED = 1, CLAIMED = 2 }

@export var id: StringName = &""
@export var owner: int = 0
@export var flags: int = 0
