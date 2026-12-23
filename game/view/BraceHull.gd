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


## Shows brace step `step` of an HQ vehicle that has turned to its deploy heading, or with a `step`
## below 0 the hull's own frame again (P863). A sheet with a `brace` part (P864) shows it in its one
## direction on the Hull dressed for it (`BraceHull`), the shadow staying on the hull's frame of the
## heading; a sheet without one shows the hull's frame of the heading.
static func show(units: UnitLayer, row: int, owner_id: int, step: int) -> void:
	var rig: UnitRig = units._rigs[row] as UnitRig
	var was: int = rig.brace
	rig.brace = step
	rig.touch()
	var sheet: IsoSheetDef = units._sheets[row]
	var hull: Sprite2D = units._layers[row * UnitLayer.PARTS + UnitLayer.HULL]
	if sheet == null or hull == null:
		return
	var part: StringName = DeployView.brace_part(sheet)
	var own: bool = part != UnitLayer.PART_NAMES[UnitLayer.HULL]
	if step < 0:
		units._frames[row * 2] = UnitLayer.NO_FRAME
		if own and was >= 0:
			dress(
				units.world_sort,
				rig,
				hull,
				sheet,
				UnitLayer.PART_NAMES[UnitLayer.HULL],
				units.life.damage_loose
			)
		units._show_hull(row, owner_id)
		return
	var dir: int = UnitLayer.frame_of(units._heading[row], sheet.counts[UnitLayer.HULL])
	units._frames[row * 2] = dir
	if own and was < 0:
		dress(units.world_sort, rig, hull, sheet, part, units.life.damage_loose)
	var shown: int = DeployView.brace_dir(sheet, dir)
	units.world_sort.show_frame(
		hull, sheet, part, shown, owner_id, DeployView.brace_frame(sheet, step)
	)
