extends DeployView
## The reference of plan P893a's same-picture suite (`tests/view/test_p893_same_picture.gd`):
## the methods P893a changed, with their bodies from before it (OldDeploy). Not a suite.


func play(
	snap: MatchSnapshot, now_ms: float, player: int, reveal: bool, life: LifeSettings, air: AirFx
) -> void:
	if snap.match_serial != _serial:
		clear()
		_serial = snap.match_serial
	_stamp += 1
	var ready: PackedInt32Array = snap.ready_tick
	var from: float = float(life.deploy_hide_percent if life.reduced else life.deploy_brace_percent)
	for row: int in ready.size():
		if ready[row] <= 0 or not setting_up(snap, row):
			continue
		if progress(snap, row, now_ms) * 100.0 < from:
			continue
		var rise: Rise = _find(snap.unit_id[row])
		if rise == null and not _bare.has(snap.unit_id[row]):
			rise = _begin(snap, row)
		if rise != null:
			rise.stamp = _stamp
			_play_rise(rise, snap, row, now_ms, player, reveal, life, air)
	var at: int = _list.size() - 1
	while at >= 0:
		if _list[at].stamp != _stamp:
			_end(at)
		at -= 1
