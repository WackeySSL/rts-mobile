class_name MissionObjectiveDef
extends Resource
## One goal of a mission (ADR 0056 section 4). Which parameters a kind reads is in the ADR's table;
## the others stay at their defaults. Every number is data (CLAUDE.md rule 5).

enum Role { PRIMARY = 0, BONUS = 1, FAIL = 2 }
enum Kind {
	DESTROY_ALL = 0,
	DESTROY_GROUP = 1,
	SURVIVE = 2,
	HOLD_AREA = 3,
	REACH_AREA = 4,
	COLLECT = 5,
	BUILD = 6,
	KEEP_GROUP = 7,
	TIME_LIMIT = 8,
	AREA_LOST = 9,
	RESCUE = 10,
	DELIVER = 11,
	VISIT = 12,
	PLANT = 13,
	UNSEEN = 14,
	CLAIM = 15,
}
## The hashed state of an objective.
enum State { HIDDEN = 0, ACTIVE = 1, DONE = 2, FAILED = 3 }

@export var id: StringName = &""
@export var text_key: StringName = &""
@export var role: Role = Role.PRIMARY
@export var kind: Kind = Kind.DESTROY_ALL
## True: HIDDEN until an OBJECTIVE action activates it.
@export var starts_hidden: bool = false
## DESTROY_ALL: the player whose rows must go.
@export var owner: int = 0
@export var buildings_only: bool = false
## HOLD_AREA: the ticks must be in a row.
@export var consecutive: bool = false
## A MissionAreaDef id (DESTROY_ALL optional, HOLD_AREA, REACH_AREA, AREA_LOST); VISIT: `areas`.
@export var area: StringName = &""
@export var areas: Array[StringName] = []
## A MissionGroupDef id (DESTROY_GROUP, KEEP_GROUP, REACH_AREA, VISIT, PLANT, UNSEEN, CLAIM).
@export var group: StringName = &""
## A type id (REACH_AREA, BUILD, VISIT; PLANT's planter type).
@export var unit_type: StringName = &""
@export var count: int = 0
## SURVIVE, HOLD_AREA, TIME_LIMIT, AREA_LOST, PLANT's plant ticks, CLAIM's claim ticks.
@export var ticks: int = 0
## COLLECT: credits harvested; PLANT: the charge's damage.
@export var amount: int = 0
## PLANT and CLAIM: milli-tiles.
@export var reach: int = 0
## UNSEEN: the watching player.
@export var watcher: int = 0
## RESCUE: a captive site id; DELIVER: item ids (both defined from P720 and P722).
@export var site: StringName = &""
@export var items: Array[StringName] = []
