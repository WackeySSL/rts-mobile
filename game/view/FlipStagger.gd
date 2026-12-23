class_name FlipStagger
extends RefCounted
## Which rigs do the hull side of their flip work on a publish frame (row 249; `UnitLayer`). On a
## publish frame half of the rigs skip it and owe it to the next frame, where they do it with the
## newest pair and the time of both frames. The rule: with no half owing, the rows of parity
## `first_half` go first and `first_half` flips at each publish; with a half owing (a publish in
## the next frame, a catch-up of two ticks), that half goes first and the others owe. So no frame
## does both halves and a rig owes for one frame only. `owed` is per row and follows the rows by
## unit id (the layer's merge).

const RUN: int = 0  ## Do the hull side as in every frame.
const SKIP: int = 1  ## Owe it to the next frame.
const NOT_OWING: int = 2  ## See `skips`.
const CATCH_UP: int = 2  ## Do it, with the turn of the frame it missed too.

var owed: PackedByteArray = PackedByteArray()
var flip_tick: int = -1  ## The tick the last whole pass saw; -1 before a match's first.
var first_half: int = 0
var owed_delta: float = 0.0  ## The frame time the owing rigs missed, s.
var catch_up_s: float = 0.0  ## `owed_delta` as it was when this frame began.
## Who skips in this pass, for a loop that keeps `owed` itself: -1 nobody, 0 or 1 the rows of that
## parity, `NOT_OWING` (2) those that do not owe.
var skips: int = -1
var _publish: bool = false
var _owing: bool = false


## A whole pass of tick `tick`, frame time `delta`; `enabled` is the layer's switch. A match's first
## pass (and a layer with the switch off) staggers nothing.
func begin(enabled: bool, tick: int, delta: float) -> void:
	_publish = enabled and tick != flip_tick and flip_tick >= 0
	flip_tick = tick
	catch_up_s = owed_delta
	_owing = _publish and owed.has(1)
	if _publish:
		if not _owing:
			first_half ^= 1
		owed_delta = delta
	skips = (NOT_OWING if _owing else 1 - first_half) if _publish else -1


## What row `row` does in this pass: RUN, SKIP or CATCH_UP; its debt is kept up to date.
func take(row: int) -> int:
	var was_owed: bool = owed[row] != 0
	var skip: bool = _publish and ((not was_owed) if _owing else (row & 1) != first_half)
	if skip or was_owed:
		owed[row] = 1 if skip else 0
	if skip:
		return SKIP
	return CATCH_UP if was_owed else RUN


func clear() -> void:
	owed.clear()
	flip_tick = -1
