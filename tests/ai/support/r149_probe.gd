# gdlint: disable=max-file-lines
class_name R149Probe
extends RefCounted
## ROW 149 PROBE, LOGGING ONLY, NOT FOR MERGE. Why do neither side of ai-maps' kestrel_flats seed 2
## (size 56, Normal against Normal) kill anything by tick 9000? Called every tick from the watch of
## tests/ai/run_generated_ai.gd; it reads the World and the controllers and writes nothing to
## either, so the match is the one the report shows (state_hash 8278ed94d3c4d133 at tick 9000).
## Every line is "ai-generated: R149 <KIND> ..." (the runner script passes lines with that prefix
## into the job log) and is also written to <report dir>/r149.log (uploaded with the report).
## Kinds: MAP (terrain at the start), BUILD (a structure count changed), PLACE (the economy's
## placement search state changed), ECON (credits, queues, economy state every 150 ticks to 7200),
## EVT (a state of a controller changed), STALL (a stall answer was sent), SIGHT (first sight of an
## enemy), ARMY (per player every 75 ticks from 6000, every 225 before), UNITS (a unit map),
## CLOSEST (the closest the two sides' mobile units have been), END.

const Dock: GDScript = preload("res://tests/ai/support/dock_walk.gd")
const TAG: String = "ai-generated: R149 "
const FROM: int = 6000
const EARLY_FROM: int = 1500
const EVERY: int = 75
const EARLY_EVERY: int = 225
const BUILD_TO: int = 7200
const ECON_EVERY: int = 150
const WAVE: int = 1
const MAP_TICKS: Array[int] = [6000, 7500, 8100, 8250, 8400, 8550, 8700, 8850, 9000]
const _DX8: Array[int] = [0, 1, 0, -1, 1, 1, -1, -1]
const _DY8: Array[int] = [-1, 0, 1, 0, -1, 1, 1, -1]
const _ORDERS: Array[String] = ["idle", "amove", "move", "attack"]
const _NAVS: Array[String] = ["none", "direct", "field", "hold", "chase"]

var _file: FileAccess = null
var _started: bool = false
var _players: int = 0
var _prev: Array[Dictionary] = []
var _structs: Array[Dictionary] = []
var _place_key: Array[Array] = []
var _sighted: Array[int] = []
var _visible: Array[int] = []
var _closest_d2: int = 0x7FFFFFFF
var _closest_text: String = "none"
var _closest_tick: int = -1
var _foot_placed: Dictionary = {}
var _foot_done: Dictionary = {}
var _flipped: Array[bool] = [false, false, false]


func _init(log_path: String) -> void:
	_file = FileAccess.open(log_path, FileAccess.WRITE)


func _say(line: String) -> void:
	print(TAG + line)
	if _file != null:
		_file.store_line(line)
		_file.flush()


## One call per World tick (after the step).
func observe(world: World, controllers: Array[AiController]) -> void:
	if not _started:
		_start(world, controllers)
	var tick: int = world.tick
	if tick % 15 != 0:
		return
	_events(world, controllers)
	_sights(world, controllers)
	_structures(world, controllers)
	_footprints(world)
	_steps(world, controllers)
	if tick >= FROM:
		_closest(world)
	if tick <= BUILD_TO and tick % ECON_EVERY == 0:
		for index: int in controllers.size():
			_econ(world, controllers[index] as OpponentAi, index + 1)
	var every: int = EVERY if tick >= FROM else EARLY_EVERY
	if tick >= EARLY_FROM and tick % every == 0:
		for index: int in controllers.size():
			_army(world, controllers[index] as OpponentAi, index + 1)
		if tick >= FROM:
			_say("CLOSEST t=%d d=%s at t=%d" % [tick, _closest_text, _closest_tick])
	if tick in MAP_TICKS:
		_unit_map(world, "t%d" % tick)


func finish(world: World, record: Dictionary) -> void:
	_unit_map(world, "end")
	_say(
		(
			"END t=%d end=%s hash=%s closest=%s at t=%d"
			% [
				world.tick,
				record.get("end", "?"),
				record.get("state_hash", "?"),
				_closest_text,
				_closest_tick
			]
		)
	)


# ---------------------------------------------------------------------------------------------
# The start: the map and the walks between the headquarters.
# ---------------------------------------------------------------------------------------------


