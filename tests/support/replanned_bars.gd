extends HealthBarLayer
## The reference of `test_health_bar_kept_same.gd` (row 274): `HealthBarLayer`'s plan and glyph
## passes as they were when every frame planned every bar anew, byte for byte. Not a suite.


func _plan() -> void:
	_rects = 0
	_bar_count = 0
	_frames = 0
	_glyphs = 0
	_pips = 0
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null or unit_layer == null or unit_layer.camera == null:
		return
	unit_layer.sync_rows()  # One sync for the loop: the per-row answers below do not sync.
	if building_layer != null:
		building_layer.sync_rows()
	var count: int = snap.unit_id.size()
	var chosen: PackedInt32Array = (
		building_layer.selected_ids() if building_layer != null else _none
	)
	# Sized by _bar_first, which the closing write below reaches at [bar count] even for 0 units.
	if _bar_first.size() < count + 1:
		_bars.resize(count)
		_bar_first.resize(count + 1)
	var lines: PackedInt32Array = _stage_lines()
	var rect_room: int = count * (MAX_RECTS_PER_BAR + _tick_count()) + chosen.size() * FRAME_RECTS
	if _colors.size() < rect_room:
		_geometry.resize(rect_room * 4)
		_colors.resize(rect_room)
	var unit: float = _dp_px / unit_layer.camera.zoom.x  # World px per dp.
	var recent_since: int = int(unit_layer.clock.call()) - RECENT_MS
	var local_player: int = runner.scenario.local_player if runner.scenario != null else 1
	var alpha: float = runner.alpha()
	var owners: PackedInt32Array = snap.owner
	var types: PackedInt32Array = snap.type_index
	var hps: PackedInt32Array = snap.hp
	var max_hps: PackedInt32Array = snap.type_max_hp
	var armours: PackedInt32Array = snap.type_armour
	var prev_x: PackedInt32Array = snap.prev_pos_x
	var prev_y: PackedInt32Array = snap.prev_pos_y
	var cur_x: PackedInt32Array = snap.pos_x
	var cur_y: PackedInt32Array = snap.pos_y
	var sites: PackedInt32Array = snap.build_left
	var geometry: PackedFloat32Array = _geometry
	var colors: PackedColorArray = _colors
	var field: ReliefField = unit_layer.world_sort.relief  # A bar rides its unit up a plateau.
	var lifting: bool = not field.flat()
	# The per-row answers read once for the whole pass (row 211 PR B): the hit times, the ringed
	# rows as a mask, the table of what each type is, and whether an air ring or a chosen building
	# can matter at all; a row that none of them selects is skipped without a call.
	var hit_ms: PackedInt64Array = unit_layer.hit_times()
	unit_layer.fill_ring_mask(_ring_mask, count)
	var ring_mask: PackedByteArray = _ring_mask
	var kinds: PackedByteArray = _kinds_of(snap)
	var air_rings: bool = air_layer != null and air_layer.has_rings()
	var docked: PackedByteArray = unit_layer.docks.touched
	var ids: PackedInt32Array = snap.unit_id
	for row: int in count:
		var hit: int = hit_ms[row] if row < hit_ms.size() else UnitLayer.NEVER_HIT
		var selected: bool = ring_mask[row] != 0
		if not selected and not chosen.is_empty():
			selected = building_layer.is_selected(row)
		if not selected and air_rings:
			selected = air_layer.is_ringed(ids[row])
		var type: int = types[row]
		var kind: int = kinds[type] if type >= 0 and type < kinds.size() else 0
		var building: bool = (kind & KIND_BUILDING) != 0
		# P890: a complete building under its max hp shows its bar all the time (a site's hp
		# rises as it is built, so a site keeps the selected-or-hit rule).
		var damaged: bool = building and sites[row] == 0 and hps[row] < max_hps[type]
		if not (selected or damaged or (hit >= 0 and hit >= recent_since)):
			continue
		var flyer: bool = (kind & KIND_FLYER) != 0
		if building:
			if building_layer == null or not building_layer.is_shown(row):
				continue  # No layer to say, or the fog hides the footprint.
		elif flyer:
			if air_layer == null or not air_layer.is_shown(ids[row]):
				continue  # Selected or hit like a ground unit (ADR 0036 section 15), when drawn.
		elif not unit_layer.is_shown(row) or not _drawn_rig(row):
			continue  # A rig the fog hides has no bar (ADR 0010 section 2), nor one under the dust.
		var klass: int = INFANTRY_CLASS if armours[type] == World.Armour.INFANTRY else 0
		if building:
			var last: int = CLASS_WIDTH_DP.size() - BUILDING_CLASS  # The largest footprint with a width.
			klass = BUILDING_CLASS - 1 + clampi(snap.type_foot_w[type], 1, last)
		var shape: int = (0 if owners[row] == local_player else CLASS_WIDTH_DP.size()) + klass
		var width: int = _shape_width[shape]
		var fill_end: int = fill_end_dp(hps[row], max_hps[type], width)
		var fill_color: Color = enemy_color if shape >= CLASS_WIDTH_DP.size() else own_color
		# The unit's ground point now, the way UnitLayer puts its rig (a building's is its
		# footprint centre), and the bar's top-left corner, a lift above the top of its frame.
		var place: Vector2 = IsoProjection.ground_to_px(prev_x[row], prev_y[row]).lerp(
			IsoProjection.ground_to_px(cur_x[row], cur_y[row]), alpha
		)
		if not building and not flyer and row < docked.size() and docked[row] != 0:
			place += unit_layer.docks.offset_px(row, place)  # A docked tanker's rig (P800).
		var left: float = place.x - 0.5 * width * unit
		if lifting and not flyer:
			place.y -= field.lift_between(prev_x[row], prev_y[row], cur_x[row], cur_y[row], alpha)
		var lift: float = (
			building_layer.bar_lift_px(row)
			if building
			else (air_layer.bar_lift_px(row) if flyer else unit_layer.bar_lift_px(row))
		)
		var top: float = place.y - lift - (GAP_DP + HEIGHT_DP) * unit
		if owners[row] == local_player and air_layer != null:
			if air_layer.is_ringed(ids[row]):
				_plan_pips(snap, row, place.x, top, unit)
		_bars[_bar_count] = row
		_bar_first[_bar_count] = _rects
		_bar_count += 1
		var rects: PackedInt32Array = _shapes[shape]
		for at: int in range(0, _shape_rects[shape] * SHAPE_STRIDE, SHAPE_STRIDE):
			var from: int = rects[at]
			var to: int = from + rects[at + 2]
			var is_fill: bool = rects[at + 4] == 1
			if is_fill:
				to = mini(to, fill_end)  # A fill rect is clipped to x < fill_end.
				if to <= from:
					continue
			var out: int = _rects * 4
			geometry[out] = left + from * unit
			geometry[out + 1] = top + rects[at + 1] * unit
			geometry[out + 2] = (to - from) * unit
			geometry[out + 3] = rects[at + 3] * unit
			colors[_rects] = fill_color if is_fill else edge_color
			_rects += 1
		for pct: int in lines:  # P207: 1 dp wide inside the edge, on the last fill column of a line.
			if pct <= 0 or pct >= 100:
				continue
			var col: int = fill_end_dp(pct, 100, width) - 1
			var tick: int = _rects * 4
			geometry[tick] = left + col * unit
			geometry[tick + 1] = top + EDGE_DP * unit
			geometry[tick + 2] = unit
			geometry[tick + 3] = (HEIGHT_DP - 2 * EDGE_DP) * unit
			colors[_rects] = tick_fill_color if col < fill_end else tick_track_color
			_rects += 1
	_bar_first[_bar_count] = _rects
	_plan_frames(snap, chosen, unit, local_player)
	_put_pips(unit)
	_plan_glyphs(snap, unit, local_player)


