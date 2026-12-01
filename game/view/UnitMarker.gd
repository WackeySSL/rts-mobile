class_name UnitMarker
extends Node2D
## What stands in for art that is not on the atlas: the unit's ground ellipse in its owner's colour.
## `UnitLayer.Marker` is this class.

var colour: Color = Color.WHITE
var radius: float = 0.0


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, IsoProjection.GROUND_FLATTEN))
	draw_circle(Vector2.ZERO, radius, colour)
