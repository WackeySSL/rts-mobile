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


## The rig of unit row `row` of `snap`, facing east (`d06`): one of its kind from the pool, or a new
## one, with the children Shadow, Hull and Turret on the atlas, where the sheet has the part, and a
## Marker where there is no art. It appends the sprites (null for a missing part) to `layers`, its
## sheet to `sheets` and its frames to `frames`. The Shadow draws at z 2, under the rings and the
## fog, and the rest at the sort's z (a tanker's cargo bar at 30).
static func dressed(
	units: UnitLayer,
	snap: MatchSnapshot,
	row: int,
	layers: Array[Sprite2D],
	sheets: Array[IsoSheetDef],
	frames: PackedInt32Array
) -> UnitRig:
	var type: int = snap.type_index[row]
	var owner_id: int = snap.owner[row]
	var sheet: IsoSheetDef = units.world_sort.sheet(snap.type_ids[type])
	var kind: int = RigPool.kind_of(
		sheet, snap.type_armour[type], snap.type_harvest[type], units.world_sort
	)
	var rig: UnitRig = units._rig_pool.take(kind)
	if rig == null:
		rig = units._make_rig(kind)
	rig.name = "Unit%d" % snap.unit_id[row]
	var hull_base: int = -1
	for part: int in UnitLayer.DRAW_ORDER:
		if rig.sprites[part] != null:
			units.world_sort.dress(rig.sprites[part], sheet, UnitLayer.PART_NAMES[part])
			var base: int = units.world_sort.show_frame(
				rig.sprites[part], sheet, UnitLayer.PART_NAMES[part], UnitLayer.D_EAST, owner_id
			)
			hull_base = base if part == UnitLayer.HULL else hull_base
	units._poses.dress(rig.pose, sheet, hull_base, owner_id)
	if rig.damage != null:  # Out of the pool or new: the scales of this type, the stage of now.
		VehicleDamage.dress(
			rig.damage,
			units.world_sort,
			rig.sprites[UnitLayer.HULL],
			sheet,
			snap.unit_id[row],
			owner_id
		)
		rig.damage.want = VehicleDamage.stage_of(
			snap.hp[row], snap.type_max_hp[type], units.life.vehicle_stage_percent
		)
		units._queue_damage(rig)
	TankerCargo.clear(rig.cargo)
	if rig.silhouette != null:
		rig.silhouette.reset()  # Out of the pool: its cell is read again, the sprites hide.
	rig.lift_to(0)  # A rig out of the pool may stand on high ground still.
	rig.turret_kick = Vector2.ZERO  # A rig out of the pool may have been kicked, shaken or turned.
	rig.hull_kick = Vector2.ZERO
	rig.brace = DeployView.NONE
	rig.rest_x = -1
	rig.calm_to = -1.0
	rig.idle.reset()
	rig.idle.turns = (
		rig.sprites[UnitLayer.TURRET] != null
		and sheet.counts[UnitLayer.TURRET] == UnitLayer.DIRECTIONS
	)
	if rig.sprites[UnitLayer.HULL] != null:
		rig.sprites[UnitLayer.HULL].position = Vector2.ZERO
	if rig.sprites[UnitLayer.TURRET] != null:
		rig.sprites[UnitLayer.TURRET].position = sheet.mount(UnitLayer.D_EAST) * WorldSort.ART_SCALE
	if rig.marker != null:
		rig.marker.colour = units.world_sort.mid_colour(owner_id)
		rig.marker.radius = IsoProjection.ellipse_px(snap.type_selection_radius[type]).x
		rig.marker.queue_redraw()
	layers.append_array(rig.sprites)
	sheets.append(sheet)
	frames.append_array([UnitLayer.D_EAST, UnitLayer.D_EAST])
	return rig