func _start(world: World, controllers: Array[AiController]) -> void:
	_started = true
	_players = controllers.size()
	for _index: int in _players + 1:
		_prev.append({})
		_structs.append({})
		_place_key.append([])
		_sighted.append(-1)
		_visible.append(-1)
	var cols: int = world.map_cols
	var cells: int = cols * world.map_rows
	_say("MAP size=%dx%d cells=%d players=%d" % [cols, world.map_rows, cells, _players])
	var hq1: int = _hq_row(world, controllers[0] as OpponentAi, 1)
	var hq2: int = _hq_row(world, controllers[1] as OpponentAi, 2)
	if hq1 >= 0 and hq2 >= 0:
		var c1: int = world.cell_of(world.pos_x[hq1], world.pos_y[hq1])
		var c2: int = world.cell_of(world.pos_x[hq2], world.pos_y[hq2])
		_say("MAP hq1=%s hq2=%s" % [_tile(world, c1), _tile(world, c2)])
		for move_class: int in [
			World.MoveClass.FOOT, World.MoveClass.WHEELED, World.MoveClass.TRACKED
		]:
			var dist: PackedInt32Array = _walk(world, move_class, c2)
			_say("MAP class=%d steps hq1->hq2 = %d" % [move_class, _ring_steps(world, dist, c1)])
	var ore: Dictionary = {}
	for cell: int in world.ore_cell:
		ore[cell] = true
	var hq_cells: Dictionary = {}
	if hq1 >= 0:
		hq_cells[world.cell_of(world.pos_x[hq1], world.pos_y[hq1])] = "A"
	if hq2 >= 0:
		hq_cells[world.cell_of(world.pos_x[hq2], world.pos_y[hq2])] = "B"
	_say(
		(
			"MAP legend: A,B hq; * ore; # blocked for tracked; ~ blocked for foot only; "
			+ ". low; h high; / ramp; X cliff"
		)
	)
	var cls_t: int = World.MoveClass.TRACKED * cells
	var cls_f: int = World.MoveClass.FOOT * cells
	for line: int in world.map_rows:
		var text: String = ""
		for column: int in cols:
			var cell: int = line * cols + column
			var mark: String = "."
			var level: int = world.height[cell] if cell < world.height.size() else 0
			if level == MapRelief.HIGH:
				mark = "h"
			elif level == MapRelief.RAMP:
				mark = "/"
			elif level == MapRelief.CLIFF:
				mark = "X"
			if world.move_cost[cls_f + cell] == 0 and world.move_cost[cls_t + cell] != 0:
				mark = "~"
			if world.move_cost[cls_t + cell] == 0:
				mark = "#"
			if ore.has(cell):
				mark = "*"
			if hq_cells.has(cell):
				mark = String(hq_cells[cell])
			text += mark
		_say("MAP %02d %s" % [line, text])


func _hq_row(world: World, ai: OpponentAi, player: int) -> int:
	var type: int = world.type_ids.find(ai.intel.hq_type)
	for row: int in world.unit_count():
		if world.owner[row] == player and world.type_index[row] == type:
			return row
	return -1


# ---------------------------------------------------------------------------------------------
# Events every 15 ticks: a changed state, a stall answer, a first sight.
# ---------------------------------------------------------------------------------------------


func _events(world: World, controllers: Array[AiController]) -> void:
	for index: int in controllers.size():
		var player: int = index + 1
		var ai: OpponentAi = controllers[index] as OpponentAi
		var army: AiArmy = ai.army
		var mem: AiMemory = ai.memory
		var now: Dictionary = {
			"waves": ai.waves,
			"retreats": army.retreats,
			"recalls": army.recalls,
			"stall_attacks": army.stall_attacks(),
			"stall_scouts": army.stall_scouts(),
			"stall_retries": army.stall_retries(),
			"wave_role": mem.squad_role[WAVE],
			"wave_state": mem.squad_state[WAVE],
			"threat_first_tick": mem.threat_first_tick,
			"threat_on": army._threat_on,
			"wave_start_tick": mem.wave_start_tick,
			"assembly_tick": mem.assembly_tick,
			"wave_stage": mem.wave_stage,
			"wave_climbed": mem.wave_climbed,
			"focus": mem.squad_focus[WAVE],
			"wave_goal": Vector2i(mem.squad_goal_x[WAVE], mem.squad_goal_y[WAVE]),
			"base": Vector2i(mem.base_x, mem.base_y),
			"staging": Vector2i(mem.staging_x, mem.staging_y),
			"scout_id": mem.scout_id,
		}
		var before: Dictionary = _prev[player]
		for key: String in now:
			if not before.has(key) or before[key] != now[key]:
				_say(
					(
						"EVT t=%d p=%d %s %s -> %s"
						% [world.tick, player, key, str(before.get(key, "-")), str(now[key])]
					)
				)
		if (
			before.has("stall_attacks")
			and (
				before["stall_attacks"] != now["stall_attacks"]
				or before["stall_scouts"] != now["stall_scouts"]
				or before["stall_retries"] != now["stall_retries"]
			)
		):
			_stall(world, ai, player, before, now)
		_prev[player] = now


