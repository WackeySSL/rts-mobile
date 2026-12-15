extends RefCounted
## The close-out facts of one AI player at the match's end (report only; the lead's row after the
## generated sweep 49496470292, where 16 timeouts left the loser with 0-1 units and 1-5 buildings).
## They tell apart why a winning wave did not finish the match:
## - `base` and `base_kind`: the base estimate the wave marches on and where it came from (`search`:
##   AiSearch's unexplored sector, P250c; `sweep`: the P866 re-sweep; `producer`: an enemy
##   producer stands within `NEAR_TILES` of it; `estimate`: anything else, the mirror point mostly);
## - `wave`: the wave squad's state, goal and members, how many members have no flow field (World
##   `field` -1) and how many can reach the base estimate over the terrain of their move class
##   (`reach`, 8-connected without cutting a corner; buildings are not counted as walls);
## - `enemy_seen_ago`: ticks since any enemy type was last seen (-1: never);
## - `search`: AiSearch's picks and sweeps, the sectors given up and the sectors swept this round;
## - `enemy_buildings`: every enemy building left (at most `BUILDINGS_MAX`), with its tile, whether
##   it is a producer, whether its tile is explored and visible for this player, whether a ghost of
##   it is kept, and whether the wave's lead move class reaches it over terrain;
## - `flow_slots_used`: the distinct flow cache slots the rows hold at the end, of `flow_slots`;
## - `army`: the army's refused orders, the siege and focus targets held, the siege's sends and
##   finishes (M1 round);
## - `wave.list` (the M1 round: a known target the wave does not finish): for the first
##   `MEMBERS_MAX` members, the order (`World.Order`), the target's type ("" for none), whether the
##   target is a building whose ring the member's class reaches over terrain, the member's distance
##   to the wave's goal in tiles, and whether the base estimate lies within its weapon's range; and
##   each enemy building's `hp` and `hp_max`;
## - `hold` (the M1b round: the wave's goal is not the base estimate): what holds the goal, the
##   assembly point (`AiAssembly`: point, launch and first-arrival ticks, -1 for none), the plateau
##   staging of `AiArmy._aim` (the mouth staged at, the foot cell, the plateau climbed, the base
##   estimate's plateau and the Headquarters'), the wave members that are idle (order IDLE) and
##   the idle ones with no target;
## - `moves` (added by `watch` and `moves`, read each tick): the tick the base estimate and the
##   wave's goal last changed and how often each changed, -1 for never.
## Reads the World and the controller only; draws nothing, sends nothing. Not a test suite.

const NEAR_TILES: int = 3
const BUILDINGS_MAX: int = 8
const MEMBERS_MAX: int = 16
const NONE: int = -1


static func facts(world: World, controller: AiController, player: int) -> Dictionary:
	var opponent: OpponentAi = controller as OpponentAi
	if opponent == null or opponent.memory == null:
		return {}
	var memory: AiMemory = opponent.memory
	var base: Vector2i = Vector2i(memory.base_x, memory.base_y)
	var lead_class: int = _lead_class(world, memory)
	var reach: PackedByteArray = _reach(world, base, lead_class)
	var data: Dictionary = {
		"base": [base.x, base.y],
		"base_kind": _base_kind(world, memory, player, base),
		"wave": _wave(world, memory, base),
		"enemy_seen_ago": _seen_ago(world, memory),
		"search": _search(opponent, memory),
		"enemy_buildings": _buildings(world, player, reach),
		"flow_slots_used": _slots_used(world),
		"flow_slots": world.flow_cache_size,
		"army": _army(opponent, memory),
		"hold": _hold(world, memory, base),
	}
	return data