func _plan_mend_glyphs(snap: MatchSnapshot, unit: float, local_player: int) -> void:
	if building_layer == null:
		return
	var rise: float = (GAP_DP + HEIGHT_DP + GLYPH_GAP_DP + GLYPH_DP) * unit
	var owners: PackedInt32Array = snap.owner
	var switches: PackedInt32Array = snap.cargo
	var types: PackedInt32Array = snap.type_index
	var pending: PackedInt32Array = snap.build_left
	var foot: PackedInt32Array = snap.type_foot_w
	var life: PackedInt32Array = snap.hp
	for row: int in switches.size():
		if (
			owners[row] == local_player  # First: an enemy's switch is never read.
			and switches[row] == 1
			and foot[types[row]] > 0
			and pending[row] == 0
			and life[row] > 0
			and building_layer.is_shown(row)
		):
			_put_glyph(snap, row, rise, true)


func _plan_power_glyphs(snap: MatchSnapshot, unit: float, local_player: int) -> void:
	_glyph_side = GLYPH_DP * unit
	_offline_glyphs = 0
	if building_layer == null:
		return
	var until: PackedInt32Array = snap.offline_until  # Aliased once: no property read per row.
	var tick: int = snap.tick
	var rise: float = (GAP_DP + HEIGHT_DP + GLYPH_GAP_DP + GLYPH_DP) * unit
	for row: int in until.size():
		if until[row] > tick and building_layer.is_shown(row):
			_put_glyph(snap, row, rise)
	_offline_glyphs = _glyphs
	var made: PackedInt32Array = snap.power_made
	var used: PackedInt32Array = snap.power_used
	if local_player < 0 or local_player >= mini(made.size(), used.size()):
		return
	if used[local_player] <= made[local_player] or not warn_low:
		return
	# Low power: every own defence, a complete building with a weapon that no blackout holds off,
	# holds its fire (`Combat.fire` reads no `type_power`), so it wears the offline glyph and joins
	# the offline group; every other consumer follows with the low-power glyph.
	var owners: PackedInt32Array = snap.owner
	var weapons: PackedInt32Array = snap.type_weapon
	var types: PackedInt32Array = snap.type_index
	var foot: PackedInt32Array = snap.type_foot_w
	var sites: PackedInt32Array = snap.build_left
	for row: int in until.size():
		var type: int = types[row]
		if (
			owners[row] == local_player
			and weapons[type] >= 0
			and foot[type] > 0
			and sites[row] == 0
			and until[row] <= tick
		):
			_put_glyph(snap, row, rise)
	_offline_glyphs = _glyphs
	for row: int in until.size():
		if (
			owners[row] == local_player
			and weapons[types[row]] < 0
			and PowerConsumers.is_consumer(snap, row)
		):
			_put_glyph(snap, row, rise)


func _kinds_of(snap: MatchSnapshot) -> PackedByteArray:
	_kinds.resize(maxi(snap.type_foot_w.size(), snap.type_layer_bit.size()))
	for type: int in _kinds.size():
		_kinds[type] = (
			(KIND_BUILDING if WorldSort.is_building(snap, type) else 0)
			| (KIND_FLYER if WorldSort.is_flyer(snap, type) else 0)
		)
	return _kinds
