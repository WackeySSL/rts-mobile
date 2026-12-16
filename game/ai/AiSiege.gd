class_name AiSiege
extends RefCounted
## The wave's siege (review row AI2b): a wave at a defended base attacks the buildings that hold it
## off instead of walking its attack-move past them. Once the wave's front (its unit nearest the
## goal) stands within `siege_radius_tiles` of a seen enemy building, the target is, in turn:
## - a seen, finished, armed enemy building that can hit the ground and whose weapon range covers a
##   unit of the wave, the one with the fewest hp first (the soonest silenced), the lower id on a
##   tie;
## - else a seen, finished enemy producer within the radius of the front, the nearest first (the
##   lower id on a tie);
## - else none, and the wave's attack-move goes on.
## Units first: while the seen enemy combat units within half the defence radius of the front are
## worth more than `siege_units_percent` of the wave, there is no building target (the attack-move
## fights them), unless the wave's own value within the radius of the front reaches `value_min`
## (row 206: a massed front may turn on the buildings). Unlike P197, armed buildings never call the
## siege off: they are its first target.
## `AiArmy` sends the wave one `ATTACK_MOVE` (owner ARMY) to a new target's cell and keeps it while
## the pick stays the same (an `ATTACK` would lock the units on the building while the defenders
## shoot them); Hard's focus fire on units comes first. Reads the seen lists only (`AiIntel`), no
## draws, no Command of its own; every row scanned and every wave unit a building's reach is
## checked against is one of the army's tests (`AiArmy.tests_max`). Off (Easy, the frozen files)
## while `siege_radius_tiles` is 0.

##
## The close-out finish (the lead's row after the generated sweep, M1: in 6 timeouts the wave stood
## round a visible producer with only 6-10 of its units in range while the owner mended it):
## with `finish_ticks` above 0, while the target is kept and no seen enemy unit is within half the
## defence radius of the front, a check at most once each `finish_ticks`: the stuck members (M1d:
## no target, and moved less than the def's `stall_progress_tiles` since the previous check; a
## member that shoots or walks on, say to the next building, is never pulled away) out of their
## weapon's range of the target get the siege's `ATTACK_MOVE` to its cell again. The first check
## after a send only takes the snapshot (one Command per send, never per think; the group shares
## the cell's flow key, one per move class). The member order is the memory's list order. And an
## armed building whose ring the Headquarters' ground does not reach (`ReliefFacts.ground`; any
## cell on a flat map) is no target.

## Copied from the level: the radius round the front (milli-tiles) and the share of the wave's value
## the seen enemy units near the front must pass to call the siege off (percent; 0: never).
var radius: int = 0
var units_percent: int = 0
## Copied from the level (row 206): the own value within the radius of the front that overrides the
## units-first rule (0: never).
var value_min: int = 0
## Copied from the level (M1): the ticks between two finishes of one target (0: off).
var finish_ticks: int = 0
## Over the match, for the suites: finish orders sent.
var finishes: int = 0
## Over the match, for the suites: siege orders sent.
var sieges: int = 0
## Copied from the def (M1d): the least a member must move between two finish checks, in
## milli-tiles, not to count as stuck (`stall_progress_tiles`, the stall answer's own).
var progress: int = 0
## Scratch kept between runs: the ids of the members a finish sends (no allocation per think).
var _late: PackedInt32Array
## Scratch kept between runs (M1d): the last finish check's snapshot of every wave member, its ids
## ascending (looked up by bsearch, so a death elsewhere in the member list shifts nothing) and
## positions, and its tick (NONE: none since the last send); the snapshot being built; and the id
## the last check's comparisons stopped after, where the next one starts (the tests budget may cut
## a check short, and the cut must not fall on the same members each time).
var _snap_id: PackedInt32Array
var _snap_x: PackedInt32Array
var _snap_y: PackedInt32Array
var _snap_tick: int = AiMemory.NONE
var _new_id: PackedInt32Array
var _new_x: PackedInt32Array
var _new_y: PackedInt32Array
var _cursor: int = AiMemory.NONE
## Scratch (lens 2): the seen enemy value near the front `pick` scanned this think, and that tick
## (NONE: no scan), so the finish in the same think reads it instead of scanning again.
var _foes: int = 0
var _foes_tick: int = AiMemory.NONE


