extends UnitLayer
## The reference of `test_unit_layer_hits_same.gd` (row 211): `UnitLayer` with `_note_hits` as it
## was before it returned at once when no row's hp had changed. Not a suite.


func _note_hits(snap: MatchSnapshot) -> void:
	_hp_tick = snap.tick
	var hp: PackedInt32Array = snap.hp
	var last_hp: PackedInt32Array = _last_hp
	var hit_ms: PackedInt64Array = _hit_ms
	var now: int = NEVER_HIT
	for row: int in hp.size():
		if hp[row] != last_hp[row]:
			if hp[row] < last_hp[row]:
				if now == NEVER_HIT:
					now = clock.call()
				hit_ms[row] = now
			_note_stage(snap, row)
		last_hp[row] = hp[row]