## What holds the wave's goal away from the base estimate `base` (see the header).
@warning_ignore("integer_division")
static func _hold(world: World, memory: AiMemory, base: Vector2i) -> Dictionary:
	var idle: int = 0
	var free: int = 0
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = world.index_of(memory.member_id[at])
		if row < 0 or world.order[row] != World.Order.IDLE:
			continue
		idle += 1
		if world.target[row] == 0:
			free += 1
	var foot: Array = []
	var base_plateau: int = NONE
	var home_plateau: int = NONE
	if memory.relief_on():
		var relief: ReliefFacts = memory.relief
		home_plateau = relief.home_plateau
		var cell: int = _cell(world, base)
		if cell >= 0:
			base_plateau = relief.plateau_at(cell)
		if memory.wave_stage >= 0 and memory.wave_stage < relief.mouth_foot.size():
			var at_foot: int = relief.mouth_foot[memory.wave_stage]
			foot = [at_foot % world.map_cols, at_foot / world.map_cols]
	return {
		"assembly": [memory.assembly_x, memory.assembly_y],
		"assembly_tick": memory.assembly_tick,
		"assembly_arrived": memory.assembly_arrived,
		"stage_mouth": memory.wave_stage,
		"stage_foot": foot,
		"climbed": memory.wave_climbed,
		"base_plateau": base_plateau,
		"home_plateau": home_plateau,
		"idle": idle,
		"idle_free": free,
	}


## A per-tick watch of every OpponentAi in `controllers` for `moves` (see the header): the base
## estimate and the wave's goal it saw last, the tick each last changed and their change counts.
## `each_tick` for `SmokeRun.run`; `moves(player index)` reads it back.
class Watch:
	extends RefCounted
	var _memories: Array[AiMemory] = []
	var _last: Array[PackedInt32Array] = []

	func _init(controllers: Array[AiController]) -> void:
		for controller: AiController in controllers:
			var opponent: OpponentAi = controller as OpponentAi
			_memories.append(opponent.memory if opponent != null else null)
			# base x, y, moved tick, moves; goal x, y, moved tick, moves.
			_last.append(PackedInt32Array([NONE, NONE, NONE, 0, NONE, NONE, NONE, 0]))

	func each_tick(world: World) -> void:
		for index: int in _memories.size():
			var memory: AiMemory = _memories[index]
			if memory == null or memory.squad_goal_x.size() <= AiArmy.WAVE:
				continue
			var last: PackedInt32Array = _last[index]
			_note(last, 0, memory.base_x, memory.base_y, world.tick)
			var wave: int = AiArmy.WAVE
			_note(last, 4, memory.squad_goal_x[wave], memory.squad_goal_y[wave], world.tick)
			_last[index] = last

	func moves(index: int) -> Dictionary:
		if index < 0 or index >= _last.size() or _memories[index] == null:
			return {}
		var last: PackedInt32Array = _last[index]
		return {
			"base_moved_tick": last[2],
			"base_moves": last[3],
			"goal_moved_tick": last[6],
			"goal_moves": last[7],
		}

	static func _note(last: PackedInt32Array, at: int, x: int, y: int, tick: int) -> void:
		if last[at] == x and last[at + 1] == y:
			return
		last[at] = x
		last[at + 1] = y
		last[at + 2] = tick
		last[at + 3] += 1


static func _base_kind(world: World, memory: AiMemory, player: int, base: Vector2i) -> String:
	if base.x < 0:
		return "none"
	if memory.search_sector >= 0:
		return "search"
	if memory.sweep_sector >= 0:
		return "sweep"
	for row: int in world.unit_count():
		var owner: int = world.owner[row]
		if owner <= 0 or owner == player or not _producer(world, world.type_index[row]):
			continue
		if _tile_distance(_tile(world, row), base) <= NEAR_TILES:
			return "producer"
	return "estimate"


static func _wave(world: World, memory: AiMemory, base: Vector2i) -> Dictionary:
	var wave: int = AiArmy.WAVE
	if memory.squad_state.size() <= wave:
		return {}
	var members: int = 0
	var no_field: int = 0
	var reached: int = 0
	var reaches: Dictionary[int, PackedByteArray] = {}
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != wave:
			continue
		var row: int = world.index_of(memory.member_id[at])
		if row < 0:
			continue
		members += 1
		if row < world.field.size() and world.field[row] < 0:
			no_field += 1
		var move_class: int = world.type_move_class[world.type_index[row]]
		if not reaches.has(move_class):
			reaches[move_class] = _reach(world, base, move_class)
		var cell: int = _cell(world, _tile(world, row))
		var grid: PackedByteArray = reaches[move_class]
		if cell >= 0 and cell < grid.size() and grid[cell] != 0:
			reached += 1
	var goal: Vector2i = Vector2i(memory.squad_goal_x[wave], memory.squad_goal_y[wave])
	return {
		"list": _members(world, memory, base, goal),
		"state": memory.squad_state[wave],
		"goal": [memory.squad_goal_x[wave], memory.squad_goal_y[wave]],
		"members": members,
		"no_field": no_field,
		"reach": reached,
	}


