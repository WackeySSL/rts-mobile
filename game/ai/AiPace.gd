class_name AiPace
extends RefCounted
## The wave's pace (review row AI2a): a wave whose fastest member is more than `pace_percent`
## faster than its slowest (`PlayerView.type_speed`) does not string out on the way. At the launch
## it is sent to a gather point `gather_tiles` short of its goal, on the line from the staging
## point, instead of the goal; once its slowest member (the pace unit: the lowest speed, the lower
## id on a tie) is within `gather_tiles` of that point, or gone, the whole wave is sent on to the
## goal with one `ATTACK_MOVE`. Both legs are `ATTACK_MOVE`s of owner ARMY, one goal cell at a time
## like every wave order, so the fast units wait at the point and fight on the way as before.
##
## No pace for the all-in, for a goal the plateau climb stages at (`AiArmy._aim` gathers the wave
## there already), for a goal within twice `gather_tiles` of the staging point, or for a wave whose
## speeds are within the percent. Faction-neutral, no draws, no Command of its own: `AiArmy` sends
## the orders, and the memory keeps the point and the pace unit (`AiMemory.wave_gather_x/y`,
## `wave_pace_id`). Off (the frozen files) while `pace_percent` or `gather_tiles` is 0.

## Copied from the level: the speed spread that paces a wave (percent of the slowest; 0 = off) and
## the distance of the gather point from the goal, which is also the reach that releases it.
var pace_percent: int = 0
var gather_tiles: int = 0
## Over the match, for the suites: waves sent to a gather point, and waves released from one.
var paced: int = 0
var released: int = 0


static func create(level: AiDifficultyDef) -> AiPace:
	var pace: AiPace = AiPace.new()
	pace.pace_percent = maxi(level.wave_pace_percent, 0)
	pace.gather_tiles = maxi(level.wave_gather_tiles, 0)
	return pace


## The launch's first leg for the wave of `ids` aimed at `goal` (tiles): the gather point when the
## wave is paced, else `goal`. It writes nothing: `fix` records the pace once the order is sent.
@warning_ignore("integer_division")
func first_leg(
	view: PlayerView, memory: AiMemory, ids: PackedInt32Array, goal: Vector2i
) -> Vector2i:
	if pace_percent <= 0 or gather_tiles <= 0 or memory.wave_stage != AiMemory.NONE:
		return goal
	if _pace_unit(view, ids) == AiMemory.NONE:
		return goal
	var from: Vector2i = Vector2i(memory.staging_x, memory.staging_y)
	var along: Vector2i = goal - from
	var length: int = FixedMath.isqrt(along.x * along.x + along.y * along.y)
	if length <= 2 * gather_tiles:
		return goal
	return goal - along * gather_tiles / length


## Records the pace of a wave launched with `first` as its first leg toward `goal`: the point and
## the pace unit when `first` is a gather point; else no pace.
func fix(
	view: PlayerView, memory: AiMemory, ids: PackedInt32Array, first: Vector2i, goal: Vector2i
) -> void:
	clear(memory)
	if first == goal:
		return
	memory.wave_gather_x = first.x
	memory.wave_gather_y = first.y
	memory.wave_pace_id = _pace_unit(view, ids)
	paced += 1


## The goal the wave in the field heads for now, for `target` (tiles): the gather point while the
## wave is paced and its pace unit lives and is farther than `gather_tiles` from the point; else
## `target`, and the pace is over.
func leg(view: PlayerView, memory: AiMemory, target: Vector2i) -> Vector2i:
	if memory.wave_pace_id == AiMemory.NONE:
		return target
	var gather: Vector2i = Vector2i(memory.wave_gather_x, memory.wave_gather_y)
	var row: int = view.row_of(memory.wave_pace_id)
	if row >= 0:
		var at: Vector2i = AiIntel._tile(view.row_pos(row))
		if AiIntel._distance(at, gather) > gather_tiles * gather_tiles:
			return gather
	clear(memory)
	released += 1
	return target


## No pace (a launch, a release, a wave that ended).
static func clear(memory: AiMemory) -> void:
	memory.wave_gather_x = AiMemory.NONE
	memory.wave_gather_y = AiMemory.NONE
	memory.wave_pace_id = AiMemory.NONE


## The pace unit of `ids` (own rows): the slowest, the lower id on a tie, when the fastest is more
## than `pace_percent` faster than it; NONE when the wave keeps one pace (or has no moving unit).
func _pace_unit(view: PlayerView, ids: PackedInt32Array) -> int:
	var speeds: PackedInt32Array = view.type_speed
	var slowest: int = 0
	var fastest: int = 0
	var unit: int = AiMemory.NONE
	for id: int in ids:
		var type: int = view.row_type(view.row_of(id))
		var speed: int = speeds[type] if type >= 0 and type < speeds.size() else 0
		if speed <= 0:
			continue
		if unit == AiMemory.NONE or speed < slowest or (speed == slowest and id < unit):
			slowest = speed
			unit = id
		fastest = maxi(fastest, speed)
	if unit == AiMemory.NONE or fastest * 100 <= slowest * (100 + pace_percent):
		return AiMemory.NONE
	return unit
