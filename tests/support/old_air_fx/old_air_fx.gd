extends AirFx
## The reference of `test_air_fx_same_picture.gd` (row 274): `AirFx` with `_on_ticked` and
## `_emit_ambient` as they were on main before the row. Not a suite.

const OldDamage: GDScript = preload("res://tests/support/old_air_fx/old_damage_fx.gd")
const OldPuff: GDScript = preload("res://tests/support/old_air_fx/old_puff_fx.gd")


func _init() -> void:
	_dmg = OldDamage.new()
	_puff = OldPuff.new()
	_rings[0] = _dmg.ring
	_rings[3] = _puff.ring


## This reference in the place of the layer of `life_fx`, wired as it is and heard at its place in
## the order of `ticked` (its probe calls the reference instead). Frees the layer.
static func take_over(life_fx: LifeFx, probes: Array[HandlerProbe]) -> AirFx:
	var layer: AirFx = life_fx.air
	var old: AirFx = (load("res://tests/support/old_air_fx/old_air_fx.gd") as GDScript).new()
	for property: StringName in [
		&"name",
		&"runner",
		&"camera",
		&"life",
		&"reveal_enemies",
		&"building_layer",
		&"unit_layer",
	]:
		old.set(property, layer.get(property))
	life_fx.remove_child(layer)
	life_fx.add_child(old)  # Its `_ready` links the collapses to it, and hears `ticked` last.
	life_fx.air = old
	old.runner.ticked.disconnect(old._on_ticked)
	var swapped: int = 0
	for probe: HandlerProbe in probes:
		if probe._target == layer._on_ticked:
			probe._target = old._on_ticked
			swapped += 1
	assert(swapped == 1)
	layer.free()
	return old


func _on_ticked(_tick: int) -> void:
	var snap: MatchSnapshot = runner.snapshot
	if snap == null or life == null:
		return
	_follow_match(snap)
	if building_layer == null:
		return
	# The buildings that fell or were placed in this tick first: the layer starts the collapses and
	# ends the crater smoke under a new building before the rings below are fed.
	building_layer.sync_rows()
	_make_ring_if_resized()
	if not _sync_types(snap):
		return
	var view: Rect2 = Rect2()  # Without a camera nothing is in view.
	if camera != null:
		view = camera.visible_world_rect().grow(BuildingLayer.ANIM_MARGIN_PX)
	if _size > 0 and not life.reduced:
		_read_numbers()
		_emit_ambient(snap, view)
	_dmg.read(life)
	_dmg.emit(
		snap,
		view,
		life,
		building_layer,
		unit_layer,
		get_global_transform().affine_inverse(),
		FogLayer.local_player_of(runner)
	)
	_hit.read(life)
	_hit.emit(snap, life, building_layer, view)
	_puff.read(life)
	_puff.emit(
		snap,
		life,
		view,
		building_layer,
		unit_layer,
		get_global_transform().affine_inverse(),
		FogLayer.local_player_of(runner),
		reveal_enemies
	)
	_repair.read(life)
	_repair.emit(snap, life, view, FogLayer.local_player_of(runner), reveal_enemies)
	_collapse.read(life)
	_collapse.emit(snap, life, view)


func _emit_ambient(snap: MatchSnapshot, view: Rect2) -> void:
	var tick: int = snap.tick
	var types: PackedInt32Array = snap.type_index
	var building: PackedInt32Array = snap.build_left
	var offline: PackedInt32Array = snap.offline_until
	var ids: PackedInt32Array = snap.unit_id
	var bays: DockView = docks if docks != null else (unit_layer.docks if unit_layer else null)
	for row: int in ids.size():
		var first: int = _type_first[types[row]]
		var last: int = _type_first[types[row] + 1]
		if first == last or building[row] != 0 or offline[row] > tick:
			continue
		if not building_layer.is_shown(row):
			continue
		# A refinery with a tanker at its bay pumps (P804): its own rate and size.
		var pumping: bool = (
			bays != null and _type_pumps[types[row]] == 1 and bays.bay_busy(ids[row])
		)
		var centre: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
		var stage: int = -1  # Read when an emitter of the row can go quiet.
		for em: int in range(first, last):
			var kind: int = _em_kind[em]
			var every: int = _pump_ms[kind] if pumping else _emit_ms[kind]
			if every <= 0:
				continue
			if _em_quiet[em] > 0:
				if stage < 0:
					stage = _stage_of(snap, row)
				if stage >= _em_quiet[em]:
					continue
			var phase: int = phase_ms(ids[row], _em_index[em], every)
			if cycle(tick, phase, every) == cycle(tick - 1, phase, every):
				continue
			var spot: Vector2 = centre + _em_at[em]
			if view.has_point(spot):
				var look: int = LifeClock.mix(ids[row], SALT_LOOK + tick + em)
				_add(spot, tick, kind, look, _pump_scale[kind] if pumping else 1.0)
