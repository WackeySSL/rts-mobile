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
## fights them). Unlike P197, armed buildings never call the siege off: they are its first target.
## `AiArmy` sends the wave one `ATTACK_MOVE` (owner ARMY) to a new target's cell and keeps it while
## the pick stays the same (an `ATTACK` would lock the units on the building while the defenders
## shoot them); Hard's focus fire on units comes first. Reads the seen lists only (`AiIntel`), no
## draws, no Command of its own; every row scanned and every wave unit a building's reach is
## checked against is one of the army's tests (`AiArmy.tests_max`). Off (Easy, the frozen files)
## while `siege_radius_tiles` is 0.
##
## The producer attack (plan row P895c, `siege_producer_attack`): when the pick is a producer and
## no seen enemy combat unit stands within half the defence radius of the front, nothing there can
## shoot the wave, so the lock costs nothing: the wave gets an `ATTACK` on the producer, not the
## attack-move to its cell, and so fires at the barracks or the factory, not at the nearer power
## plant the attack-move would pick. Once an enemy unit comes that near, the same pick is sent
## again as the attack-move. 0 = off (Easy, the frozen files).

## Copied from the level: the radius round the front (milli-tiles) and the share of the wave's value
## the seen enemy units near the front must pass to call the siege off (percent; 0: never).
var radius: int = 0
var units_percent: int = 0
## Copied from the level (P895c): whether a producer pick with no enemy unit near the front is an
## `ATTACK`.
var producer_attack: bool = false
## Over the match, for the suites: siege orders sent, and those that were a producer `ATTACK`.
var sieges: int = 0
var producer_attacks: int = 0
## The last pick's kind: whether it was a producer the wave may lock on (`pick` sets it), and
## whether the order now standing is that lock.
var _lockable: bool = false
var _locked: bool = false


static func create(level: AiDifficultyDef) -> AiSiege:
	var siege: AiSiege = AiSiege.new()
	siege.radius = maxi(level.siege_radius_tiles, 0) * PlayerView.MILLI_PER_TILE
	siege.units_percent = maxi(level.siege_units_percent, 0)
	siege.producer_attack = level.siege_producer_attack > 0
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
		_locked = false
		return false
	var target: int = view.row_id(best)
	if target == memory.siege_target and _locked == _lockable:
		return true
	var members: PackedInt32Array = army._members(memory, true, AiArmy.WAVE)
	var tile: Vector2i = view.row_pos(best) / PlayerView.MILLI_PER_TILE
	var lock: int = target if _lockable else AiMemory.NONE
	if (
		members.is_empty()
		or not army._order(
			view, memory, out, members, tile, AiMemory.Owner.ARMY, AiArmy._at(tile), lock
		)
	):
		return true
	_locked = _lockable
	producer_attacks += 1 if _lockable else 0
	memory.siege_target = target
	memory.squad_goal_x[AiArmy.WAVE] = tile.x
	memory.squad_goal_y[AiArmy.WAVE] = tile.y
	sieges += 1
	return true


## The row of the building `army`'s wave should attack now, -1 for none (see the header). `goal` is
## the wave's goal (tiles), `value` the wave's value now.
@warning_ignore("integer_division")
func pick(army: AiArmy, view: PlayerView, memory: AiMemory, goal: Vector2i, value: int) -> int:
	_lockable = false
	if not on():
		return -1
	var front: int = _front(view, memory, AiArmy._at(goal))
	if front < 0:
		return -1
	var at: Vector2i = view.row_pos(front)
	var foes: Vector2i = Vector2i(0, army.tests)
	if units_percent > 0 or producer_attack:
		foes = AiEnemyScan.value_in(
			view, memory.seen_unit_id, at, army.defend_radius / 2, false, army.tests, army.tests_max
		)
		army.tests = foes.y
	if units_percent > 0 and foes.x * 100 > value * units_percent:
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
	_lockable = producer_attack and armed < 0 and producer >= 0 and foes.x == 0
	return armed if armed >= 0 else producer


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