func _stall(world: World, ai: OpponentAi, player: int, before: Dictionary, now: Dictionary) -> void:
	var kind: String = "?"
	if before["stall_attacks"] != now["stall_attacks"]:
		kind = "ATTACK on the nearest seen enemy building (a wall in the way)"
	elif before["stall_scouts"] != now["stall_scouts"]:
		kind = "SCOUT: no enemy building in view, 2 units to the nearest unexplored cell"
	elif before["stall_retries"] != now["stall_retries"]:
		kind = "RETRY: ATTACK_MOVE back to the target"
	var stall: AiStall = ai.army._stall
	var stats: Dictionary = _wave_stats(world, ai)
	var targets: String = ""
	for id: int in stats["targets"]:
		var row: int = world.index_of(id)
		targets += " %d(%s)" % [id, _row_text(world, row)] if row >= 0 else " %d(gone)" % id
	_say(
		(
			(
				"STALL t=%d p=%d %s | wave n=%d at %s idle=%d best=%d since=%d "
				+ "idle_from=%d retry=%s scouted=%d tried=%d goal=%s order_targets:%s"
			)
			% [
				world.tick,
				player,
				kind,
				stats["n"],
				stats["centre"],
				stats["orders"][0],
				stall._best,
				stall._since,
				stall._idle_from,
				str(stall._retry),
				stall._scouted,
				stall._tried.size(),
				str(stall._goal),
				targets
			]
		)
	)
	_say(
		(
			"STALL t=%d p=%d seen_sites=%d seen_units=%d wave_goal=%s"
			% [
				world.tick,
				player,
				ai.memory.seen_site_id.size(),
				ai.memory.seen_unit_id.size(),
				str(Vector2i(ai.memory.squad_goal_x[WAVE], ai.memory.squad_goal_y[WAVE]))
			]
		)
	)


func _sights(world: World, controllers: Array[AiController]) -> void:
	for index: int in controllers.size():
		var player: int = index + 1
		var ai: OpponentAi = controllers[index] as OpponentAi
		if _sighted[player] < 0:
			var found: int = -1
			var kind: String = ""
			if not ai.memory.seen_unit_id.is_empty():
				found = ai.memory.seen_unit_id[0]
				kind = "unit"
			elif not ai.memory.seen_site_id.is_empty():
				found = ai.memory.seen_site_id[0]
				kind = "building"
			if found >= 0:
				_sighted[player] = world.tick
				var row: int = world.index_of(found)
				_say(
					(
						"SIGHT t=%d p=%d memory first saw an enemy %s id=%d %s"
						% [
							world.tick,
							player,
							kind,
							found,
							_row_text(world, row) if row >= 0 else "gone"
						]
					)
				)
		if _visible[player] < 0:
			for row: int in world.unit_count():
				if world.owner[row] == player or world.owner[row] == 0:
					continue
				if world.fog.is_visible(player, world.cell_of(world.pos_x[row], world.pos_y[row])):
					_visible[player] = world.tick
					_say(
						(
							"SIGHT t=%d p=%d fog shows an enemy row %s"
							% [world.tick, player, _row_text(world, row)]
						)
					)
					break


# ---------------------------------------------------------------------------------------------
# The build timeline: a structure count that changed, the placement search, the economy.
# ---------------------------------------------------------------------------------------------


func _structures(world: World, controllers: Array[AiController]) -> void:
	for index: int in controllers.size():
		var player: int = index + 1
		var ai: OpponentAi = controllers[index] as OpponentAi
		var count: Dictionary = {}
		var done: Dictionary = {}
		for row: int in world.unit_count():
			var type: int = world.type_index[row]
			if world.owner[row] != player or world.type_foot_w[type] <= 0:
				continue
			var name: String = String(world.type_ids[type])
			count[name] = int(count.get(name, 0)) + 1
			if world.build_left[row] == 0:
				done[name] = int(done.get(name, 0)) + 1
		var before: Dictionary = _structs[player]
		for name: String in count:
			var was: Array = before.get(name, [0, 0])
			var have: Array = [int(count[name]), int(done.get(name, 0))]
			if was != have:
				var extra: String = ""
				if name.contains("refinery"):
					extra = _refinery_extra(world, ai, player)
				_say(
					(
						"BUILD t=%d p=%d %s count %d->%d done %d->%d credits=%d%s"
						% [
							world.tick,
							player,
							name,
							was[0],
							have[0],
							was[1],
							have[1],
							world.credits[player],
							extra
						]
					)
				)
				before[name] = have
		_place_state(world, ai, player)


