class_name AiAdapt
extends RefCounted
## The in-match cap of an Easy or Normal computer player (ADR 0069, accepted; plan row ADAPT3): it
## holds its army at a share of the strength of the player it adapts to, never above its level as
## it plays today. Each think it takes that player's strength (`SideStrength`, handed by the
## driver; a cap-only read, ADR 0069 section 2), keeps the peak of the last `window_ticks` and gives
## `cap`, the most army value production may hold (-1: no cap), and `wave_value`, the most a wave
## needs before it may launch (-1: the level's own rule). It only lowers what the AI does, never
## raises it. It draws no random number and uses no clock. Off (`army_percent` 0, Hard) or with no
## strength handed (no target), both stay -1.

## Copied from the level (ADR 0069 section 1): the share of the player's strength the army may
## hold, the share of its armed buildings counted in, the floor of the cap (army value), the
## window of the peak (ticks), and the share of the cap a wave needs (0: the level's own rule).
var army_percent: int = 0
var defence_percent: int = 0
var floor_value: int = 0
var window_ticks: int = 0
var wave_percent: int = 0
## The answers of the last `update`.
var cap: int = -1
var wave_value: int = -1

## The samples of the window: the player's strength and the tick it was read at, a ring.
var _values: PackedInt32Array = PackedInt32Array()
var _ticks: PackedInt32Array = PackedInt32Array()
var _next: int = 0

## The cap of a seat at `level` that thinks every `think_period` ticks; the ring is sized once.
@warning_ignore("integer_division")
static func create(level: AiDifficultyDef, think_period: int) -> AiAdapt:
	var adapt: AiAdapt = AiAdapt.new()
	adapt.army_percent = maxi(level.adapt_army_percent, 0)
	adapt.defence_percent = maxi(level.adapt_defence_percent, 0)
	adapt.floor_value = maxi(level.adapt_floor, 0)
	adapt.window_ticks = maxi(level.adapt_window_ticks, 0)
	adapt.wave_percent = maxi(level.adapt_wave_percent, 0)
	var size: int = adapt.window_ticks / maxi(think_period, 1) + 1
	adapt._values.resize(size)
	adapt._ticks.resize(size)
	adapt._ticks.fill(-1)
	return adapt


## Takes `strength` (null: no target) at its tick and sets `cap` and `wave_value`.
@warning_ignore("integer_division")
func update(strength: SideStrength) -> void:
	if army_percent <= 0 or strength == null or _values.is_empty():
		cap = -1
		wave_value = -1
		return
	_values[_next] = strength.army_value + strength.defence_value * defence_percent / 100
	_ticks[_next] = strength.tick
	_next = (_next + 1) % _values.size()
	var peak: int = 0
	for index: int in _values.size():
		var at: int = _ticks[index]
		if at >= 0 and at > strength.tick - window_ticks - 1 and at <= strength.tick:
			peak = maxi(peak, _values[index])
	cap = maxi(floor_value, peak * army_percent / 100)
	# The share of the cap, not floored again: production keeps the army at or under the cap, so a
	# wave value equal to the cap (a cap at the floor) could never be reached.
	wave_value = cap * wave_percent / 100 if wave_percent > 0 else -1
