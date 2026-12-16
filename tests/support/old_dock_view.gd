extends DockView
## The reference of `test_unit_layer_same_placement.gd` (row 211 PR B): `DockView.begin` and
## `_list_rows` as they were, listing the rows once for every tick. Not a suite.


## Brings the bays and the rows up to `snap` and decides, for each tanker row, whether it is docked
## this frame, for `player` (the local player) at match time `now_ms`, with `settings`' numbers and
## its `reduced` flag.
func begin(
	snap: MatchSnapshot,
	sheets: WorldSort,
	player: int,
	now_ms: float,
	settings: LifeSettings,
	reveal_enemies: bool = false
) -> void:
	var fogged: bool = not reveal_enemies and FogLayer.covers(snap.fog, player)
	_fog_at = (player - 1) * snap.fog.cells if fogged else -1
	dock_view_milli = settings.dock_view_milli
	dock_settle_ms = settings.dock_settle_ms
	var reduced: bool = settings.reduced
	if snap.match_serial != _serial or snap.rows_version != _rows_version:
		_follow(snap, sheets)
	var elapsed: float = maxf(now_ms - _clock_ms, 0.0)
	_clock_ms = now_ms
	_step = 1.0 if dock_settle_ms <= 0 else elapsed / dock_settle_ms
	var harvest: PackedInt32Array = snap.type_harvest
	var types: PackedInt32Array = snap.type_index
	if snap.tick != _rows_tick:
		_list_rows(harvest, types, snap.tick)
	var bays: bool = not _bay_id.is_empty()
	_bay_busy.fill(0)
	for at: int in _row_count:
		var row: int = _rows[at]
		var bay: int = NO_BAY
		if harvest[types[row]] > 0 and bays:
			bay = _bay_of(snap, row, player)
			if bay != NO_BAY:
				_bay_busy[bay] = 1  # The arm works under `reduced` too; only the snap stops.
		if reduced:
			bay = NO_BAY
		_docked[row] = 1 if bay != NO_BAY else 0
		if bay != NO_BAY:
			_at[row] = bay
		var want: float = 1.0 if bay != NO_BAY else 0.0
		if reduced:
			_weight[row] = 0.0
		elif _weight[row] != want:
			_weight[row] = move_toward(_weight[row], want, _step)


func _list_rows(harvest: PackedInt32Array, types: PackedInt32Array, tick: int) -> void:
	_rows_tick = tick
	_row_count = 0
	touched.fill(0)
	for row: int in _ids.size():
		if harvest[types[row]] > 0 or _weight[row] > 0.0 or _docked[row] != 0:
			_rows[_row_count] = row
			_row_count += 1
			touched[row] = 1