static func create(level: AiDifficultyDef, def: OpponentDef) -> AiSiege:
	var siege: AiSiege = AiSiege.new()
	siege.progress = maxi(def.stall_progress_tiles, 0) * PlayerView.MILLI_PER_TILE
	siege.radius = maxi(level.siege_radius_tiles, 0) * PlayerView.MILLI_PER_TILE
	siege.units_percent = maxi(level.siege_units_percent, 0)
	siege.value_min = maxi(level.siege_value_min, 0)
	siege.finish_ticks = maxi(level.siege_finish_ticks, 0)
	return siege


func on() -> bool:
	return radius > 0


## The siege of `army`'s wave toward `goal` (tiles): one `ATTACK_MOVE` of the wave to the cell of
## the building `pick` names, when the pick is new; the cell becomes the wave's goal (the army key).
## An attack-move, not an `ATTACK`: a locked unit ignores the enemies that shoot it (`Targeting`),
## while an attack-moving one still answers them and takes the building when it is the best target
## in reach. True while a building is picked (sent, kept or refused: the attack-move to the base
## waits), false when none is, which forgets the old target.
func run(
	army: AiArmy, view: PlayerView, memory: AiMemory, out: Array[Command], goal: Vector2i
) -> bool:
	var best: int = pick(army, view, memory, goal, army.wave_value())
	if best < 0:
		memory.siege_target = AiMemory.NONE
		return false
	var target: int = view.row_id(best)
	if target == memory.siege_target:
		_finish(army, view, memory, out, best, goal)
		return true
	var members: PackedInt32Array = army._members(memory, true, AiArmy.WAVE)
	var tile: Vector2i = view.row_pos(best) / PlayerView.MILLI_PER_TILE
	if (
		members.is_empty()
		or not army._order(view, memory, out, members, tile, AiMemory.Owner.ARMY, AiArmy._at(tile))
	):
		return true
	memory.siege_target = target
	memory.siege_finish_tick = view.tick  # The first send counts as a finish: the next waits.
	_snap_tick = AiMemory.NONE
	memory.squad_goal_x[AiArmy.WAVE] = tile.x
	memory.squad_goal_y[AiArmy.WAVE] = tile.y
	sieges += 1
	return true


