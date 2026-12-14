extends DockView
## The reference of plan P893a's same-picture suite (`tests/view/test_p893_same_picture.gd`):
## the methods P893a changed, with their bodies from before it (OldDocks). Not a suite.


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
	_bay_busy.fill(0)
	for row: int in _ids.size():
		var bay: int = NO_BAY
		if harvest[snap.type_index[row]] > 0 and not _bay_id.is_empty():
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
