class_name AiAllInBatch
extends RefCounted
## The all-in's batches (plan row P895): from `all_in_tick` the home squad joins the wave in the
## field only in batches, not unit by unit as each one leaves its factory, so the reinforcements
## reach the front together instead of a line of single units the defences pick off. A batch goes
## once the home squad (the units waiting at the staging point, where the `RALLY` gathers them) is
## worth `all_in_batch_value` (credits, scaled by hp), or once `all_in_batch_ticks` have passed
## since the last batch (the clock starts at the all-in's first think in the field), whichever
## comes first. `AiArmy` sends the batch as one `ATTACK_MOVE`. Both 0 (Easy, Normal, the frozen
## files): every think, as before. Reads the view only; no draws, no Command of its own.

## Copied from the level: the value that releases a batch (0: none) and the ticks after which one
## goes anyway (0: no timeout).
var value_min: int = 0
var ticks_max: int = 0
## Over the match, for the suites: batches released.
var batches: int = 0
## The tick of the last batch, or of the all-in's first think in the field (-1: not yet).
var _last: int = -1


## The batching of `level` (null: off).
static func create(level: AiDifficultyDef) -> AiAllInBatch:
	var batch: AiAllInBatch = AiAllInBatch.new()
	if level != null:
		batch.value_min = maxi(level.all_in_batch_value, 0)
		batch.ticks_max = maxi(level.all_in_batch_ticks, 0)
	return batch


## Whether the home squad `ids` (not empty) may join the wave now.
func ready(view: PlayerView, ids: PackedInt32Array) -> bool:
	if value_min == 0 and ticks_max == 0:
		return true
	if _last < 0:
		_last = view.tick
	if ticks_max > 0 and view.tick - _last >= ticks_max:
		return true
	if value_min == 0:
		return false
	var value: int = 0
	for id: int in ids:
		var row: int = view.row_of(id)
		if row >= 0:
			value += AiIntel.value_at(view, view.row_type(row), view.row_hp(row))
	return value >= value_min


## The batch went: the clock starts again.
func sent(view: PlayerView) -> void:
	if value_min == 0 and ticks_max == 0:
		return
	_last = view.tick
	batches += 1
