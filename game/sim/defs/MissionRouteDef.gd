class_name MissionRouteDef
extends Resource
## A convoy's route (ADR 0056 section 8, P725): waypoint tiles a group drives through in order once
## a ROUTE action starts it, halting while an enemy row is near its lead. MissionRules checks every
## field.

@export var id: StringName = &""
## The MissionGroupDef id that drives it; a group of the local player must be LOCKED.
@export var group: StringName = &""
## 1 to MissionRulesDef.ROUTE_TILES_MAX waypoint tiles, in order, on the map.
@export var tiles: Array[Vector2i] = []
## Milli-tiles from a waypoint's centre at which the lead counts as there (at least 1).
@export var waypoint_reach: int = 1500
## Milli-tiles from the lead at which an enemy row halts the convoy; 0 never halts.
@export var halt_reach: int = 0
