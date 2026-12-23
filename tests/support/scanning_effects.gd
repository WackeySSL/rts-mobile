extends EffectsLayer
## The reference of `test_effects_trim_same.gd` (row 274): `EffectsLayer._plan` as it was when it
## read every slot of the ring that was ever used, byte for byte. Not a suite.


## Plans the lines and the quads of the frame from the ring, oldest effect first so a newer one
## is painted over an older one. Allocates nothing: the plan arrays are sized by the ring.
func _plan() -> void:
	_lines = 0
	_quads = 0
	flashes.begin()
	_bombs.begin()
	if _count == 0:
		return
	var now: int = int(clock.call())
	if now >= _live_until:
		_empty()  # Nothing is left alive; later frames skip the scan.
		return
	var unit: float = _dp_px / get_canvas_transform().get_scale().x  # World px per dp.
	var slot: int = _head - _count
	if slot < 0:
		slot += _size
	for _step: int in _count:
		var kind: int = _kind[slot]
		var age: int = maxi(now - _born[slot], 0)
		# A bomb's target starts at the landing (P887): not drawn before it.
		var started: bool = now >= _born[slot] or _later[slot] == 0
		if started and age < lifetime_ms(kind):
			_plan_effect(slot, kind, age, unit)
		slot += 1
		if slot == _size:
			slot = 0
