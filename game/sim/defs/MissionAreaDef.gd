class_name MissionAreaDef
extends Resource
## A rectangle of tiles a mission names (ADR 0056 section 3): `size_tiles.x` columns and
## `size_tiles.y` rows from the top-left tile `origin_tile`. MissionRules keeps it inside the map.

@export var id: StringName = &""
@export var origin_tile: Vector2i = Vector2i.ZERO
@export var size_tiles: Vector2i = Vector2i.ONE
