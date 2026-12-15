extends RefCounted
## The standoff facts of each AI player (report only; row 206 "Dødvande": after the close-out the
## standoffs, both sides alive and no base taken, are the largest timeout class on generated maps).
## A per-tick watch (`each_tick` for `SmokeRun.run`), sampled every `SAMPLE_TICKS`, kept over the
## last `WINDOW_TICKS` of the match; `facts(player index)` reads it back at the end:
## - `army`, `army_units`, `credits`: the player's armed-unit value (cost scaled by hp, buildings
##   and unarmed units left out), its count and its credits at each sample of the window, oldest
##   first;
## - `low_power`, `at_cap`, `queues_idle`, `queues_blocked`, `queues_building`: in how many samples
##   of the window the player was on low power (power used above power made), had as many units as
##   the unit cap, had every unit tab (infantry, vehicles, flight) empty, had a unit head done but
##   not spawned (waiting at 100 %: no exit, a pocket), and had at least one unit head building;
## - `wave_samples`, `front_still`: in how many samples of the window a wave was in the field, and
##   in how many of those its centre moved less than `STILL_TILES` since the previous sample;
## - `waves`: the last `WAVES_MAX` waves, each with its launch tick and value, its end tick and kind
##   ("disband", "retreat", or "field" while still out at the match's end), its centre at the last
##   sample before the end (tiles), the distance from there to the nearest enemy building (tiles)
##   and the enemy armed buildings within `DEFENCE_TILES` of it;
## - `spawn_refused`: the World's refused spawns over the match (all players).
## Reads the World and the controllers only; draws nothing, sends nothing. Not a test suite.

const SAMPLE_TICKS: int = 150
const WINDOW_TICKS: int = 3000
const STILL_TILES: int = 2
const DEFENCE_TILES: int = 8
const WAVES_MAX: int = 8
const NONE: int = -1
const UNIT_TABS: Array[int] = [World.Tab.INFANTRY, World.Tab.VEHICLES, World.Tab.FLIGHT]

var _memories: Array[AiMemory] = []
var _players: PackedInt32Array = PackedInt32Array()
## Per player index: the samples of the window, oldest first (each an Array of ints, see `_sample`).
var _samples: Array[Array] = []
## Per player index: the waves seen (Dictionaries), and the state of the one in the field.
var _waves: Array[Array] = []
var _wave_count: PackedInt32Array = PackedInt32Array()
var _in_field: PackedByteArray = PackedByteArray()
var _centre: Array[Vector2i] = []


func _init(controllers: Array[AiController], players: PackedInt32Array) -> void:
	for index: int in controllers.size():
		var opponent: OpponentAi = controllers[index] as OpponentAi
		_memories.append(opponent.memory if opponent != null else null)
		_samples.append([])
		_waves.append([])
		_centre.append(Vector2i(NONE, NONE))
	_players = players
	_wave_count.resize(controllers.size())
	_wave_count.fill(0)
	_in_field.resize(controllers.size())
	_in_field.fill(0)


func each_tick(world: World) -> void:
	for index: int in _memories.size():
		var memory: AiMemory = _memories[index]
		if memory == null or memory.squad_role.size() <= AiArmy.WAVE:
			continue
		_wave_events(world, index, memory)
		if world.tick % SAMPLE_TICKS == 0:
			_sample(world, index, memory)


## The facts of the player at `index` (see the header), {} for one that is not an OpponentAi.
func facts(world: World, index: int) -> Dictionary:
	if index < 0 or index >= _memories.size() or _memories[index] == null:
		return {}
	var samples: Array = _samples[index]
	var army: Array[int] = []
	var units: Array[int] = []
	var credits: Array[int] = []
	var counts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
	var previous: Array = []
	for sample: Array in samples:
		army.append(sample[0])
		units.append(sample[1])
		credits.append(sample[2])
		for flag: int in 5:
			counts[flag] += sample[3 + flag]
		if sample[8] == 1:
			counts[5] += 1
			if not previous.is_empty() and previous[8] == 1:
				var moved: Vector2i = (
					Vector2i(sample[9], sample[10]) - Vector2i(previous[9], previous[10])
				)
				if maxi(absi(moved.x), absi(moved.y)) < STILL_TILES:
					counts[6] += 1
		previous = sample
	var waves: Array = _waves[index].duplicate(true)
	if _in_field[index] == 1 and not waves.is_empty():
		waves[-1]["end"] = "field"
		_place(world, index, waves[-1], _centre[index])
	return {
		"army": army,
		"army_units": units,
		"credits": credits,
		"low_power": counts[0],
		"at_cap": counts[1],
		"queues_idle": counts[2],
		"queues_blocked": counts[3],
		"queues_building": counts[4],
		"wave_samples": counts[5],
		"front_still": counts[6],
		"waves": waves.slice(maxi(waves.size() - WAVES_MAX, 0)),
		"spawn_refused": world.spawn_refused,
	}


