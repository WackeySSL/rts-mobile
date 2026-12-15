class_name AiAssembly
extends RefCounted
## The wave's assembly (review row AI2a): a wave does not trickle into a defended base. At the
## launch it is sent to an assembly point on the line from the staging point to its goal, out of the
## reach of the enemy defences there. The armed enemy buildings that can hit the ground within
## `assembly_window_percent` of the defence radius of the goal (seen now or remembered) are measured
## along that line: for each, the point must stand farther back from the goal than the building's
## place along the line plus the half chord of its weapon range at its distance off the line, so it
## is out of the building's reach whichever side of the line the building stands (a building behind
## the goal asks for little, one in front of it for more). The point stands `assembly_tiles` beyond
## the most of these. Once `assembly_percent` of the wave's value (cost scaled by hp) stands within
## `assembly_reach_tiles` of the point, `assembly_ticks` after its first unit came that close, or
## once every unit of the wave has stopped (all there that can get there: a wave cut off on the way
## is then left to the stall answer, `AiStall`, which does not run while the wave assembles), the
## whole wave goes on to the goal with one `ATTACK_MOVE`. Both legs are `ATTACK_MOVE`s of owner
## ARMY, one goal cell at a time like every wave order, so the wave fights on the way as before.
##
## No assembly for the all-in (which also ends one), for a goal the plateau climb stages at
## (`AiArmy._aim` gathers the wave there already), or for a goal no farther from the staging point
## than the point would be plus the reach (the defences stand on the way out of the base: no point
## on the line is out of their reach). Faction-neutral, no draws, no Command of its own: `AiArmy`
## sends the orders and the memory keeps the point and its ticks (`AiMemory.assembly_x/y`,
## `assembly_tick`, `assembly_arrived`). Off (the frozen files) while `assembly_tiles` is 0.

## Copied from the level: the distance of the point from the goal beyond the defences' reach, the
## reach that counts a unit as there (tiles), the share of the wave's value that releases it
## (percent) and the ticks after which it goes on anyway (0: no timeout).
var assembly_tiles: int = 0
var reach_tiles: int = 0
var release_percent: int = 0
var timeout_ticks: int = 0
## The window round the goal in which armed enemy buildings push the point back, in percent of the
## defence radius (0: none counted).
var window_percent: int = 0
## Over the match, for the suites: waves sent to an assembly point, and waves released from one.
var assembled: int = 0
var released: int = 0


static func create(level: AiDifficultyDef) -> AiAssembly:
	var assembly: AiAssembly = AiAssembly.new()
	assembly.assembly_tiles = maxi(level.assembly_tiles, 0)
	assembly.reach_tiles = maxi(level.assembly_reach_tiles, 0)
	assembly.release_percent = clampi(level.assembly_percent, 0, 100)
	assembly.timeout_ticks = maxi(level.assembly_ticks, 0)
	assembly.window_percent = maxi(level.assembly_window_percent, 0)
	return assembly


## The launch's first leg toward `goal` (tiles) for a wave whose defence radius is `radius`
## (milli-tiles): the assembly point, else `goal`. It writes nothing: `fix` records it once the
## order is sent.
@warning_ignore("integer_division")
func first_leg(view: PlayerView, memory: AiMemory, goal: Vector2i, radius: int) -> Vector2i:
	if assembly_tiles <= 0 or memory.wave_stage != AiMemory.NONE:
		return goal
	var from: Vector2i = Vector2i(memory.staging_x, memory.staging_y)
	var along: Vector2i = goal - from
	var length: int = FixedMath.isqrt(along.x * along.x + along.y * along.y)
	if length <= 0:
		return goal
	var window: int = radius * window_percent / 100
	var back: int = assembly_tiles + _clearance(view, memory, goal, along, length, window)
	if length <= back + reach_tiles:
		return goal
	return goal - along * back / length


## Records the assembly of a wave launched with `first` as its first leg toward `goal`: the point
## and the launch tick when `first` is an assembly point; else none.
func fix(view: PlayerView, memory: AiMemory, first: Vector2i, goal: Vector2i) -> void:
	clear(memory)
	if first == goal:
		return
	memory.assembly_x = first.x
	memory.assembly_y = first.y
	memory.assembly_tick = view.tick
	assembled += 1


## The goal the wave in the field heads for now, for `target` (tiles): the assembly point while
## the wave assembles; `target` once `release_percent` of its value stands within the reach of the
## point, `timeout_ticks` have passed since its first unit came that close, or the wave has
## `stopped` (every unit idle), and the assembly is over.
func leg(view: PlayerView, memory: AiMemory, target: Vector2i, stopped: bool) -> Vector2i:
	if memory.assembly_tick == AiMemory.NONE:
		return target
	var point: Vector2i = Vector2i(memory.assembly_x, memory.assembly_y)
	var gathered: bool = _gathered(view, memory, point)
	var arrived: int = memory.assembly_arrived
	var timed_out: bool = (
		timeout_ticks > 0 and arrived != AiMemory.NONE and view.tick - arrived >= timeout_ticks
	)
	if not timed_out and not stopped and not gathered:
		return point
	clear(memory)
	released += 1
	return target


