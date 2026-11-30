class_name MissionCaptiveDef
extends Resource
## A captive site (ADR 0056 section 6, P720): `count` rows of the captive type held by the enemy in
## a holding building, as passenger records of the local player. Freed by the release rules or a
## RELEASE action; extraction is P721's. MissionRules checks every field.

## `release` bits: the guards are dead and an own row stands in the yard; the building is breached.
enum Release { GUARDS = 1, BREACH = 2 }

@export var id: StringName = &""
## The captive type id (in the scenario's roster): FOOT, no weapon, in no build tab.
@export var unit_type: StringName = &""
## Rows held, at least 1.
@export var count: int = 1
## A group of one enemy building with `carry_slots` of at least `count` and no build tab.
@export var holding_group: StringName = &""
## The guards (optional): GUARDS frees only when none of them is alive.
@export var guard_group: StringName = &""
## The area at the building's door an own row must stand in for GUARDS.
@export var yard: StringName = &""
## Each freed captive gets one MOVE to this tile.
@export var muster_tile: Vector2i = Vector2i.ZERO
@export var release: int = Release.GUARDS
## BREACH: freed when the building's hp is at most this percent of its type's, 10..90.
@export var breach_percent: int = 50
## The pick-up area (P721).
@export var extraction: StringName = &""
## The local player's group the captives' ids join.
@export var group: StringName = &""