## The first `MEMBERS_MAX` living wave members, one small record each (see the header).
static func _members(world: World, memory: AiMemory, base: Vector2i, goal: Vector2i) -> Array:
	var found: Array = []
	var reaches: Dictionary[int, PackedByteArray] = {}
	for at: int in memory.member_id.size():
		if found.size() >= MEMBERS_MAX:
			break
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = world.index_of(memory.member_id[at])
		if row < 0:
			continue
		var type: int = world.type_index[row]
		var tile: Vector2i = _tile(world, row)
		var target: int = world.index_of(world.target[row]) if world.target[row] != 0 else NONE
		var target_type: String = ""
		var building: bool = false
		var reached: bool = false
		if target >= 0:
			var kind: int = world.type_index[target]
			target_type = String(world.type_ids[kind])
			building = world.type_foot_w[kind] > 0
			if building:
				var move_class: int = world.type_move_class[type]
				if not reaches.has(move_class):
					reaches[move_class] = _reach(world, tile, move_class)
				reached = _ring_reached(
					world, _tile(world, target), world.type_foot_w[kind], reaches[move_class]
				)
		var weapon: int = world.type_weapon[type] if type < world.type_weapon.size() else NONE
		var reach_milli: int = (
			world.weapon_range[weapon] if weapon >= 0 and weapon < world.weapon_range.size() else 0
		)
		var at_base: Vector2i = base * World.MILLI_PER_TILE + Vector2i(500, 500)
		var dx: int = world.pos_x[row] - at_base.x
		var dy: int = world.pos_y[row] - at_base.y
		(
			found
			. append(
				{
					"order": world.order[row],
					"target": target_type,
					"target_building": building,
					"target_reach": reached,
					"goal_tiles": _tile_distance(tile, goal) if goal.x >= 0 else NONE,
					"base_in_range": base.x >= 0 and dx * dx + dy * dy <= reach_milli * reach_milli,
				}
			)
		)
	return found


## Why a wave may not follow the base estimate (M1 round): the army's orders refused for want of a
## goal key (`starved`), whether the siege holds a target or the focus fire a squad target, and the
## siege's sends and finishes.
static func _army(opponent: OpponentAi, memory: AiMemory) -> Dictionary:
	var army: AiArmy = opponent.army
	if army == null:
		return {}
	var wave: int = AiArmy.WAVE
	return {
		"starved": army.starved,
		"siege_held": memory.siege_target != NONE,
		"focus_held": memory.squad_focus.size() > wave and memory.squad_focus[wave] != NONE,
		"sieges": army.siege.sieges,
		"finishes": army.siege.finishes,
	}


static func _seen_ago(world: World, memory: AiMemory) -> int:
	var last: int = NONE
	for tick: int in memory.seen_last_tick:
		last = maxi(last, tick)
	return world.tick - last if last >= 0 else NONE


static func _search(opponent: OpponentAi, memory: AiMemory) -> Dictionary:
	var skipped: int = 0
	for flag: int in memory.search_skipped:
		skipped += int(flag != 0)
	var swept: int = 0
	for flag: int in memory.search_swept:
		swept += int(flag != 0)
	var search: AiSearch = opponent.intel.search if opponent.intel != null else null
	return {
		"picks": search.picks if search != null else 0,
		"sweeps": search.sweeps if search != null else 0,
		"skipped": skipped,
		"swept": swept,
	}