## The close-out finish of the kept target at `row` (see the header): a check at most once each
## `finish_ticks` (since the last send or check), while no seen enemy unit is near the front. The
## members that are stuck (M1d: no target, and moved less than `progress` since the previous check)
## and out of their weapon's range of the target get one `ATTACK_MOVE` to its cell. A member that
## shoots or walks on is never pulled away. The first check after a send only takes the snapshot.
## Each member checked is one of the army's tests.
@warning_ignore("integer_division")
func _finish(
	army: AiArmy, view: PlayerView, memory: AiMemory, out: Array[Command], row: int, goal: Vector2i
) -> void:
	var last: int = maxi(memory.siege_finish_tick, _snap_tick)
	if finish_ticks <= 0 or (last != AiMemory.NONE and view.tick - last < finish_ticks):
		return
	var front: int = _front(view, memory, AiArmy._at(goal))
	if front < 0:
		return
	if _foes_tick != view.tick:  # `pick` scanned the same front this think when the share is on.
		var foes: Vector2i = AiEnemyScan.value_in(
			view,
			memory.seen_unit_id,
			view.row_pos(front),
			army.defend_radius / 2,
			false,
			army.tests,
			army.tests_max
		)
		army.tests = foes.y
		_foes = foes.x
		_foes_tick = view.tick
	if _foes > 0:
		return  # Enemy units near: the attack-move fights them first.
	var at: Vector2i = view.row_pos(row)
	var late: PackedInt32Array = _late
	late.clear()
	var compare: bool = _snap_tick != AiMemory.NONE
	_new_id.clear()
	_new_x.clear()
	_new_y.clear()
	for index: int in memory.member_id.size():
		var unit: int = view.row_of(memory.member_id[index])
		if memory.member_squad[index] == AiArmy.WAVE and unit >= 0:
			var pos: Vector2i = view.row_pos(unit)
			_new_id.append(memory.member_id[index])  # Ascending, as the member list is.
			_new_x.append(pos.x)
			_new_y.append(pos.y)
	var count: int = _new_id.size()
	var first: int = _new_id.bsearch(_cursor + 1) if _cursor != AiMemory.NONE else 0
	for step: int in count if compare else 0:
		if army.tests >= army.tests_max:
			break
		army.tests += 1
		var at_new: int = (first + step) % count
		var id: int = _new_id[at_new]
		_cursor = id
		var old: int = _snap_id.bsearch(id)
		if old >= _snap_id.size() or _snap_id[old] != id:
			continue  # Joined since the last check: no window to judge.
		var unit: int = view.row_of(id)
		var pos: Vector2i = Vector2i(_new_x[at_new], _new_y[at_new])
		var moved: Vector2i = pos - Vector2i(_snap_x[old], _snap_y[old])
		if moved.length_squared() >= progress * progress or view.row_target(unit) != 0:
			continue  # Walking on or shooting: busy, never pulled away.
		var type: int = view.row_type(unit)
		var reach: int = view.type_range[type] if type < view.type_range.size() else 0
		var gap: Vector2i = pos - at
		if gap.x * gap.x + gap.y * gap.y > reach * reach:
			late.append(id)
	var swap: PackedInt32Array = _snap_id
	_snap_id = _new_id
	_new_id = swap
	swap = _snap_x
	_snap_x = _new_x
	_new_x = swap
	swap = _snap_y
	_snap_y = _new_y
	_new_y = swap
	_snap_tick = view.tick
	if late.is_empty():
		return
	var tile: Vector2i = at / PlayerView.MILLI_PER_TILE
	if army._order(view, memory, out, late, tile, AiMemory.Owner.ARMY, AiArmy._at(tile)):
		memory.siege_finish_tick = view.tick
		_snap_tick = AiMemory.NONE  # The next check only takes the snapshot.
		finishes += 1


## The row of the building `army`'s wave should attack now, -1 for none (see the header). `goal` is
## the wave's goal (tiles), `value` the wave's value now.
@warning_ignore("integer_division")
func pick(army: AiArmy, view: PlayerView, memory: AiMemory, goal: Vector2i, value: int) -> int:
	if not on():
		return -1
	var front: int = _front(view, memory, AiArmy._at(goal))
	if front < 0:
		return -1
	var at: Vector2i = view.row_pos(front)
	if units_percent > 0:
		var foes: Vector2i = AiEnemyScan.value_in(
			view, memory.seen_unit_id, at, army.defend_radius / 2, false, army.tests, army.tests_max
		)
		army.tests = foes.y
		_foes = foes.x
		_foes_tick = view.tick
		if foes.x * 100 > value * units_percent and not _massed(army, view, memory, at):
			return -1
	var armed: int = -1
	var producer: int = -1
	var nearest: int = 0
	for id: int in memory.seen_site_id:
		if army.tests >= army.tests_max:
			break
		var row: int = view.row_of(id)
		if row < 0 or view.row_build_left(row) > 0:
			continue
		var gap: Vector2i = view.row_pos(row) - at
		if absi(gap.x) > radius or absi(gap.y) > radius:
			continue
		army.tests += 1
		var squared: int = gap.x * gap.x + gap.y * gap.y
		if squared > radius * radius:
			continue
		var type: int = view.row_type(row)
		if AiEnemyScan.armed(view, row):
			if finish_ticks > 0 and not _ring_reached(memory, view, row):
				# M1: a gun the wave cannot walk to holds it forever. A producer is not skipped: it
				# must fall to end the match, and the search and the climb bring the wave to it.
				continue
			# An anti-air gun cannot hurt the wave: no target (it is no producer either).
			if (
				AiEnemyScan.hit_mask(view, type) & PlayerView.Layer.GROUND != 0
				and _covers(army, view, memory, row)
				and _weaker(view, row, armed)
			):
				armed = row
		elif AiIntel.is_producer(view, type) and _nearer(view, row, squared, producer, nearest):
			producer = row
			nearest = squared
	return armed if armed >= 0 else producer