func _refinery_extra(world: World, ai: OpponentAi, player: int) -> String:
	var tiles: String = ""
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] == player and world.type_dock_x[type] + world.type_dock_y[type] != 0:
			tiles += (
				" %s%s"
				% [_row_tile(world, row), "" if world.build_left[row] == 0 else "(building)"]
			)
	var walk: int = Dock.median_of(world, player)
	return (
		" refineries at%s dock_walk=%d ore_aim=%s misses=%d dense=%s"
		% [tiles, walk, str(ai.economy._ore), ai.economy._misses, str(ai.economy._dense_now)]
	)


func _place_state(world: World, ai: OpponentAi, player: int) -> void:
	var economy: AiEconomy = ai.economy
	var key: Array = [economy._miss_head, economy._misses / 8, economy._dense_now]
	if _place_key[player] == key:
		return
	_place_key[player] = key
	_say(
		(
			"PLACE t=%d p=%d head=%s misses=%d dense=%s head_ready=%s tries=%d credits=%d"
			% [
				world.tick,
				player,
				_type_name(world, economy._miss_head),
				economy._misses,
				str(economy._dense_now),
				str(economy._head_ready),
				economy.placement_tries,
				world.credits[player]
			]
		)
	)


func _econ(world: World, ai: OpponentAi, player: int) -> void:
	var economy: AiEconomy = ai.economy
	var tankers: int = 0
	for row: int in world.unit_count():
		if world.owner[row] == player and world.type_harvest[world.type_index[row]] > 0:
			tankers += 1
	var queues: String = ""
	var slots: int = world.queue_slots
	for tab: int in World.TABS:
		var at: int = player * World.TABS + tab
		if world.queue_count[at] > 0:
			queues += (
				" tab%d=[n=%d head=%s prog=%d]"
				% [
					tab,
					world.queue_count[at],
					_type_name(world, world.queue_type[at * slots]),
					world.queue_progress[at]
				]
			)
	_say(
		(
			(
				"ECON t=%d p=%d credits=%d harvested=%d tankers=%d tankers_wanted=%d "
				+ "refineries=%d done=%d surplus=%d hold=%d reserve=%d%s"
			)
			% [
				world.tick,
				player,
				world.credits[player],
				world.stat_harvested[player],
				tankers,
				ai.economy._tankers_per_refinery * economy._refineries,
				economy._refineries,
				economy._refineries_done,
				economy._surplus,
				economy._hold,
				ai.memory.reserve_credits,
				queues
			]
		)
	)


# ---------------------------------------------------------------------------------------------
# The army lines.
# ---------------------------------------------------------------------------------------------


func _army(world: World, ai: OpponentAi, player: int) -> void:
	var army: AiArmy = ai.army
	var mem: AiMemory = ai.memory
	var tick: int = world.tick
	var stats: Dictionary = _wave_stats(world, ai)
	var home_value: int = 0
	var home_units: int = 0
	var withdrawn: int = 0
	var ready_value: int = 0
	for at: int in mem.member_id.size():
		if mem.member_squad[at] != 0:
			continue
		var row: int = world.index_of(mem.member_id[at])
		if row < 0:
			continue
		home_units += 1
		var value: int = _value(world, row)
		home_value += value
		if army._withdrawn(mem, mem.member_id[at]):
			withdrawn += 1
		else:
			ready_value += value
	_say(
		(
			(
				"ARMY t=%d p=%d all_in=%s waves=%d wave_role=%d state=%d | home_units=%d "
				+ "home_value=%d ready_value=%d withdrawn=%d army_value=%d strength_needed=%d wave_start=%d "
				+ "threat_first=%d threat_on=%s assembly=%d stage=%d climbed=%d | "
				+ "staging=%d,%d base=%d,%d wave_goal=%d,%d focus=%d"
			)
			% [
				tick,
				player,
				str(army.all_in_tick > 0 and tick >= army.all_in_tick),
				ai.waves,
				mem.squad_role[WAVE],
				mem.squad_state[WAVE],
				home_units,
				home_value,
				ready_value,
				withdrawn,
				mem.army_value,
				army._strength(mem.wave_count),
				mem.wave_start_tick,
				mem.threat_first_tick,
				str(army._threat_on),
				mem.assembly_tick,
				mem.wave_stage,
				mem.wave_climbed,
				mem.staging_x,
				mem.staging_y,
				mem.base_x,
				mem.base_y,
				mem.squad_goal_x[WAVE],
				mem.squad_goal_y[WAVE],
				mem.squad_focus[WAVE]
			]
		)
	)
	_say(
		(
			(
				"ARMY t=%d p=%d wave n=%d value=%d launch_value=%d centre=%s spread=%d tiles | "
				+ "orders idle/amove/move/attack=%s nav none/direct/field/hold/chase=%s "
				+ "stalled=%d max_stall=%d (limit %d) no_field=%d field_pending=%d "
				+ "field_unreached=%d | goals=%s targets=%s"
			)
			% [
				tick,
				player,
				stats["n"],
				army._wave_value,
				mem.squad_launch_value[WAVE],
				str(stats["centre"]),
				stats["spread"],
				str(stats["orders"]),
				str(stats["navs"]),
				stats["stalled"],
				stats["max_stall"],
				world.stall_ticks,
				stats["no_field"],
				stats["pending"],
				stats["unreached"],
				str(stats["goals"]),
				str(stats["targets"])
			]
		)
	)
	_nearest_and_walk(world, ai, player, stats)


