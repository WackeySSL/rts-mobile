class_name RigPool
extends RefCounted
## The unit rigs of `UnitLayer` that wait for a unit, by kind, and how a rig is made (split out of
## the layer, P211, no change in what it does): a new row takes a rig of its kind from here before
## it makes one, and a row that goes puts its rig back, under the hidden `root` node. `made` counts
## the rigs made, which are the pool's misses.

var root: Node2D = null  ## The hidden node that the pooled rigs are children of.
var made: int = 0
var _idle: Dictionary[int, Array] = {}  ## Rigs waiting for a unit, by kind: Arrays of UnitRig.


## What a rig for `sheet` holds: a bit for each part it has, the Marker's without a sheet or atlas,
## the cargo bar's for a type with a cargo `capacity`, and the damage overlays' for a hull of any
## armour but infantry that has a scar and the neutral sheet to draw it from.
static func kind_of(sheet: IsoSheetDef, armour: int, capacity: int, world_sort: WorldSort) -> int:
	var kind: int = UnitLayer.CARGO_KIND if capacity > 0 else 0
	for part: int in UnitLayer.PARTS:
		if sheet != null and sheet.has_part(UnitLayer.PART_NAMES[part]):
			kind |= 1 << part
	if sheet == null or world_sort.atlas.is_empty():
		kind |= UnitLayer.MARKER_KIND
	elif (
		armour != World.Armour.INFANTRY
		and sheet.scar_milli > 0
		and (kind & (1 << UnitLayer.HULL)) != 0
		and world_sort.neutral_sheet() != null
	):
		kind |= UnitLayer.DAMAGE_KIND
	return kind


## A rig of `kind` out of the pool, null when there is none.
func take(kind: int) -> UnitRig:
	var idle: Array = _idle.get(kind, [])
	if idle.is_empty():
		return null
	var rig: UnitRig = idle.pop_back() as UnitRig
	root.remove_child(rig)
	return rig


## Puts `rig` into the pool of its kind, under `root`.
func put(rig: UnitRig) -> void:
	root.add_child(rig)
	if not _idle.has(rig.kind):
		_idle[rig.kind] = []
	_idle[rig.kind].append(rig)


## A new rig with the children of `kind` (Shadow, Hull, Turret, Marker), not yet dressed.
func make(kind: int, world_sort: WorldSort, walls: WallLayer) -> UnitRig:
	made += 1
	var rig: UnitRig = UnitRig.new()
	rig.kind = kind
	for part: int in UnitLayer.DRAW_ORDER:
		if kind & (1 << part) != 0:
			rig.sprites[part] = Sprite2D.new()
			rig.sprites[part].name = String(UnitLayer.PART_NAMES[part]).capitalize()
			rig.add_child(rig.sprites[part])
	if kind & UnitLayer.DAMAGE_KIND != 0:
		rig.damage = VehicleDamage.make(rig.sprites[UnitLayer.HULL])
	rig.cargo = TankerCargo.make(rig) if kind & UnitLayer.CARGO_KIND != 0 else null
	if rig.sprites[UnitLayer.SHADOW] != null:
		rig.sprites[UnitLayer.SHADOW].z_index = WorldSort.Z_SHADOW - WorldSort.Z_SORT
	if kind & UnitLayer.MARKER_KIND != 0:
		rig.marker = UnitMarker.new()
		rig.marker.name = "Marker"
		rig.add_child(rig.marker)
	if walls != null and walls.raises_walls:
		rig.silhouette = RigSilhouette.make(
			rig,
			rig.sprites[UnitLayer.HULL],
			rig.sprites[UnitLayer.TURRET],
			world_sort.silhouette_material()
		)
	return rig
