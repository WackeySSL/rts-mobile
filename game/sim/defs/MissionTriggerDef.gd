class_name MissionTriggerDef
extends Resource
## A condition and the actions it fires (ADR 0056 section 5). Which fields a condition reads is in
## the ADR. Triggers fire in index order, their actions in list order.

enum Condition {
	TICK = 0,
	AREA_ENTERED = 1,
	GROUP_LOST = 2,
	OBJECTIVE = 3,
	FLAG = 4,
	OWN_COUNT = 5,
	CAPTIVES_FREED = 6,
	ITEM = 7,
	GROUP_SEEN = 8,
}

@export var id: StringName = &""
@export var condition: Condition = Condition.TICK
## TICK: the tick.
@export var tick: int = 0
## AREA_ENTERED and OWN_COUNT: the owner; GROUP_SEEN: the watching player.
@export var player: int = 0
## AREA_ENTERED (optional) and OWN_COUNT: a type id.
@export var unit_type: StringName = &""
## AREA_ENTERED and OWN_COUNT: at least; GROUP_LOST: at most this many alive.
@export var count: int = 0
@export var area: StringName = &""
@export var group: StringName = &""
## OBJECTIVE: the objective id and the state it waits for (DONE or FAILED).
@export var objective: StringName = &""
@export var objective_state: MissionObjectiveDef.State = MissionObjectiveDef.State.DONE
## FLAG: 0..15.
@export var flag: int = 0
## CAPTIVES_FREED: a site id (P720). ITEM: an item id and its state (P722).
@export var site: StringName = &""
@export var item: StringName = &""
@export var item_state: int = 0
## Another trigger that must have fired, and the ticks to wait after it.
@export var after: StringName = &""
@export var delay_ticks: int = 0
## 0: once. Above 0: the cooldown between firings, at most `max_fires` times.
@export var repeat: int = 0
@export var max_fires: int = 1
@export var actions: Array[MissionActionDef] = []
