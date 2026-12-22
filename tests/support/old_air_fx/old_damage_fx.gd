extends DamageFx
## The reference of `test_air_fx_same_picture.gd` (row 274): `DamageFx` with `emit` and `_due`
## as they were on main before the row. Not a suite.


func emit(
	snap: MatchSnapshot,
	view: Rect2,
	life: LifeSettings,
	buildings: BuildingLayer,
	units: UnitLayer,
	world_to_local: Transform2D,
	local: int
) -> void:
	var types: PackedInt32Array = snap.type_index
	var ids: PackedInt32Array = snap.unit_id
	var building_lines: PackedInt32Array = life.building_stage_percent
	var vehicle_lines: PackedInt32Array = life.vehicle_stage_percent
	ring.compact(LifeClock.tick_ms(snap.tick))  # The puffs that lived out give their slots back.
	if units != null:
		units.sync_rows()
	for row: int in ids.size():
		var type: int = types[row]
		var first: int = _first[type]
		var points: int = _first[type + 1] - first
		if (points == 0 and (_veh[type] < 0 or units == null)) or snap.build_left[row] != 0:
			continue
		var stage: int = BuildingDamage.stage_of(
			snap.hp[row], snap.type_max_hp[type], building_lines if points > 0 else vehicle_lines
		)
		if stage == 0:
			continue
		if points > 0:
			if buildings.is_shown(row):
				var centre: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
				if stage == 2 and _b_first[type + 1] > _b_first[type]:
					_burn_broken(ids[row], centre, type, first, points, life, view, snap.tick)
				else:
					_burn(ids[row], centre, first, points, stage, life, view, snap.tick)
		elif units.is_shown(row):
			_drive(snap, row, type, stage, life, view, world_to_local, units)
	_craters(snap, life, view, buildings, local)


func _due(style: int, id: int, salt: int, tick: int) -> bool:
	var every: int = _every[style]
	if every <= 0:
		return false
	var phase: int = LifeClock.pick(id, SALT_PHASE + salt, every)
	return AirFx.cycle(tick, phase, every) != AirFx.cycle(tick - 1, phase, every)