static func _buildings(world: World, player: int, reach: PackedByteArray) -> Array:
	var found: Array = []
	for row: int in world.unit_count():
		var owner: int = world.owner[row]
		var type: int = world.type_index[row]
		if owner <= 0 or owner == player or world.type_foot_w[type] <= 0 or world.hp[row] <= 0:
			continue
		if found.size() >= BUILDINGS_MAX:
			break
		var tile: Vector2i = _tile(world, row)
		var cell: int = _cell(world, tile)
		(
			found
			. append(
				{
					"type": String(world.type_ids[type]),
					"tile": [tile.x, tile.y],
					"hp": world.hp[row],
					"hp_max": world.type_max_hp[type],
					"producer": _producer(world, type),
					"explored": cell >= 0 and world.fog.is_explored(player, cell),
					"visible": cell >= 0 and world.fog.is_visible(player, cell),
					"remembered": _remembered(world, player, world.unit_id[row]),
					"reach": _ring_reached(world, tile, world.type_foot_w[type], reach),
				}
			)
		)
	return found


## Whether a tile on or next to the footprint whose centre is `tile` is in `reach` (a building's
## own cells are not walkable, so the ring round it is what a unit can stand on).
static func _ring_reached(world: World, tile: Vector2i, foot: int, reach: PackedByteArray) -> bool:
	var half: int = foot / 2 + 1
	for dy: int in range(-half, half + 1):
		for dx: int in range(-half, half + 1):
			var cell: int = _cell(world, tile + Vector2i(dx, dy))
			if cell >= 0 and cell < reach.size() and reach[cell] != 0:
				return true
	return false


static func _remembered(world: World, player: int, id: int) -> bool:
	if player >= world.ghost_count.size():
		return false
	var first: int = player * world.ghost_cap
	for at: int in world.ghost_count[player]:
		if first + at < world.ghost_id.size() and world.ghost_id[first + at] == id:
			return true
	return false


static func _slots_used(world: World) -> int:
	var used: Dictionary[int, bool] = {}
	for slot: int in world.field:
		if slot >= 0:
			used[slot] = true
	return used.size()


## The move class most of the wave has (ties to the lower class); TRACKED with no wave.
static func _lead_class(world: World, memory: AiMemory) -> int:
	var counts: Dictionary[int, int] = {}
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = world.index_of(memory.member_id[at])
		if row >= 0:
			var move_class: int = world.type_move_class[world.type_index[row]]
			counts[move_class] = counts.get(move_class, 0) + 1
	var best: int = World.MoveClass.TRACKED
	var most: int = 0
	for move_class: int in counts:
		if counts[move_class] > most or (counts[move_class] == most and move_class < best):
			best = move_class
			most = counts[move_class]
	return best


## The cells `move_class` reaches from `start` over terrain (1 = reached), 8-connected, a diagonal
## step only past two open sides; empty for no start.
static func _reach(world: World, start: Vector2i, move_class: int) -> PackedByteArray:
	var cols: int = world.map_cols
	var rows: int = world.map_rows
	var grid: PackedByteArray = PackedByteArray()
	var first: int = _cell(world, start)
	if first < 0:
		return grid
	grid.resize(cols * rows)
	var queue: PackedInt32Array = PackedInt32Array([first])
	grid[first] = 1
	var head: int = 0
	while head < queue.size():
		var cell: int = queue[head]
		head += 1
		var x: int = cell % cols
		var y: int = cell / cols
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var nx: int = x + dx
				var ny: int = y + dy
				if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
					continue
				var next: int = ny * cols + nx
				if grid[next] != 0 or not world.is_passable(next, move_class):
					continue
				if dx != 0 and dy != 0:
					var side_a: bool = world.is_passable(y * cols + nx, move_class)
					var side_b: bool = world.is_passable(ny * cols + x, move_class)
					if not side_a or not side_b:
						continue
				grid[next] = 1
				queue.append(next)
	return grid


static func _producer(world: World, type: int) -> bool:
	var tab: int = world.type_produces[type] if type < world.type_produces.size() else -1
	return tab >= 0 and tab < World.TABS


static func _tile(world: World, row: int) -> Vector2i:
	return Vector2i(world.pos_x[row], world.pos_y[row]) / World.MILLI_PER_TILE


static func _cell(world: World, tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= world.map_cols or tile.y >= world.map_rows:
		return NONE
	return tile.y * world.map_cols + tile.x


static func _tile_distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