## Whether the wave's value within the radius of the front at `at` reaches `value_min` (row 206;
## false while it is 0). Each member checked is one of the army's tests; the cap ends it short.
func _massed(army: AiArmy, view: PlayerView, memory: AiMemory, at: Vector2i) -> bool:
	if value_min <= 0:
		return false
	var near: int = 0
	for index: int in memory.member_id.size():
		if memory.member_squad[index] != AiArmy.WAVE:
			continue
		var row: int = view.row_of(memory.member_id[index])
		if row < 0:
			continue
		if army.tests >= army.tests_max:
			return false
		army.tests += 1
		var gap: Vector2i = view.row_pos(row) - at
		if gap.x * gap.x + gap.y * gap.y <= radius * radius:
			near += AiIntel.value_at(view, view.row_type(row), view.row_hp(row))
			if near >= value_min:
				return true
	return false


## The row of the wave's unit nearest `centre` (milli-tiles), -1 for none: a walk over the memory's
## member list.
static func _front(view: PlayerView, memory: AiMemory, centre: Vector2i) -> int:
	var found: int = -1
	var least: int = 0
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = view.row_of(memory.member_id[at])
		if row < 0:
			continue
		var gap: Vector2i = view.row_pos(row) - centre
		var squared: int = gap.x * gap.x + gap.y * gap.y
		if found < 0 or squared < least:
			found = row
			least = squared
	return found


## Whether the weapon range of the armed building at `row` covers a unit of the wave. Each unit
## checked is one of the army's tests; the cap ends the check uncovered.
static func _covers(army: AiArmy, view: PlayerView, memory: AiMemory, row: int) -> bool:
	var type: int = view.row_type(row)
	var reach: int = view.type_range[type] if type < view.type_range.size() else 0
	var pos: Vector2i = view.row_pos(row)
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var unit: int = view.row_of(memory.member_id[at])
		if unit < 0:
			continue
		if army.tests >= army.tests_max:
			return false
		army.tests += 1
		var gap: Vector2i = view.row_pos(unit) - pos
		if gap.x * gap.x + gap.y * gap.y <= reach * reach:
			return true
	return false


## Whether the producer at `row`, `squared` from the front, beats the pick `best` (-1: none) at
## `least`: nearer, the lower id on a tie.
static func _nearer(view: PlayerView, row: int, squared: int, best: int, least: int) -> bool:
	if best < 0 or squared != least:
		return best < 0 or squared < least
	return view.row_id(row) < view.row_id(best)


## Whether the building at `row` beats the pick `best` (-1: none): fewer hp, the lower id on a tie.
static func _weaker(view: PlayerView, row: int, best: int) -> bool:
	if best < 0:
		return true
	if view.row_hp(row) != view.row_hp(best):
		return view.row_hp(row) < view.row_hp(best)
	return view.row_id(row) < view.row_id(best)


## Whether the Headquarters' ground (`ReliefFacts.ground`) reaches a cell beside the footprint of
## the building at `row` (true on a flat map or with no facts).
@warning_ignore("integer_division")
static func _ring_reached(memory: AiMemory, view: PlayerView, row: int) -> bool:
	var relief: ReliefFacts = memory.relief
	if relief == null or not relief.active or relief.ground.is_empty():
		return true
	var type: int = view.row_type(row)
	var width: int = view.type_foot_w[type] if type < view.type_foot_w.size() else 1
	var height: int = view.type_foot_h[type] if type < view.type_foot_h.size() else 1
	var centre: Vector2i = view.row_pos(row)
	var origin: Vector2i = Vector2i(
		(centre.x - width * PlayerView.MILLI_PER_TILE / 2) / PlayerView.MILLI_PER_TILE,
		(centre.y - height * PlayerView.MILLI_PER_TILE / 2) / PlayerView.MILLI_PER_TILE
	)
	for line: int in range(origin.y - 1, origin.y + height + 1):
		for col: int in range(origin.x - 1, origin.x + width + 1):
			if col < 0 or line < 0 or col >= relief.cols or line >= relief.rows:
				continue
			var cell: int = line * relief.cols + col
			if cell < relief.ground.size() and relief.ground[cell] >= 0:
				return true
	return false
