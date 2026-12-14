class_name AiRegroup
extends RefCounted
## The regroup of a strung-out front (plan row P895b): a wave that has broken in but stands mostly
## on the road (its units arriving one by one, the survivors of the first push and the all-in's
## joiners) falls back and gathers before it pushes again, so the base is not fed one unit at a
## time while the defender rebuilds. On a think of the wave in the field, with no hold and the
## cooldown over, the front is the wave's value within `regroup_tiles` of its goal; when it is above
## 0 (the wave has reached the base) and under `regroup_percent` of the wave's value, the wave holds
## at a point on the line from the staging point to the goal, `regroup_tiles` beyond the reach of
## the armed enemy buildings there (`AiAssembly`'s clearance, seen or remembered). The hold ends
## once `regroup_percent` of the wave's value stands within the assembly reach
## (`assembly_reach_tiles`) of the point, or `regroup_ticks` after it began, and the next may
## begin `regroup_cooldown_ticks` after that. It works in the all-in too: the joiners go to the
## wave's goal, which is the point while the wave holds. `AiArmy` reads `hold` as an assembly (no
## siege and no focus fire meanwhile) and sends the wave to `leg`'s point with its usual order. The
## state lives here, not in `AiMemory`. Ints only, no draws, no Command of its own. Off (Easy, the
## frozen files) while `regroup_percent` is 0.

## Copied from the level: the share (percent; 0: off), the distance (tiles), the timeout and the
## cooldown (ticks), and the reach that counts a unit as gathered (tiles).
var percent: int = 0
var tiles: int = 0
var timeout_ticks: int = 0
var cooldown_ticks: int = 0
var reach_tiles: int = 0
## Over the match, for the suites: holds begun and holds released.
var holds: int = 0
var released: int = 0
## The hold point (tiles; x -1: no hold), the tick it began, and the tick from which the next may
## begin.
var _point: Vector2i = Vector2i(-1, -1)
var _since: int = 0
var _next: int = 0


static func create(level: AiDifficultyDef) -> AiRegroup:
	var regroup: AiRegroup = AiRegroup.new()
	if level == null:
		return regroup
	regroup.percent = clampi(level.regroup_percent, 0, 100)
	regroup.tiles = maxi(level.regroup_tiles, 0)
	regroup.timeout_ticks = maxi(level.regroup_ticks, 0)
	regroup.cooldown_ticks = maxi(level.regroup_cooldown_ticks, 0)
	regroup.reach_tiles = maxi(level.assembly_reach_tiles, 0)
	return regroup


## One think of the wave in the field of `army`: ends a hold that has gathered or timed out, else
## begins one when the front is strung out. True while the wave holds.
func hold(army: AiArmy, view: PlayerView, memory: AiMemory) -> bool:
	if percent == 0 or not memory.has_base_estimate():
		return false
	var goal: Vector2i = Vector2i(
		memory.squad_goal_x[AiArmy.WAVE], memory.squad_goal_y[AiArmy.WAVE]
	)
	if _point.x >= 0:
		var gathered: Vector2i = _share(view, memory, _point, reach_tiles)
		if (
			gathered.y * 100 >= gathered.x * percent
			or (timeout_ticks > 0 and view.tick - _since >= timeout_ticks)
		):
			_point = Vector2i(-1, -1)
			_next = view.tick + cooldown_ticks
			released += 1
		return _point.x >= 0
	if view.tick < _next or goal.x < 0:
		return false
	var front: Vector2i = _share(view, memory, goal, tiles)
	if front.y <= 0 or front.y * 100 >= front.x * percent:
		return false
	var point: Vector2i = _hold_point(army, view, memory, goal)
	if point == goal:
		return false
	_point = point
	_since = view.tick
	holds += 1
	return true


## The wave's leg: the hold point while the wave holds, else `target`.
func leg(target: Vector2i) -> Vector2i:
	return _point if _point.x >= 0 else target


## The wave's value (x) and the part of it within `radius` tiles of `point` (y), cost scaled by hp,
## over the memory's member list (no pass over the view's rows).
func _share(view: PlayerView, memory: AiMemory, point: Vector2i, radius: int) -> Vector2i:
	var total: int = 0
	var there: int = 0
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = view.row_of(memory.member_id[at])
		if row < 0:
			continue
		var value: int = AiIntel.value_at(view, view.row_type(row), view.row_hp(row))
		total += value
		if AiIntel.distance2(AiIntel.tile_of(view.row_pos(row)), point) <= radius * radius:
			there += value
	return Vector2i(total, there)


## The point on the line from the staging point to `goal`, `tiles` beyond the reach of the armed
## enemy buildings near the goal (within the assembly window of the defence radius); `goal` when the
## line is too short for it.
@warning_ignore("integer_division")
func _hold_point(army: AiArmy, view: PlayerView, memory: AiMemory, goal: Vector2i) -> Vector2i:
	var along: Vector2i = goal - Vector2i(memory.staging_x, memory.staging_y)
	var length: int = FixedMath.isqrt(along.x * along.x + along.y * along.y)
	var window: int = army.defend_radius * army.assembly.window_percent / 100
	var back: int = tiles + AiAssembly._clearance(view, memory, goal, along, length, window)
	if length <= back:
		return goal
	return goal - along * back / length