## Whether the wave staged at the plateau foot `point` (tiles, `AiArmy._aim`), `units` of them
## and `idle` of those without an order, climbs now: every unit idle (ADR 0055 amendment R7), or,
## while the assembly is on, its own release rule and numbers at the foot (no new ones; the lead's
## row after the M1b probe, where one stuck mover or one shooter held a whole wave at the foot to
## the timeout): `release_percent` of its value within `reach_tiles` of the foot, or `timeout_ticks`
## since its first unit came that close (`AiMemory.stage_arrived`). With the assembly off
## (`assembly_tiles` 0, the frozen files) only every unit idle climbs.
func climbs(view: PlayerView, memory: AiMemory, point: Vector2i, units: int, idle: int) -> bool:
	if units <= 0:
		return false
	if idle >= units:
		return true
	if assembly_tiles <= 0:
		return false
	var share: Vector2i = _share(view, memory, point)
	if share.x > 0 and memory.stage_arrived == AiMemory.NONE:
		memory.stage_arrived = view.tick
	var arrived: int = memory.stage_arrived
	if timeout_ticks > 0 and arrived != AiMemory.NONE and view.tick - arrived >= timeout_ticks:
		return true
	# Someone at the foot (lens 1, A3): with `release_percent` 0 a wave anywhere would climb at once.
	return share.x > 0 and share.x * 100 >= share.y * release_percent


## No assembly (a launch, a release, a wave that ended, the all-in).
static func clear(memory: AiMemory) -> void:
	memory.assembly_x = AiMemory.NONE
	memory.assembly_y = AiMemory.NONE
	memory.assembly_tick = AiMemory.NONE
	memory.assembly_arrived = AiMemory.NONE


## Whether `release_percent` of the wave's value stands within the reach of `point` (a walk over
## the memory's member list, no pass over the view's rows); the first think a unit is that close
## records the tick (`AiMemory.assembly_arrived`).
func _gathered(view: PlayerView, memory: AiMemory, point: Vector2i) -> bool:
	var share: Vector2i = _share(view, memory, point)
	if share.x > 0 and memory.assembly_arrived == AiMemory.NONE:
		memory.assembly_arrived = view.tick
	return share.y > 0 and share.x * 100 >= share.y * release_percent


## The wave's value within the reach of `point` (x) and its whole value (y).
func _share(view: PlayerView, memory: AiMemory, point: Vector2i) -> Vector2i:
	var total: int = 0
	var there: int = 0
	var reach: int = reach_tiles * reach_tiles
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = view.row_of(memory.member_id[at])
		if row < 0:
			continue
		var value: int = AiIntel.value_at(view, view.row_type(row), view.row_hp(row))
		total += value
		if AiIntel.distance2(AiIntel.tile_of(view.row_pos(row)), point) <= reach:
			there += value
	return Vector2i(there, total)


## The clearance the assembly point needs back from `goal` (tiles) on the line `along` (from the
## staging point to the goal, `length` tiles long), in whole tiles rounded up: over the armed enemy
## buildings whose weapon can hit the ground (P250) within `window` (milli-tiles) of the goal's
## centre, seen now or remembered (a last-seen record the fog allows, `AiIntel.remembered`), the
## most of `_need`; 0 for none.
@warning_ignore("integer_division")
static func _clearance(
	view: PlayerView, memory: AiMemory, goal: Vector2i, along: Vector2i, length: int, window: int
) -> int:
	if window <= 0 or length <= 0:
		return 0
	var centre: Vector2i = AiArmy._at(goal)
	# The line in milli-tiles, so the projections round once.
	var line: Vector2i = along * PlayerView.MILLI_PER_TILE
	var size: int = FixedMath.isqrt(line.x * line.x + line.y * line.y)
	var most: int = 0
	for id: int in memory.seen_site_id:
		var row: int = view.row_of(id)
		if row >= 0 and AiEnemyScan.armed(view, row) and _hits_ground(view, view.row_type(row)):
			most = maxi(
				most, _need(view, centre, view.row_pos(row), view.row_type(row), line, size, window)
			)
	for record: int in view.ghost_count:
		if not AiIntel.remembered(view, record):
			continue
		var type: int = view.ghost_type[record]
		if type < 0 or type >= view.type_weapon.size() or not _hits_ground(view, type):
			continue
		most = maxi(most, _need(view, centre, view.ghost_pos(record), type, line, size, window))
	var per: int = PlayerView.MILLI_PER_TILE
	return (most + per - 1) / per


## Whether the weapon of `type` can hit the ground (an anti-air gun cannot).
static func _hits_ground(view: PlayerView, type: int) -> bool:
	return AiEnemyScan.hit_mask(view, type) & PlayerView.Layer.GROUND != 0


## How far back from `centre` along the line (milli-tiles) a point must stand to be out of the reach
## of an armed building of `type` at `at`: with `t` its place along the line toward the staging
## point and `d` its distance off the line, `t` plus the half chord isqrt(range^2 - d^2), or 0 when
## its range does not reach the line or it stands farther than `window` from the centre.
@warning_ignore("integer_division")
static func _need(
	view: PlayerView,
	centre: Vector2i,
	at: Vector2i,
	type: int,
	line: Vector2i,
	size: int,
	window: int
) -> int:
	var gap: Vector2i = at - centre
	if absi(gap.x) > window or absi(gap.y) > window:
		return 0
	if gap.x * gap.x + gap.y * gap.y > window * window:
		return 0
	var reach: int = view.type_range[type] if type >= 0 and type < view.type_range.size() else 0
	# `line` points from the staging point to the goal (milli-tiles, `size` long): back toward the
	# staging point is -line.
	var t: int = -(gap.x * line.x + gap.y * line.y) / size
	var d: int = absi(gap.x * line.y - gap.y * line.x) / size
	if d >= reach:
		return 0
	return maxi(t + FixedMath.isqrt(reach * reach - d * d) + 1, 0)
