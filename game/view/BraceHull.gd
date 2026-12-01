class_name BraceHull
extends RefCounted
## What the Hull sprite of an HQ vehicle does for the brace frames (plan P864, ADR 0063 section 9).
## The `brace` part has a canvas and an origin of its own (and a raster that rounds on its own), so
## the Hull is dressed for it (`WorldSort.dress`) when the fold-out starts and for `hull` again when
## it ends. The damage overlays are children of the Hull in its space (`VehicleDamage`), so their
## scale and their texels follow the new dressing: they stay where the sheet's points put them.


## Dresses `hull` for `part` of `sheet` and brings the rig's damage overlays along, placed again for
## the hull frame they follow.
static func dress(
	sort: WorldSort, rig: UnitRig, hull: Sprite2D, sheet: IsoSheetDef, part: StringName, loose: bool
) -> void:
	var before: Vector2 = hull.scale
	sort.dress(hull, sheet, part)
	var parts: VehicleDamage.Parts = rig.damage
	if parts == null:
		return
	var ratio: Vector2 = Vector2(before.x / hull.scale.x, before.y / hull.scale.y)
	parts.scar.scale *= ratio
	parts.loose.scale *= ratio
	parts.texels = sort.texels(sheet, part)
	if parts.shown > 0 and not parts.stale:
		VehicleDamage.place(parts, loose)
