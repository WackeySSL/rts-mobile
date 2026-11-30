class_name MissionActionDef
extends Resource
## One thing a trigger does when it fires (ADR 0056 section 5). Which fields a kind reads is in the
## ADR; an action that cannot act does nothing.

enum Kind {
	SPAWN = 0,
	ORDER = 1,
	REVEAL = 2,
	MESSAGE = 3,
	SET_FLAG = 4,
	OBJECTIVE = 5,
	CREDITS = 6,
	ALLOW = 7,
	END = 8,
	RELEASE = 9,
	ROUTE = 10,
}
## OBJECTIVE: what happens to `objective`.
enum ObjectiveOp { ACTIVATE = 0, COMPLETE = 1, FAIL = 2 }

@export var kind: Kind = Kind.MESSAGE
## SPAWN and ORDER: a MissionGroupDef id.
@export var group: StringName = &""
## SPAWN: the units (no buildings, no jitter), placed from `tile` as a scenario spawn places them;
## their `origin_tile` and `owner` are not read (the group's owner owns them).
@export var spawns: Array[SpawnDef] = []
## SPAWN: the arrival tile. ORDER and SPAWN: `target_tile` is the order's goal.
@export var tile: Vector2i = Vector2i.ZERO
@export var target_tile: Vector2i = Vector2i.ZERO
## SPAWN and ORDER: a World.Order (IDLE is STOP; SPAWN takes MOVE or ATTACK_MOVE).
@export var order: int = World.Order.MOVE
## REVEAL, CREDITS, ALLOW: the player.
@export var player: int = 0
## REVEAL: a MissionAreaDef id.
@export var area: StringName = &""
## MESSAGE: an index into MissionRulesDef.messages. SET_FLAG: the flag, 0..15.
@export var index: int = 0
## SET_FLAG and ALLOW: 1 sets or opens, 0 clears or closes. CREDITS: the amount. END: 1 win, 0 lose.
@export var value: int = 0
## OBJECTIVE: a MissionObjectiveDef id and what to do with it.
@export var objective: StringName = &""
@export var objective_op: ObjectiveOp = ObjectiveOp.ACTIVATE
## ALLOW: the type id.
@export var unit_type: StringName = &""
## RELEASE: a captive site id (P720); ROUTE: a route id (P725).
@export var site: StringName = &""
@export var route: StringName = &""