## The wave squad's units (the memory's members of squad WAVE) read from the World.
func _wave_stats(world: World, ai: OpponentAi) -> Dictionary:
	var mem: AiMemory = ai.memory
	var rows: Array[int] = []
	for at: int in mem.member_id.size():
		if mem.member_squad[at] == WAVE:
			var row: int = world.index_of(mem.member_id[at])
			if row >= 0:
				rows.append(row)
	var sum: Vector2i = Vector2i.ZERO
	for row: int in rows:
		sum += Vector2i(world.pos_x[row], world.pos_y[row])
	var centre: Vector2i = sum / rows.size() if rows.size() > 0 else Vector2i(-1000, -1000)
	var spread: int = 0
	var orders: Array[int] = [0, 0, 0, 0]
	var navs: Array[int] = [0, 0, 0, 0, 0]
	var stalled: int = 0
	var max_stall: int = 0
	var no_field: int = 0
	var pending: int = 0
	var unreached: int = 0
	var goals: Dictionary = {}
	var targets: Array[int] = []
	for row: int in rows:
		var gap: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row]) - centre
		spread = maxi(spread, FixedMath.isqrt(gap.x * gap.x + gap.y * gap.y) / 1000)
		orders[clampi(world.order[row], 0, 3)] += 1
		navs[clampi(world.nav_mode[row], 0, 4)] += 1
		max_stall = maxi(max_stall, world.stall[row])
		if world.stall_ticks > 0 and world.stall[row] >= world.stall_ticks:
			stalled += 1
		if world.order[row] != World.Order.IDLE:
			var key: String = "%d,%d" % [world.goal_x[row] / 1000, world.goal_y[row] / 1000]
			goals[key] = int(goals.get(key, 0)) + 1
			if world.order[row] == World.Order.ATTACK and not targets.has(world.order_target[row]):
				targets.append(world.order_target[row])
		var slot: int = world.field[row]
		if slot < 0 or slot >= world.flow.fields.size():
			no_field += 1
		else:
			var field: FlowField = world.flow.fields[slot]
			if not field.complete:
				pending += 1
			elif (
				field.cost[world.cell_of(world.pos_x[row], world.pos_y[row])] == FlowField.UNREACHED
			):
				unreached += 1
	return {
		"n": rows.size(),
		"rows": rows,
		"centre": centre / 1000 if rows.size() > 0 else Vector2i(-1, -1),
		"centre_milli": centre,
		"spread": spread,
		"orders": orders,
		"navs": navs,
		"stalled": stalled,
		"max_stall": max_stall,
		"no_field": no_field,
		"pending": pending,
		"unreached": unreached,
		"goals": goals,
		"targets": targets,
	}


