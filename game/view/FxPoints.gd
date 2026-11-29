class_name FxPoints
extends RefCounted
## SPIKE (FX1, not for merge): where a building burns in the changed look, per type and damage
## stage, in world px from its footprint's ground centre (as `DamageFx`'s points). Michael: the fire
## comes "from the broken parts: where the building is visibly broken (a collapsed wall, a missing
## corner), at the height where the damage is". The points are read off the KRITISK picture
## (`dmg2`): at KRITISK two or three smaller flames along the break; at SKADET, whose picture is
## still intact (ADR 0034), one flame where the break will open. A type with no row here keeps its
## sheet's points. The lasting fix is emitter points on the 3D models' damaged geometry.

const POINTS: Dictionary = {
	&"power_plant":
	{
		1: [Vector2(0.0, -22.0)],
		2: [Vector2(0.0, -22.0), Vector2(-23.0, -10.0), Vector2(25.0, -22.0)],
	},
}


## The burning points of `type_id` at `stage`, empty when the sheet's own apply.
static func points(type_id: StringName, stage: int) -> PackedVector2Array:
	if not FxLook.changed() or not FxLook.broken or not POINTS.has(type_id):
		return PackedVector2Array()
	return PackedVector2Array(POINTS[type_id].get(stage, []))
