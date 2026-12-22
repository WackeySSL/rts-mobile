extends PuffFx
## The reference of `test_air_fx_same_picture.gd` (row 274): `PuffFx` with the functions of a tick
## as they were on main before the row. Not a suite.


func emit(
	snap: MatchSnapshot,
	life: LifeSettings,
	view: Rect2,
	buildings: BuildingLayer,
	units: UnitLayer,
	world_to_local: Transform2D,
	local: int,
	reveal: bool
) -> void:
	ring.compact(LifeClock.tick_ms(snap.tick))
	_sync_rows(snap, life)
	var reduced: bool = life.reduced
	follow_reduced(reduced)
	var events: PackedInt32Array = snap.events
	var speeds: PackedInt32Array = snap.weapon_projectile_speed
	if not reduced and life.muzzle_smoke_ms > 0:
		if units != null:  # Its rows follow this snapshot (a unit gone or new in this tick).
			units.sync_rows()
		for at: int in range(0, events.size(), World.EVENT_STRIDE):
			if events[at] != World.Event.SHOT:
				continue
			var weapon: int = events[at + 5]
			if weapon >= 0 and weapon < speeds.size() and speeds[weapon] > 0:
				_muzzle(snap, at, life, view, buildings, units, local, reveal)
	_drive(snap, life, view, units, world_to_local, reduced)
	_sites(snap, life, view, buildings)


func _drive(
	snap: MatchSnapshot,
	life: LifeSettings,
	view: Rect2,
	units: UnitLayer,
	world_to_local: Transform2D,
	reduced: bool
) -> void:
	if units != null:
		units.sync_rows()  # The rigs and headings below are of this tick's rows.
	var ids: PackedInt32Array = snap.unit_id
	var types: PackedInt32Array = snap.type_index
	var speeds: PackedInt32Array = snap.type_speed
	var tick: int = snap.tick
	var born: float = LifeClock.tick_ms(tick)
	for row: int in ids.size():
		var point: int = _exhaust[types[row]]
		if point < 0:
			continue
		# Driving is UnitLayer's `walking` (P140b): at least half a step in the last tick. A creep
		# under half a step is neither driving nor a start. (A separation push is up to half a step
		# a tick or more and is not told apart: UnitLayer also needs an order, which is not read.)
		var dx: int = snap.pos_x[row] - snap.prev_pos_x[row]
		var dy: int = snap.pos_y[row] - snap.prev_pos_y[row]
		var step: int = dx * dx + dy * dy
		var speed: int = speeds[types[row]]
		var walking: bool = step > 0 and 4 * step >= speed * speed
		var started: bool = walking and _moving[row] == 0
		_moving[row] = 1 if walking else 0
		if reduced or life.exhaust_ms <= 0 or units == null or (walking and not started):
			continue
		var id: int = ids[row]
		if not started:  # Standing: puffs when its own cycle turns over.
			var every: int = _every[row]
			if (
				every <= 0
				or (
					AirFx.cycle(tick, _phase[row], every)
					== AirFx.cycle(tick - 1, _phase[row], every)
				)
			):
				continue
		if not units.is_shown(row):
			continue
		var sheet: IsoSheetDef = _sheets[types[row]]
		var rig: Node2D = units.rig(row)
		var base: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
		if rig != null:
			base = world_to_local * rig.global_position
		var dir: int = UnitLayer.frame_of(units.heading(row), sheet.counts[0])
		var spot: Vector2 = base + sheet.emitter_point(point, dir) * WorldSort.ART_SCALE
		if view.has_point(spot):
			ring.add(Style.EXHAUST, spot, born, LifeClock.mix(id, SALT_LOOK + tick))


func _sites(snap: MatchSnapshot, life: LifeSettings, view: Rect2, buildings: BuildingLayer) -> void:
	var every: int = life.spark_ms
	if every <= 0 or life.spark_life_ms <= 0 or buildings == null:
		return
	var tick: int = snap.tick
	var ids: PackedInt32Array = snap.unit_id
	var born: float = LifeClock.tick_ms(tick)
	for row: int in ids.size():
		var type: int = snap.type_index[row]
		if snap.build_left[row] <= 0 or snap.type_foot_w[type] <= 0:
			continue
		var id: int = ids[row]
		var phase: int = LifeClock.pick(id, SALT_SPARK_PHASE, every)
		if AirFx.cycle(tick, phase, every) == AirFx.cycle(tick - 1, phase, every):
			continue
		if not buildings.is_shown(row):
			continue
		var look: int = LifeClock.mix(id, SALT_SPARK_LOOK + tick)
		var spot: Vector2 = (
			IsoProjection.ground_to_px(
				snap.pos_x[row] + _across(id, tick, SALT_SPARK_SPOT, snap.type_foot_w[type]),
				snap.pos_y[row] + _across(id, tick, SALT_SPARK_SPOT + 1, snap.type_foot_h[type])
			)
			- Vector2(0.0, life.spark_lift_px)
		)
		if view.has_point(spot):
			ring.add(Style.SPARK, spot, born, look)


func _sync_rows(snap: MatchSnapshot, life: LifeSettings) -> void:
	var ids: PackedInt32Array = snap.unit_id
	if (
		snap.rows_version == _rows_version
		and ids.size() == _moving.size()
		and life.puff_idle_ms == _idle_key
	):
		return
	var next: PackedByteArray = PackedByteArray()
	next.resize(ids.size())
	_every.resize(ids.size())
	_phase.resize(ids.size())
	var low: int = life.puff_idle_ms.x
	for row: int in ids.size():
		var old: int = _ids.bsearch(ids[row])
		if old < _ids.size() and _ids[old] == ids[row]:
			next[row] = _moving[old]
		var every: int = 0
		if low > 0:
			every = (
				low + LifeClock.pick(ids[row], SALT_EVERY, maxi(life.puff_idle_ms.y - low, 0) + 1)
			)
		_every[row] = every
		_phase[row] = LifeClock.pick(ids[row], SALT_PHASE, every)
	_idle_key = life.puff_idle_ms
	_moving = next
	_ids = ids  # An alias: published snapshots are never written, so it cannot change under us.
	_rows_version = snap.rows_version