## The nearest enemy mobile unit and building to the wave (or the own headquarters), whether the
## player's fog shows each, and the ground steps from the wave's centre to the enemy headquarters
## and to the AI's goal for the foot and the tracked class.
func _nearest_and_walk(world: World, ai: OpponentAi, player: int, stats: Dictionary) -> void:
	var rows: Array = stats["rows"]
	var from: Vector2i = stats["centre_milli"]
	var anchor: String = "wave"
	var own_hq: int = _hq_row(world, ai, player)
	if rows.is_empty() and own_hq >= 0:
		from = Vector2i(world.pos_x[own_hq], world.pos_y[own_hq])
		anchor = "own_hq"
	var near_unit: int = -1
	var near_site: int = -1
	var least_unit: int = 0x7FFFFFFF
	var least_site: int = 0x7FFFFFFF
	var enemy_hq: int = -1
	for row: int in world.unit_count():
		var owner: int = world.owner[row]
		if owner == player or owner == 0:
			continue
		var type: int = world.type_index[row]
		var gap: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row]) - from
		var d2: int = gap.x * gap.x + gap.y * gap.y
		if world.type_foot_w[type] > 0:
			if d2 < least_site:
				least_site = d2
				near_site = row
			if enemy_hq < 0 and world.type_ids[type] != &"" and _is_hq(world, type):
				enemy_hq = row
		elif d2 < least_unit:
			least_unit = d2
			near_unit = row
	_say(
		(
			"ARMY t=%d p=%d from %s %s | nearest enemy unit: %s | nearest enemy building: %s"
			% [
				world.tick,
				player,
				anchor,
				str(from / 1000),
				_near_text(world, near_unit, least_unit, player),
				_near_text(world, near_site, least_site, player)
			]
		)
	)
	if enemy_hq < 0 or from.x < 0:
		return
	var target: int = world.cell_of(world.pos_x[enemy_hq], world.pos_y[enemy_hq])
	var here: int = world.cell_of(from.x, from.y)
	var goal: Vector2i = Vector2i(ai.memory.squad_goal_x[WAVE], ai.memory.squad_goal_y[WAVE])
	var goal_cell: int = -1
	if goal.x >= 0:
		goal_cell = goal.y * world.map_cols + goal.x
	var text: String = ""
	for move_class: int in [World.MoveClass.FOOT, World.MoveClass.TRACKED]:
		var dist: PackedInt32Array = _walk(world, move_class, target)
		text += " class%d: to_enemy_hq=%s" % [move_class, _reach(world, dist, rows, here)]
		if goal_cell >= 0:
			text += (
				" to_wave_goal=%s" % _reach(world, _walk(world, move_class, goal_cell), rows, here)
			)
		if goal_cell >= 0:
			var open: int = world.move_cost[
				move_class * world.map_cols * world.map_rows + goal_cell
			]
			text += " goal_open=%d" % open
	_say(
		(
			"ARMY t=%d p=%d ground steps from %s:%s (-1 = no ground route)"
			% [world.tick, player, anchor, text]
		)
	)


## "min/max" of the steps over the wave's units' cells (or the one cell `here`): -1 = no route.
func _reach(world: World, dist: PackedInt32Array, rows: Array, here: int) -> String:
	if rows.is_empty():
		return str(_ring_steps(world, dist, here))
	var low: int = -1
	var high: int = -1
	for row: int in rows:
		var steps: int = dist[world.cell_of(world.pos_x[row], world.pos_y[row])]
		if steps < 0:
			high = -1 if high < 0 else high
			low = -1 if low < 0 else low
			continue
		low = steps if low < 0 else mini(low, steps)
		high = maxi(high, steps)
	return "%d/%d" % [low, high]


func _is_hq(world: World, type: int) -> bool:
	return (
		String(world.type_ids[type]).ends_with("hq")
		or String(world.type_ids[type]) == "headquarters"
	)


func _near_text(world: World, row: int, d2: int, player: int) -> String:
	if row < 0:
		return "none"
	var visible: bool = world.fog.is_visible(
		player, world.cell_of(world.pos_x[row], world.pos_y[row])
	)
	return (
		"%s dist=%d tiles visible=%s"
		% [_row_text(world, row), FixedMath.isqrt(d2) / 1000, str(visible)]
	)


func _closest(world: World) -> void:
	var first: Array[int] = []
	var second: Array[int] = []
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.type_foot_w[type] > 0 or world.type_harvest[type] > 0:
			continue
		if world.owner[row] == 1:
			first.append(row)
		elif world.owner[row] == 2:
			second.append(row)
	for a: int in first:
		for b: int in second:
			var dx: int = world.pos_x[a] - world.pos_x[b]
			var dy: int = world.pos_y[a] - world.pos_y[b]
			var d2: int = dx * dx + dy * dy
			if d2 < _closest_d2:
				_closest_d2 = d2
				_closest_tick = world.tick
				_closest_text = (
					"%d tiles: p1 %s vs p2 %s"
					% [FixedMath.isqrt(d2) / 1000, _row_text(world, a), _row_text(world, b)]
				)


# ---------------------------------------------------------------------------------------------
# Small helpers.
# ---------------------------------------------------------------------------------------------


