class_name Muzzle
extends RefCounted
## Where a shot leaves its barrel (P896, Michael 2026-12-14: the shot came out of the turret's
## centre, not the end of the barrel). One point serves the flash and the tracer of `EffectsLayer`,
## the muzzle smoke of `PuffFx` and the start of the shell of `ProjectileLayer`:
## - start at the turn pivot: the shooter's ground point plus the turret's mount for the hull's
##   frame (a building's head has one mount);
## - go the type's barrel length in GROUND tiles along the shot's bearing in the grid, and project
##   it with `IsoProjection.ground_to_px`, so the length foreshortens as the barrel does;
## - lift it by the barrel's rise over the pivot, and by the relief under the shooter.
## A target nearer than the barrel is long gets the muzzle on its ground point. The barrels are
## `LifeSettings.muzzle_barrel`, measured from the baked frames. A type with none
## (its turret is part of its hull) gets `muzzle_default_tiles` from the hull's centre at the
## sheet's muzzle height. The bearing comes from the SHOT event or the shell's aim, never from a
## sprite, so the first shot of a turret that has not turned yet still leaves along its line.


## The barrel of art id `type_id`: `Vector2(tiles, rise px)`. `fallback_rise` is the muzzle height
## (`SpriteLift.muzzle_lift_px`) for a type without a row.
static func barrel(life: LifeSettings, type_id: StringName, fallback_rise: float) -> Vector2:
	var row: Variant = life.muzzle_barrel.get(type_id)
	return row if row != null else Vector2(life.muzzle_default_tiles, fallback_rise)


## The art id of the shooter in row `row` (the barrel table's key, as the sheet lookup resolves
## it: a type that wears another's art has that one's barrel); `&""` for no row.
static func art_id(world_sort: WorldSort, snap: MatchSnapshot, row: int) -> StringName:
	if row < 0:
		return &""
	var type_id: StringName = snap.type_ids[snap.type_index[row]]
	var sheet: IsoSheetDef = world_sort.sheet(type_id) if world_sort != null else null
	return sheet.art_id if sheet != null else type_id


## The screen point of the ground under the barrel's end (`tiles` along the bearing), px: the
## part of the muzzle that lies on the ground, which a shell's shadow follows.
static func ground_end(sx: int, sy: int, tx: int, ty: int, tiles: float) -> Vector2:
	var bearing: float = atan2(float(ty - sy), float(tx - sx))
	var reach: float = minf(tiles * 1000.0, Vector2(tx - sx, ty - sy).length())
	return IsoProjection.ground_to_px(
		sx + roundi(cos(bearing) * reach), sy + roundi(sin(bearing) * reach)
	)


## The screen point (world px, zoom 1) of the muzzle of a shooter at (`sx`, `sy`) milli-tiles
## aiming at (`tx`, `ty`): `barrel` as `barrel()` gives it, `mount` the pivot's offset from the
## ground point (`mount_of`, px), `relief` the lift of the ground under the shooter (px).
static func point(
	sx: int, sy: int, tx: int, ty: int, barrel_of: Vector2, mount: Vector2, relief: float
) -> Vector2:
	var end: Vector2 = ground_end(sx, sy, tx, ty, barrel_of.x)
	return end + mount - Vector2(0.0, barrel_of.y + relief)


## The muzzle's share of the ground line from the shooter to the target (a bomber's release point),
## 1 when the target is nearer than the barrel is long.
static func ground_share(sx: int, sy: int, tx: int, ty: int, tiles: float) -> float:
	var span: float = Vector2(float(tx - sx), float(ty - sy)).length()
	return 1.0 if span <= tiles * 1000.0 else tiles * 1000.0 / span


## The turret's offset from the ground point of row `row` of `snap`, world px: the sheet's mount
## for the hull's frame (`units` knows it), a building's one mount; zero for a type with no turret
## art or when no sorted world is given.
static func mount_of(
	world_sort: WorldSort, units: UnitLayer, snap: MatchSnapshot, row: int
) -> Vector2:
	if world_sort == null or row < 0:
		return Vector2.ZERO
	var type: int = snap.type_index[row]
	var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
	if sheet == null or sheet.mounts.is_empty():
		return Vector2.ZERO
	if WorldSort.is_building(snap, type):
		return sheet.mount(0) * WorldSort.ART_SCALE
	var dir: int = UnitLayer.D_EAST
	if units != null and not sheet.counts.is_empty():
		dir = UnitLayer.frame_of(units.heading(row), sheet.counts[0])
	return sheet.mount(dir) * WorldSort.ART_SCALE