## A launch (the memory's wave count rose) opens a wave; a wave squad that loses its role (a
## disband) or turns to RETREAT closes it, at the last sampled centre.
func _wave_events(world: World, index: int, memory: AiMemory) -> void:
	var wave: int = AiArmy.WAVE
	if memory.wave_count > _wave_count[index]:
		_wave_count[index] = memory.wave_count
		_in_field[index] = 1
		_centre[index] = Vector2i(NONE, NONE)
		(
			_waves[index]
			. append(
				{
					"launch": world.tick,
					"value": memory.squad_launch_value[wave],
					"end_tick": NONE,
					"end": "",
				}
			)
		)
		return
	if _in_field[index] == 0 or _waves[index].is_empty():
		return
	var kind: String = ""
	if memory.squad_role[wave] == AiMemory.NONE:
		kind = "disband"
	elif memory.squad_state[wave] == AiMemory.SquadState.RETREAT:
		kind = "retreat"
	if kind.is_empty():
		return
	_in_field[index] = 0
	var last: Dictionary = _waves[index][-1]
	last["end_tick"] = world.tick
	last["end"] = kind
	_place(world, index, last, _centre[index])


## Writes the wave's centre (tiles), the nearest enemy building's distance and the enemy armed
## buildings within `DEFENCE_TILES` of the centre into `wave`.
func _place(world: World, index: int, wave: Dictionary, centre: Vector2i) -> void:
	wave["centre"] = [centre.x, centre.y]
	var nearest: int = NONE
	var guns: int = 0
	if centre.x >= 0:
		for row: int in world.unit_count():
			var owner: int = world.owner[row]
			var type: int = world.type_index[row]
			if owner <= 0 or owner == _players[index] or world.type_foot_w[type] <= 0:
				continue
			var tile: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row]) / 1000
			var gap: int = maxi(absi(tile.x - centre.x), absi(tile.y - centre.y))
			nearest = gap if nearest == NONE else mini(nearest, gap)
			if gap <= DEFENCE_TILES and world.type_weapon[type] >= 0:
				guns += 1
	wave["enemy_building_tiles"] = nearest
	wave["guns_near"] = guns


## One sample: [army value, armed units, credits, low power, at cap, unit tabs idle, a unit head
## blocked, a unit head building, wave in the field, wave centre x, y (tiles)]; the window keeps
## the last WINDOW_TICKS / SAMPLE_TICKS of them.
@warning_ignore("integer_division")
func _sample(world: World, index: int, memory: AiMemory) -> void:
	var player: int = _players[index]
	var value: int = 0
	var armed: int = 0
	var units: int = 0
	for row: int in world.unit_count():
		if world.owner[row] != player:
			continue
		var type: int = world.type_index[row]
		if world.type_foot_w[type] > 0:
			continue
		units += 1
		if world.type_weapon[type] < 0:
			continue
		armed += 1
		var max_hp: int = world.type_max_hp[type]
		value += (
			world.type_cost[type] * clampi(world.hp[row], 0, max_hp) / max_hp
			if max_hp > 0
			else world.type_cost[type]
		)
	var low: int = (
		1
		if player < world.power_used.size() and world.power_used[player] > world.power_made[player]
		else 0
	)
	var at_cap: int = 1 if world.unit_cap > 0 and units >= world.unit_cap else 0
	var idle: int = 1
	var blocked: int = 0
	var building: int = 0
	for tab: int in UNIT_TABS:
		var queue: int = player * World.TABS + tab
		if queue >= world.queue_count.size() or world.queue_count[queue] <= 0:
			continue
		idle = 0
		var head: int = world.queue_type[queue * world.queue_slots]
		var goal: int = (
			world.type_build_ticks[head] * Production.PROGRESS_PER_TICK if head >= 0 else 0
		)
		if goal > 0 and world.queue_progress[queue] >= goal:
			blocked = 1
		else:
			building = 1
	var centre: Vector2i = _wave_centre(world, memory)
	_centre[index] = centre if centre.x >= 0 else _centre[index]
	var field: int = 1 if _in_field[index] == 1 and centre.x >= 0 else 0
	var samples: Array = _samples[index]
	samples.append(
		(
			[value, armed, world.credits[player], low, at_cap, idle, blocked, building, field]
			+ [centre.x, centre.y]
		)
	)
	if samples.size() > WINDOW_TICKS / SAMPLE_TICKS:
		samples.pop_front()


## The mean tile of the wave squad's living members, (-1, -1) for none.
@warning_ignore("integer_division")
static func _wave_centre(world: World, memory: AiMemory) -> Vector2i:
	var sum: Vector2i = Vector2i.ZERO
	var count: int = 0
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = world.index_of(memory.member_id[at])
		if row < 0:
			continue
		sum += Vector2i(world.pos_x[row], world.pos_y[row])
		count += 1
	if count == 0:
		return Vector2i(NONE, NONE)
	return sum / count / 1000