func _unit_map(world: World, label: String) -> void:
	var cols: int = world.map_cols
	var cells: int = cols * world.map_rows
	var grid: Array[String] = []
	for cell: int in cells:
		grid.append("#" if world.move_cost[World.MoveClass.TRACKED * cells + cell] == 0 else ".")
	for row: int in world.unit_count():
		var owner: int = world.owner[row]
		if owner == 0:
			continue
		var type: int = world.type_index[row]
		var cell: int = world.cell_of(world.pos_x[row], world.pos_y[row])
		var building: bool = world.type_foot_w[type] > 0
		var mark: String = "A" if building else "a"
		if owner == 2:
			mark = "B" if building else "b"
		if grid[cell] in ["A", "B"] and not building:
			continue
		grid[cell] = mark
	_say(
		(
			"UNITS %s t=%d: A/B buildings, a/b mobile units of p1/p2, # blocked for tracked"
			% [label, world.tick]
		)
	)
	for line: int in world.map_rows:
		_say("UNITS %02d %s" % [line, "".join(grid.slice(line * cols, (line + 1) * cols))])


func _walk(world: World, move_class: int, from_cell: int) -> PackedInt32Array:
	var cols: int = world.map_cols
	var rows: int = world.map_rows
	var cells: int = cols * rows
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(cells)
	dist.fill(-1)
	if from_cell < 0 or from_cell >= cells:
		return dist
	var base: int = move_class * cells
	var queue: PackedInt32Array = PackedInt32Array()
	# Multi-source: the open cells round the start (a building's footprint blocks its own cells).
	var sx: int = from_cell % cols
	var sy: int = from_cell / cols
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var x: int = sx + dx
			var y: int = sy + dy
			if x < 0 or y < 0 or x >= cols or y >= rows:
				continue
			var cell: int = y * cols + x
			if world.move_cost[base + cell] != 0 or cell == from_cell:
				dist[cell] = 0
				queue.append(cell)
	var head: int = 0
	while head < queue.size():
		var cell: int = queue[head]
		head += 1
		var x: int = cell % cols
		var y: int = cell / cols
		for k: int in 8:
			var nx: int = x + _DX8[k]
			var ny: int = y + _DY8[k]
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var next: int = ny * cols + nx
			if dist[next] >= 0 or world.move_cost[base + next] == 0:
				continue
			if k >= 4:
				if world.move_cost[base + y * cols + nx] == 0:
					continue
				if world.move_cost[base + ny * cols + x] == 0:
					continue
			dist[next] = dist[cell] + 1
			queue.append(next)
	return dist


func _value(world: World, row: int) -> int:
	var type: int = world.type_index[row]
	var max_hp: int = world.type_max_hp[type]
	if max_hp <= 0:
		return world.type_cost[type]
	return world.type_cost[type] * clampi(world.hp[row], 0, max_hp) / max_hp


func _type_name(world: World, type: int) -> String:
	return String(world.type_ids[type]) if type >= 0 and type < world.type_ids.size() else "-"


func _tile(world: World, cell: int) -> String:
	return "(%d,%d)" % [cell % world.map_cols, cell / world.map_cols]


func _row_tile(world: World, row: int) -> String:
	return "(%d,%d)" % [world.pos_x[row] / 1000, world.pos_y[row] / 1000]


func _row_text(world: World, row: int) -> String:
	if row < 0:
		return "none"
	return (
		"%s#%d p%d %s hp=%d"
		% [
			_type_name(world, world.type_index[row]),
			world.unit_id[row],
			world.owner[row],
			_row_tile(world, row),
			world.hp[row]
		]
	)


## The least steps over the open cells within 3 tiles of `cell` (a building blocks its own cells);
## -1 when none is reached.
func _ring_steps(world: World, dist: PackedInt32Array, cell: int) -> int:
	var cols: int = world.map_cols
	var best: int = -1
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var x: int = cell % cols + dx
			var y: int = cell / cols + dy
			if x < 0 or y < 0 or x >= cols or y >= world.map_rows:
				continue
			var steps: int = dist[y * cols + x]
			if steps >= 0 and (best < 0 or steps < best):
				best = steps
	return best


## FOOT / PLACED: the footprint of every building when it is first seen and when it completes.
func _footprints(world: World) -> void:
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] == 0 or world.type_foot_w[type] <= 0:
			continue
		var id: int = world.unit_id[row]
		var done: bool = world.build_left[row] == 0
		if not _foot_placed.has(id) and not done:
			_foot_placed[id] = true
			_say("PLACED t=%d p=%d %s" % [world.tick, world.owner[row], _foot_text(world, row)])
		if done and not _foot_done.has(id):
			_foot_done[id] = true
			_foot_placed[id] = true
			_say("FOOT t=%d p=%d %s" % [world.tick, world.owner[row], _foot_text(world, row)])


