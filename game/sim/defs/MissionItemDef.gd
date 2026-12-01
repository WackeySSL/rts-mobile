class_name MissionItemDef
extends Resource
## An object that lies hidden on the map until a unit finds it, picks it up and carries it to an
## area (ADR 0056 section 7, P722). Its place is fixed in the data. MissionRules checks every field.

## The hashed `mission_item_state`.
enum State { LYING = 0, CARRIED = 1, DELIVERED = 2 }
## The ITEM trigger's state for "the local player has found it" (the other values are State's).
const FOUND: int = 3
## FOOT, WHEELED and TRACKED (World.MoveClass bits); never AIR.
const GROUND_CLASSES: int = 7

@export var id: StringName = &""
## The view's art (`recorder`, `crate`, `core`); the sim does not read it.
@export var look: StringName = &""
## The tile it lies on; the reaches count from its centre.
@export var cell: Vector2i = Vector2i.ZERO
## Milli-tiles from the item a living row finds it, and a carrier picks it up.
@export var find_reach: int = 1500
@export var pick_reach: int = 1500
## The move class bits (1 << World.MoveClass) of the rows that may carry it.
@export var carrier_classes: int = GROUND_CLASSES
## The player bits (1 << player) that may pick it up; the local player's only in version 1.
@export var takers: int = 2
## The MissionAreaDef id it is delivered in.
@export var delivery: StringName = &""
## True: the takers have found it from the start (a crate in the open).
@export var starts_found: bool = false
