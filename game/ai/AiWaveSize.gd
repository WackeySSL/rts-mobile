class_name AiWaveSize
extends RefCounted
## The wave sizing of the army manager (P180, the cap of `wave_max_value`), moved out of `AiArmy`
## (row 227, ADAPT1 of `docs/plans/2026-12-16-adaptive-ai-difficulty.md`; no behaviour change): the
## strength a wave needs, the cap on what one wave takes and the launch value test of
## `AiArmy._launch`. It copies its three settings from the level and holds no reference to the army.

## Copied from the level: the first strength (credits), the growth per wave launched (percent) and
## the most value one wave takes (0 = no cap).
var first_strength: int = 0
var growth: int = 0
var max_value: int = 0
## Whether the last `launch_value` trimmed the ids to the cap.
var capped: bool = false
## The most a wave needs while the adaptive cap holds the army back (ADR 0069, `AiAdapt.wave_value`;
## -1: none): a wave launches at the lower of it and `strength`, so a capped army still attacks.
var adapt_value: int = -1
## The whole built army as production counts it for the cap (aircraft, the scout and units on guard
## or repair included; `AiProduction.army_built`). While the cap holds, a wave may also launch once
## it reaches `adapt_value`, so units the wave does not take cannot keep the home squad under the
## need for ever (lens 1 of ADAPT3).
var adapt_total: int = 0


static func create(level: AiDifficultyDef) -> AiWaveSize:
	var size: AiWaveSize = AiWaveSize.new()
	size.first_strength = maxi(level.wave_first_strength, 0)
	size.growth = maxi(level.wave_growth_percent, 0)
	size.max_value = maxi(level.wave_max_value, 0)
	return size


## The value of the wave about to launch from `ids` (the units that march, worth `value`), or -1
## when it may not launch: no unit, or, but in the all-in, `value` under the strength after
## `launched` waves (or `adapt_value`, when lower), unless the capped army is full (`adapt_total`).
## Over the cap (not in the all-in) it trims `ids` in place (`cap`) and sets `capped`.
func launch_value(
	view: PlayerView, ids: PackedInt32Array, value: int, launched: int, all_in: bool
) -> int:
	capped = false
	var need: int = strength(launched)
	if adapt_value >= 0:
		need = mini(need, adapt_value)
	var full: bool = adapt_value >= 0 and adapt_total >= adapt_value
	if ids.is_empty() or (not all_in and value < need and not full):
		return -1
	if not all_in and max_value > 0 and value > max_value:
		capped = true
		return cap(view, ids)
	return value


## Trims `ids` (in place) to the first units whose summed value stays within `max_value`, at
## least one; returns their value. The others stay home for the next wave.
func cap(view: PlayerView, ids: PackedInt32Array) -> int:
	# Own units only: `ids` are this army's members.
	var columns: Array[PackedInt32Array] = view.columns()
	var types: PackedInt32Array = columns[PlayerView.Column.TYPE]
	var hps: PackedInt32Array = columns[PlayerView.Column.HP]
	var sum: int = 0
	var keep: int = 0
	for id: int in ids:
		var row: int = view.row_of(id)
		var value: int = AiIntel.value_at(view, types[row], hps[row]) if row >= 0 else 0
		if keep > 0 and sum + value > max_value:
			break
		sum += value
		keep += 1
	ids.resize(keep)
	return sum


## The value a wave needs: the first strength, grown by the growth percent once per wave launched.
func strength(launched: int) -> int:
	var value: int = first_strength
	for _wave_no: int in launched:
		@warning_ignore("integer_division")
		value = value * (100 + growth) / 100
	return value