func _foot_text(world: World, row: int) -> String:
	var type: int = world.type_index[row]
	var origin: Vector2i = world.footprint_origin(row)
	var width: int = world.type_foot_w[type]
	var height: int = world.type_foot_h[type]
	var tiles: String = ""
	for dy: int in height:
		for dx: int in width:
			tiles += "(%d,%d)" % [origin.x + dx, origin.y + dy]
	return (
		"%s id=%d origin=(%d,%d) %dx%d tiles=%s"
		% [_type_name(world, type), world.unit_id[row], origin.x, origin.y, width, height, tiles]
	)


## STEPS: the ground steps from each HQ to the other, per move class, every 15 ticks from 4950 to
## 5175 and (to find a flip) every 15 ticks to 6000 and every 75 after; the first -1 prints a map.
func _steps(world: World, controllers: Array[AiController]) -> void:
	var tick: int = world.tick
	var show: bool = tick >= 4950 and tick <= 5175
	if not show and tick > 6000 and tick % 75 != 0:
		return
	if not show and tick < 4500 and tick % 75 != 0:
		return
	for index: int in controllers.size():
		var player: int = index + 1
		var own: int = _hq_row(world, controllers[index] as OpponentAi, player)
		var other: int = _hq_row(world, controllers[1 - index] as OpponentAi, 3 - player)
		if own < 0 or other < 0:
			continue
		var own_cell: int = world.cell_of(world.pos_x[own], world.pos_y[own])
		var other_cell: int = world.cell_of(world.pos_x[other], world.pos_y[other])
		var text: String = ""
		var lost: bool = false
		var first_dist: PackedInt32Array = PackedInt32Array()
		for move_class: int in [
			World.MoveClass.FOOT, World.MoveClass.WHEELED, World.MoveClass.TRACKED
		]:
			var dist: PackedInt32Array = _walk(world, move_class, own_cell)
			var steps: int = _ring_steps(world, dist, other_cell)
			text += " class%d=%d" % [move_class, steps]
			if steps < 0:
				lost = true
			if move_class == World.MoveClass.TRACKED:
				first_dist = dist
		if show:
			_say("STEPS t=%d p=%d%s" % [tick, player, text])
		if lost and not _flipped[player]:
			_flipped[player] = true
			_say("STEPS t=%d p=%d FIRST -1:%s" % [tick, player, text])
			_cut_map(world, player, own_cell, first_dist)


## An ASCII map round player `player`'s pocket (rows 30..55 cols 0..40 for the bottom-left start,
## rows 0..25 cols 15..55 for the top-right): building footprints with a symbol each (legend
## below), # blocked terrain, . open and reachable from the HQ for tracked, , open but cut off.
@warning_ignore("integer_division")
func _cut_map(world: World, player: int, own_cell: int, dist: PackedInt32Array) -> void:
	var cols: int = world.map_cols
	var bottom: bool = own_cell / cols >= world.map_rows / 2
	var row_lo: int = maxi(world.map_rows - 26, 0) if bottom else 0
	var row_hi: int = world.map_rows - 1 if bottom else mini(25, world.map_rows - 1)
	var col_lo: int = 0 if bottom else maxi(cols - 41, 0)
	var col_hi: int = mini(40, cols - 1) if bottom else cols - 1
	var cells: int = cols * world.map_rows
	var marks: Dictionary = {}
	var legend: Array[String] = []
	var symbols: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] == 0 or world.type_foot_w[type] <= 0:
			continue
		var symbol: String = symbols[legend.size() % symbols.length()]
		legend.append("%s = %s p%d" % [symbol, _foot_text(world, row), world.owner[row]])
		var origin: Vector2i = world.footprint_origin(row)
		for dy: int in world.type_foot_h[type]:
			for dx: int in world.type_foot_w[type]:
				marks[(origin.y + dy) * cols + origin.x + dx] = symbol
	_say(
		(
			(
				"CUTMAP p=%d rows %d..%d cols %d..%d (col index below is x; # blocked, . reachable, "
				+ ", open but cut off, letters buildings)"
			)
			% [player, row_lo, row_hi, col_lo, col_hi]
		)
	)
	for line: int in range(row_lo, row_hi + 1):
		var text: String = ""
		for column: int in range(col_lo, col_hi + 1):
			var cell: int = line * cols + column
			if marks.has(cell):
				text += String(marks[cell])
			elif world.move_cost[World.MoveClass.TRACKED * cells + cell] == 0:
				text += "#"
			elif dist[cell] >= 0:
				text += "."
			else:
				text += ","
		_say("CUTMAP %02d %s" % [line, text])
	for entry: String in legend:
		_say("CUTMAP legend " + entry)
