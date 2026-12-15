class_name AiIntel
extends RefCounted
## The opponent AI's intel manager (ADR 0030 sections 1, 3 and 6, plan rows P177 and P177b): the
## sector map, the memory of sightings, the enemy base estimate and the scout. It reads the
## `PlayerView` of the think and `AiMemory`, writes only the intel part of the memory and sends only
## `MOVE` for the one scout. A hidden enemy row never enters the memory: the passes below walk
## `own_rows`, `seen_rows` and the view's ghosts, nothing else.
##
## `refresh` (ARMY slot) rebuilds the sector map, one pass over the own rows and one over the seen
## rows. `run` (INTEL slot) keeps the sightings and the base estimate, again two passes (`passes`
## counts them at each loop head), and steers the scout. Sectors are squares of `sector_tiles`,
## grown only when the map would need more than `sectors_max` of them. Draws come from the
## controller's stream, one per scout pick and only among sectors at an equal distance.

## The move classes the scout's goal key names (`World.MoveClass`). The class of a type is its tab's
## (vehicles tracked, the rest on foot); a data test pins that for every roster.
const FOOT: int = AiMemory.FOOT
const TRACKED: int = AiMemory.TRACKED

## The id that no row has, larger than every real id.
const NO_ID: int = 0x7FFFFFFF
## The bits of `_air`.
const AIR_BIT: int = 1
const LOW_BIT: int = 2
const AA_BIT: int = 4

## Copied from the defs when the manager is made.
var hq_type: StringName = &""
var scout_type: StringName = &""
var sector_tiles: int = 0
var sectors_max: int = 0
var scout_first_tick: int = 0
var scout_interval_ticks: int = 0
var visit_tiles: int = 0
var search: AiSearch = AiSearch.new()

## The sector grid of the map last seen: tiles per side, and sectors per row and column.
var sector_side: int = 0
var sector_cols: int = 0
var sector_rows: int = 0

## Counted work for the suites: passes over the own and seen rows by the last call, and over the
## match the scouts sent and the draws made.
var passes: int = 0
var scouts: int = 0
var draws: int = 0

var _map_cols: int = 0
var _map_rows: int = 0
## Scratch kept between thinks (resized and filled, never remade): the enemy rows per type, those of
## them seen now, and the nearest enemy producer so far.
var _counts: PackedInt32Array = PackedInt32Array()
var _seen_now: PackedInt32Array = PackedInt32Array()
## Per type, 1 when it is a combat unit (`DummyDefence.is_combat`).
var _combat: PackedByteArray = PackedByteArray()
## Per type, the air bits: `AIR_BIT` an aircraft, `LOW_BIT` a drone squad, `AA_BIT` a weapon that
## hits the air layers (P250).
var _air: PackedByteArray = PackedByteArray()
var _best: Vector2i = Vector2i(-1, -1)
var _best_distance: int = -1
var _best_id: int = 0
## The nearest enemy deployer seen in this `_sight` (P866): tile, distance (-1: none) and id.
var _ride: Vector2i = Vector2i(-1, -1)
var _ride_distance: int = -1
var _ride_id: int = 0
var _tied: PackedInt32Array = PackedInt32Array()
## The members of the player's own mission groups that came to rest once (ADR 0056 section 11,
## P706), ids ascending: from then on they are the controller's like any unit.
var _released: PackedInt32Array = PackedInt32Array()


## A manager for `player_id` that copies what it reads of `def` and `level`.
static func create(def: OpponentDef, level: AiDifficultyDef, _player_id: int) -> AiIntel:
	var intel: AiIntel = AiIntel.new()
	intel.hq_type = def.hq_type
	intel.scout_type = def.scout_type
	intel.scout_first_tick = level.scout_first_tick
	intel.scout_interval_ticks = level.scout_interval_ticks
	intel.sector_tiles = maxi(def.sector_tiles, 1)
	intel.sectors_max = maxi(def.sectors_max, 1)
	intel.visit_tiles = maxi(level.search_visit_tiles, 0)
	intel.search = AiSearch.create(level)
	return intel


## The sector of the tile (`col`, `line`), clamped to the map.
@warning_ignore("integer_division")
func sector_at(col: int, line: int) -> int:
	var inside_col: int = clampi(col, 0, maxi(_map_cols - 1, 0))
	var inside_line: int = clampi(line, 0, maxi(_map_rows - 1, 0))
	return inside_line / sector_side * sector_cols + inside_col / sector_side


## The number of sectors of the map last seen.
func sector_count() -> int:
	return sector_cols * sector_rows


## Whether the mission keeps the own unit `id` (row `row`) out of the squads (ADR 0056 section 11):
## an AI_KEEP member always (guards stay at their post), another member of the player's mission
## groups until its scripted order ends (the first think that sees it IDLE releases it for good), so
## a scripted wave is not called home halfway. Without a mission no row is a member.
func _scripted(view: PlayerView, row: int, id: int) -> bool:
	var bits: int = view.own_mission(id)
	if bits & PlayerView.MISSION_KEEP != 0:
		return true
	if bits == 0:
		return false
	var at: int = _released.bsearch(id)
	if at < _released.size() and _released[at] == id:
		return false
	if view.row_order(row) != PlayerView.Order.IDLE:
		return true
	_released.insert(at, id)  # Event cadence: once per member.
	return false


## The sector map: own value and seen enemy value per sector, from this view alone. Value is the
## type's cost scaled by the row's hit points; a remembered building (a ghost nothing now shows)
## counts at its full cost. The same two passes fill the lists `AiArmy` reads (plan row P179).
@warning_ignore("integer_division")
func refresh(view: PlayerView, memory: AiMemory) -> void:
	passes = 0
	_fit(view, memory)
	memory.sector_own.fill(0)
	memory.sector_enemy.fill(0)
	memory.home_x = AiMemory.NONE
	memory.home_y = AiMemory.NONE
	memory.site_id.clear()
	memory.site_x.clear()
	memory.site_y.clear()
	memory.unit_id.clear()
	memory.unit_hp.clear()
	memory.seen_unit_id.clear()
	memory.seen_site_id.clear()
	var hq: int = view.type_index_of(hq_type)
	var scout: int = view.type_index_of(scout_type)
	var hq_id: int = NO_ID
	# Columns and tables through locals, `_tile`, `sector_at` and `value_of` inlined (P198).
	var columns: Array[PackedInt32Array] = view.columns()
	var ids: PackedInt32Array = columns[PlayerView.Column.ID]
	var owners: PackedInt32Array = columns[PlayerView.Column.OWNER]
	var types: PackedInt32Array = columns[PlayerView.Column.TYPE]
	var xs: PackedInt32Array = columns[PlayerView.Column.X]
	var ys: PackedInt32Array = columns[PlayerView.Column.Y]
	var hps: PackedInt32Array = columns[PlayerView.Column.HP]
	var foot_w: PackedInt32Array = view.type_foot_w
	var costs: PackedInt32Array = view.type_cost
	var max_hps: PackedInt32Array = view.type_max_hp
	var combat: PackedByteArray = _combat
	var air: PackedByteArray = _air
	var per: int = PlayerView.MILLI_PER_TILE
	var col_last: int = maxi(_map_cols - 1, 0)
	var line_last: int = maxi(_map_rows - 1, 0)
	var side: int = sector_side
	var across: int = sector_cols
	passes += 1
	for row: int in view.own_rows:
		var type: int = types[row]
		var pos_x: int = xs[row]
		var pos_y: int = ys[row]
		var at_col: int = mini(maxi(pos_x, 0) / per, col_last)
		var at_line: int = mini(maxi(pos_y, 0) / per, line_last)
		var cost: int = costs[type] if type >= 0 and type < costs.size() else 0
		var max_hp: int = max_hps[type] if type >= 0 and type < max_hps.size() else 0
		var value: int = cost
		if max_hp > 0:
			value = cost * clampi(hps[row], 0, max_hp) / max_hp
		memory.sector_own[at_line / side * across + at_col / side] += value
		if type >= 0 and type < foot_w.size() and foot_w[type] > 0:
			var id: int = ids[row]
			memory.site_id.append(id)
			memory.site_x.append(pos_x)
			memory.site_y.append(pos_y)
			if type == hq and id < hq_id:
				hq_id = id
				memory.home_x = maxi(pos_x, 0) / per
				memory.home_y = maxi(pos_y, 0) / per
		elif combat[type] != 0 and type != scout and air[type] & AIR_BIT == 0:
			if _scripted(view, row, ids[row]):
				continue
			memory.unit_id.append(ids[row])
			memory.unit_hp.append(hps[row])
	passes += 1
	for row: int in view.seen_rows:
		if owners[row] <= 0:
			continue
		var type: int = types[row]
		var at_col: int = mini(maxi(xs[row], 0) / per, col_last)
		var at_line: int = mini(maxi(ys[row], 0) / per, line_last)
		var cost: int = costs[type] if type >= 0 and type < costs.size() else 0
		var max_hp: int = max_hps[type] if type >= 0 and type < max_hps.size() else 0
		var value: int = cost
		if max_hp > 0:
			value = cost * clampi(hps[row], 0, max_hp) / max_hp
		memory.sector_enemy[at_line / side * across + at_col / side] += value
		if combat[type] != 0:
			memory.seen_unit_id.append(ids[row])
		elif type >= 0 and type < foot_w.size() and foot_w[type] > 0:
			memory.seen_site_id.append(ids[row])
	for record: int in view.ghost_count:
		if not remembered(view, record):
			continue
		var at: Vector2i = _tile(view.ghost_pos(record))
		memory.sector_enemy[sector_at(at.x, at.y)] += _entry(
			view.type_cost, view.ghost_type[record]
		)


## The sightings, the base estimate and the scout. Appends at most the scout's `MOVE`, and only
## within `memory.can_send`. Sets `memory.scout_wanted` while a trip is due and nothing could go.
func run(view: PlayerView, memory: AiMemory, rng: DetRandom, out: Array[Command]) -> void:
	passes = 0
	_fit(view, memory)
	var home: Vector2i = Vector2i(PlayerView.MISSING, PlayerView.MISSING)
	var hq_id: int = NO_ID
	var pick: int = NO_ID
	var scout_rows: int = 0
	var hq: int = view.type_index_of(hq_type)
	var scout: int = view.type_index_of(scout_type)
	memory.own_mobile_id.clear()
	var columns: Array[PackedInt32Array] = view.columns()
	var ids: PackedInt32Array = columns[PlayerView.Column.ID]
	var types: PackedInt32Array = columns[PlayerView.Column.TYPE]
	var foot_w: PackedInt32Array = view.type_foot_w
	# The spots an own row may look at for the last stand (P866): the vehicle's last seen tile and
	# the re-sweep's sector centre; NONE when there is none or the last stand is off.
	var spot: Vector2i = Vector2i(memory.vehicle_x, memory.vehicle_y)
	if visit_tiles <= 0 or memory.vehicle_id == AiMemory.NONE:
		spot = Vector2i(AiMemory.NONE, AiMemory.NONE)
	var sweep: Vector2i = Vector2i(AiMemory.NONE, AiMemory.NONE)
	if visit_tiles > 0 and memory.sweep_sector >= 0:
		sweep = centre_of(view, memory.sweep_sector)
	var reach: int = visit_tiles * visit_tiles
	var spot_near: bool = false
	memory.sweep_visited = 0
	passes += 1
	for row: int in view.own_rows:
		var type: int = types[row]
		var id: int = ids[row]
		if spot.x >= 0 or sweep.x >= 0:
			var at: Vector2i = _tile(view.row_pos(row))
			if spot.x >= 0 and _distance(at, spot) <= reach:
				spot_near = true
			if sweep.x >= 0 and _distance(at, sweep) <= reach:
				memory.sweep_visited = 1
		if type < 0 or type >= foot_w.size() or foot_w[type] <= 0:
			memory.own_mobile_id.append(id)
		if type == hq and id < hq_id:
			hq_id = id
			home = _tile(view.row_pos(row))
		elif type == scout:
			scout_rows += 1
			if id < pick and view.row_order(row) == PlayerView.Order.IDLE:
				pick = id
	var found: Vector2i = _sight(view, memory, home)
	if _ride.x >= 0:
		_keep_ride(view, memory)
	elif spot_near:
		memory.vehicle_id = AiMemory.NONE  # Looked at and gone: the re-sweep takes over.
	if found.x < 0 and _ride.x >= 0:
		found = _ride
	elif found.x < 0 and memory.vehicle_id != AiMemory.NONE:
		found = Vector2i(memory.vehicle_x, memory.vehicle_y)
	if found.x >= 0:
		memory.search_sector = AiMemory.NONE
		memory.sweep_sector = AiMemory.NONE  # A resumed re-sweep picks afresh, with a fresh hold.
		memory.base_x = found.x
		memory.base_y = found.y
	elif home.x >= 0:
		var mirror: Vector2i = AiMemory.mirror(
			home, view.map_cols, view.map_rows, view.map_symmetry
		)
		# `_stage`, `_shift` and `_launch` follow base_x/y, so the staging point moves toward each
		# search goal as well (intended, P250c).
		var goal: Vector2i = search.target(view, memory, home, self)
		if goal.x >= 0:
			mirror = goal
		memory.base_x = mirror.x
		memory.base_y = mirror.y
	memory.scout_wanted = AiMemory.NONE
	if scout_interval_ticks <= 0:
		return
	if memory.scout_id != AiMemory.NONE:
		_steer(view, memory, rng, out, home)
	elif home.x >= 0 and scout >= 0 and _due(view, memory):
		_start(view, memory, out, home, scout, scout_rows, pick)


## Counts the seen enemy rows and the remembered buildings per type into the sightings, and returns
## the tile of the enemy producer, seen or remembered, nearest to `home` (the map's centre while
## the Headquarters is gone; ties to the lower id), (-1, -1) for none.
@warning_ignore("integer_division")
func _sight(view: PlayerView, memory: AiMemory, home: Vector2i) -> Vector2i:
	_counts.fill(0)
	_seen_now.fill(0)
	_best = Vector2i(-1, -1)
	_best_distance = -1
	_best_id = 0
	_ride = Vector2i(-1, -1)
	_ride_distance = -1
	_ride_id = 0
	memory.seen_mobile_id.clear()
	var from: Vector2i = home if home.x >= 0 else Vector2i(view.map_cols / 2, view.map_rows / 2)
	var columns: Array[PackedInt32Array] = view.columns()
	var ids: PackedInt32Array = columns[PlayerView.Column.ID]
	var owners: PackedInt32Array = columns[PlayerView.Column.OWNER]
	var types: PackedInt32Array = columns[PlayerView.Column.TYPE]
	var foot_w: PackedInt32Array = view.type_foot_w
	var produces: PackedInt32Array = view.type_produces
	var deploys: PackedInt32Array = view.type_deploys_to
	passes += 1
	for row: int in view.seen_rows:
		if owners[row] <= 0:
			continue
		var type: int = types[row]
		_counts[type] += 1
		_seen_now[type] += 1
		if _combat[type] == 0 and (type < 0 or type >= foot_w.size() or foot_w[type] <= 0):
			memory.seen_mobile_id.append(ids[row])
		var tab: int = produces[type] if type >= 0 and type < produces.size() else -1
		if tab >= 0 and tab < PlayerView.TABS:
			_offer(_tile(view.row_pos(row)), ids[row], from)
		elif type >= 0 and type < deploys.size() and deploys[type] >= 0:
			_offer_ride(_tile(view.row_pos(row)), ids[row], from)
	for record: int in view.ghost_count:
		if not remembered(view, record):
			continue
		var type: int = view.ghost_type[record]
		if type < 0 or type >= _counts.size():
			continue
		_counts[type] += 1
		if is_producer(view, type):
			_offer(_tile(view.ghost_pos(record)), view.ghost_id[record], from)
	var air: int = 0
	var low: int = 0
	var anti: int = 0
	for type: int in _counts.size():
		var count: int = _counts[type]
		if count == 0:
			continue
		var bits: int = _air[type]
		air += count if bits & AIR_BIT != 0 else 0
		low += count if bits & LOW_BIT != 0 else 0
		anti += count if bits & AA_BIT != 0 else 0
		memory.seen_count[type] = _counts[type]
		if memory.seen_first_tick[type] == AiMemory.NONE:
			memory.seen_first_tick[type] = view.tick
		if _seen_now[type] > 0:
			memory.seen_last_tick[type] = view.tick
	memory.seen_air = air
	memory.seen_low_air = low
	memory.seen_aa = anti
	memory.seen_air_peak = maxi(memory.seen_air_peak, air)
	return _best


## Takes the producer at `at` with `id` as the nearest to `from` when it beats the best so far
## (equal distances go to the lower id).
func _offer(at: Vector2i, id: int, from: Vector2i) -> void:
	var distance: int = _distance(at, from)
	if (
		_best_distance < 0
		or distance < _best_distance
		or (distance == _best_distance and id < _best_id)
	):
		_best = at
		_best_distance = distance
		_best_id = id


## Takes the enemy deployer at `at` with `id` as the nearest to `from` when it beats the best so far
## (equal distances go to the lower id), as `_offer` does for producers.
func _offer_ride(at: Vector2i, id: int, from: Vector2i) -> void:
	var distance: int = _distance(at, from)
	if (
		_ride_distance < 0
		or distance < _ride_distance
		or (distance == _ride_distance and id < _ride_id)
	):
		_ride = at
		_ride_distance = distance
		_ride_id = id


## Remembers the deployer `_sight` found nearest as the last seen vehicle; a new sighting starts
## the re-sweep afresh.
func _keep_ride(view: PlayerView, memory: AiMemory) -> void:
	memory.vehicle_id = _ride_id
	memory.vehicle_x = _ride.x
	memory.vehicle_y = _ride.y
	memory.vehicle_tick = view.tick
	memory.sweep_sector = AiMemory.NONE
	memory.sweep_spent = 0
	memory.search_swept.fill(0)


## Whether the ghost `record` is a building of another player that no row of the view shows now (a
## seen building is read as its row, once).
static func remembered(view: PlayerView, record: int) -> bool:
	return view.ghost_owner[record] != view.player and view.row_of(view.ghost_id[record]) < 0


## Whether a trip may begin now: the first tick has come and the interval since the last trip's
## start has passed.
func _due(view: PlayerView, memory: AiMemory) -> bool:
	if view.tick < scout_first_tick:
		return false
	return (
		memory.scout_trip_tick == AiMemory.NONE
		or view.tick - memory.scout_trip_tick >= scout_interval_ticks
	)


## A trip is due. Asks for a scout (`scout_wanted`, the type index) when the key rule allows a trip
## and no unit of the type lives; with idle units, sends the lowest id first to the point mirror
## of the Headquarters (not the base estimate: the estimate may be a producer already known).
func _start(
	view: PlayerView,
	memory: AiMemory,
	out: Array[Command],
	home: Vector2i,
	scout: int,
	scout_rows: int,
	id: int
) -> void:
	var target: Vector2i = AiMemory.mirror(home, view.map_cols, view.map_rows, view.map_symmetry)
	var move_class: int = AiMemory.class_of(view, scout)
	if not _allowed(memory, target.x, target.y, move_class):
		return
	if scout_rows == 0:
		memory.scout_wanted = scout
		return
	var row: int = view.row_of(id)
	if row < 0 or not _go(view, memory, out, id, target.x, target.y):
		return
	memory.scout_id = id
	memory.scout_waypoint = 0
	memory.scout_trip_tick = view.tick
	memory.scout_hp = view.row_hp(row)
	memory.scout_picked[sector_at(target.x, target.y)] = view.tick
	scouts += 1


## One think of a scout that is out: lost, on its way home, or on its trip.
func _steer(
	view: PlayerView, memory: AiMemory, rng: DetRandom, out: Array[Command], home: Vector2i
) -> void:
	var row: int = view.row_of(memory.scout_id)
	if row < 0:
		_end(memory)
	elif memory.scout_waypoint == AiMemory.NONE:
		memory.scout_hp = view.row_hp(row)
		if view.row_order(row) == PlayerView.Order.IDLE:
			_end(memory)
	elif home.x >= 0:
		_travel(view, memory, rng, out, home, row)
	else:
		_end(memory)  # The Headquarters is gone: nowhere to go home to, the trip is over.


## A scout on its trip: hit (home), travelling, or arrived (the next sector). A hit stays
## remembered until the move home is sent, and an idle scout that cannot move on lets go of its
## goal key.
@warning_ignore("integer_division")
func _travel(
	view: PlayerView,
	memory: AiMemory,
	rng: DetRandom,
	out: Array[Command],
	home: Vector2i,
	row: int
) -> void:
	var hp: int = view.row_hp(row)
	if memory.scout_hp != AiMemory.NONE and hp < memory.scout_hp:
		if _return(view, memory, out, home):
			memory.scout_hp = hp
		elif view.row_order(row) == PlayerView.Order.IDLE:
			_drop_key(memory)
		return
	memory.scout_hp = hp
	if view.row_order(row) != PlayerView.Order.IDLE:
		return
	if not _may_go(memory):
		_drop_key(memory)
		return
	var here: Vector2i = _tile(view.row_pos(row))
	var ramp: int = _next_top(view, memory, here)
	if ramp >= 0:
		var top: int = memory.relief.ramp_top[ramp]
		if _go(view, memory, out, memory.scout_id, top % view.map_cols, top / view.map_cols):
			memory.top_picked[ramp] = view.tick
			memory.scout_waypoint += 1
		return
	var next: int = _nearest_unexplored(view, memory, rng, here)
	if next < 0:
		_return(view, memory, out, home)
		return
	var target: Vector2i = centre_of(view, next)
	if _go(view, memory, out, memory.scout_id, target.x, target.y):
		memory.scout_picked[next] = view.tick
		memory.scout_waypoint += 1


## The ramp whose top the scout visits next (ADR 0055 amendment R7): the nearest to `at` (tiles)
## whose top cell the player has not explored and that no leg of this trip was sent to, the lower
## ramp on a tie; -1 for none, and always on a flat map. A top the scout stands on is explored,
## because a unit on a ramp or above sees up, so each top is visited once.
@warning_ignore("integer_division")
func _next_top(view: PlayerView, memory: AiMemory, at: Vector2i) -> int:
	if not memory.relief_on():
		return -1
	var relief: ReliefFacts = memory.relief
	if memory.top_picked.size() != relief.ramp_count():
		memory.top_picked.resize(relief.ramp_count())
		memory.top_picked.fill(AiMemory.NONE)
	var best: int = -1
	var least: int = 0
	for ramp: int in relief.ramp_count():
		var top: int = relief.ramp_top[ramp]
		if memory.top_picked[ramp] >= memory.scout_trip_tick or view.is_explored(top):
			continue
		var gap: Vector2i = Vector2i(top % view.map_cols, top / view.map_cols) - at
		var near: int = gap.x * gap.x + gap.y * gap.y
		if best < 0 or near < least:
			best = ramp
			least = near
	return best


## Sends the scout home and marks the trip as over once it gets there. True when sent.
func _return(view: PlayerView, memory: AiMemory, out: Array[Command], home: Vector2i) -> bool:
	if not _go(view, memory, out, memory.scout_id, home.x, home.y):
		return false
	memory.scout_waypoint = AiMemory.NONE
	return true


## The unexplored sector, not yet picked on this trip, whose centre is nearest to `at`; a draw
## settles sectors at an equal distance. -1 for none.
func _nearest_unexplored(view: PlayerView, memory: AiMemory, rng: DetRandom, at: Vector2i) -> int:
	_tied.clear()
	var best: int = -1
	for sector: int in sector_count():
		if memory.scout_picked[sector] >= memory.scout_trip_tick:
			continue
		var centre: Vector2i = centre_of(view, sector)
		if view.is_explored(centre.y * view.map_cols + centre.x):
			continue
		var distance: int = _distance(centre, at)
		if best < 0 or distance < best:
			best = distance
			_tied.clear()
			_tied.append(sector)
		elif distance == best:
			_tied.append(sector)
	if _tied.is_empty():
		return -1
	if _tied.size() == 1:
		return _tied[0]
	draws += 1
	return _tied[rng.next_int(_tied.size())]


## Whether the scout may order anything now: budget left, the army goal holding at most one key
## (ADR 0030 section 4), and room for a key of its own.
func _may_go(memory: AiMemory) -> bool:
	return (
		memory.can_send()
		and memory.goal_keys_of(AiMemory.Owner.ARMY) <= 1
		and _free_keys(memory) > 0
	)


## Whether a trip to (`col`, `line`) fits the key rule, budget aside.
func _allowed(memory: AiMemory, col: int, line: int, move_class: int) -> bool:
	return (
		memory.goal_keys_of(AiMemory.Owner.ARMY) <= 1 and _key_room(memory, col, line, move_class)
	)


## One `MOVE` of unit `id` to tile (`col`, `line`), with the scout's goal key: only within the
## budget and the key rule. Releases the scout's old key and takes the new one. False, and nothing
## changed, when any of that fails.
func _go(
	view: PlayerView, memory: AiMemory, out: Array[Command], id: int, col: int, line: int
) -> bool:
	var row: int = view.row_of(id)
	if row < 0 or not memory.can_send():
		return false
	var move_class: int = AiMemory.class_of(view, view.row_type(row))
	if not _allowed(memory, col, line, move_class):
		return false
	_drop_key(memory)
	memory.add_goal_key(col, line, move_class, AiMemory.Owner.SCOUT)
	memory.spent()
	out.append(
		Command.move(
			view.player,
			PackedInt32Array([id]),
			col * PlayerView.MILLI_PER_TILE + PlayerView.TILE_CENTRE,
			line * PlayerView.MILLI_PER_TILE + PlayerView.TILE_CENTRE
		)
	)
	return true


## Whether the key (`col`, `line`, `move_class`) is live or fits once the scout's own is released.
func _key_room(memory: AiMemory, col: int, line: int, move_class: int) -> bool:
	for at: int in memory.goal_keys():
		if (
			memory.goal_x[at] == col
			and memory.goal_y[at] == line
			and memory.goal_class[at] == move_class
		):
			return true
	return _free_keys(memory) > 0


## The keys that fit under the cap once the scout's own key (when only it uses it) is released.
func _free_keys(memory: AiMemory) -> int:
	var live: int = memory.goal_keys()
	for mask: int in memory.goal_owner:
		if mask == 1 << AiMemory.Owner.SCOUT:
			live -= 1
	return memory.goal_keys_max - live


## Releases the scout's goal key, if it holds one.
func _drop_key(memory: AiMemory) -> void:
	for at: int in range(memory.goal_keys() - 1, -1, -1):
		if memory.goal_owner[at] & (1 << AiMemory.Owner.SCOUT) != 0:
			memory.release_goal_key(at, AiMemory.Owner.SCOUT)


## The trip is over: the scout is lost or home, its key is free and it is no one's scout.
func _end(memory: AiMemory) -> void:
	_drop_key(memory)
	memory.scout_id = AiMemory.NONE
	memory.scout_waypoint = 0
	memory.scout_hp = AiMemory.NONE


## The sector grid of this map, and the memory's arrays sized to it and to the view's types.
func _fit(view: PlayerView, memory: AiMemory) -> void:
	if view.map_cols != _map_cols or view.map_rows != _map_rows or sector_side == 0:
		_map_cols = view.map_cols
		_map_rows = view.map_rows
		var side: int = sector_tiles
		var longest: int = maxi(maxi(_map_cols, _map_rows), 1)
		while side < longest and _blocks(side) > sectors_max:
			side += 1
		sector_side = side
		sector_cols = _span(_map_cols, side)
		sector_rows = _span(_map_rows, side)
	memory.sector_side = sector_side
	memory.sector_cols = sector_cols
	var size: int = maxi(sectors_max, sector_count())
	if memory.sector_own.size() != size:
		memory.sector_own.resize(size)
		memory.sector_enemy.resize(size)
	if memory.scout_picked.size() != size:
		memory.scout_picked.resize(size)
		memory.scout_picked.fill(AiMemory.NONE)
	if memory.search_skipped.size() != size:
		memory.search_skipped.resize(size)
	if memory.search_done.size() != size:
		memory.search_done.resize(size)
	if memory.search_swept.size() != size:
		memory.search_swept.resize(size)
	var types: int = view.type_cost.size()
	if memory.seen_count.size() != types:
		memory.seen_count.resize(types)
		memory.seen_first_tick.resize(types)
		memory.seen_last_tick.resize(types)
		memory.seen_count.fill(0)
		memory.seen_first_tick.fill(AiMemory.NONE)
		memory.seen_last_tick.fill(AiMemory.NONE)
	if _counts.size() != types:
		_counts.resize(types)
		_seen_now.resize(types)
	if _combat.size() != types:
		_combat.resize(types)
		_air.resize(types)
		for type: int in types:
			_combat[type] = 1 if DummyDefence.is_combat(view, type) else 0
			_air[type] = _air_bits(view, type)


## The `_air` bits of `type`: its layer and whether its weapon may hit the air layers.
static func _air_bits(view: PlayerView, type: int) -> int:
	var bits: int = 0
	var layer: int = _entry(view.type_layer_bit, type)
	if layer == PlayerView.Layer.AIR:
		bits |= AIR_BIT
	elif layer == PlayerView.Layer.LOW_AIR:
		bits |= LOW_BIT
	if AiEnemyScan.hit_mask(view, type) & (PlayerView.Layer.AIR | PlayerView.Layer.LOW_AIR) != 0:
		bits |= AA_BIT
	return bits


func _blocks(side: int) -> int:
	return _span(_map_cols, side) * _span(_map_rows, side)


@warning_ignore("integer_division")
static func _span(tiles: int, side: int) -> int:
	return (maxi(tiles, 1) + side - 1) / side


## The centre tile of `sector`, inside the map.
@warning_ignore("integer_division")
func centre_of(view: PlayerView, sector: int) -> Vector2i:
	var col: int = sector % sector_cols * sector_side + sector_side / 2
	var line: int = sector / sector_cols * sector_side + sector_side / 2
	return Vector2i(mini(col, view.map_cols - 1), mini(line, view.map_rows - 1))


## The tile of a position in milli-tiles.
@warning_ignore("integer_division")
static func _tile(pos: Vector2i) -> Vector2i:
	var per: int = PlayerView.MILLI_PER_TILE
	return Vector2i(maxi(pos.x, 0) / per, maxi(pos.y, 0) / per)


## The tile of a point in milli-tiles (public for the other managers).
static func tile_of(pos: Vector2i) -> Vector2i:
	return _tile(pos)


## The squared distance of two points (public for the other managers).
static func distance2(a: Vector2i, b: Vector2i) -> int:
	return _distance(a, b)


## Whether `type` produces a tab (a building with a queue).
static func is_producer(view: PlayerView, type: int) -> bool:
	var tab: int = (
		view.type_produces[type] if type >= 0 and type < view.type_produces.size() else -1
	)
	return tab >= 0 and tab < PlayerView.TABS


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)


## The row's army value: its type's cost scaled by its hit points.
static func value_of(view: PlayerView, row: int) -> int:
	return value_at(view, view.row_type(row), view.row_hp(row))


## The value of a `type` at `hp` hit points: its cost scaled by hp over its max hp.
static func value_at(view: PlayerView, type: int, hp: int) -> int:
	var cost: int = _entry(view.type_cost, type)
	var max_hp: int = _entry(view.type_max_hp, type)
	if max_hp <= 0:
		return cost
	return cost * clampi(hp, 0, max_hp) / max_hp


static func _entry(table: PackedInt32Array, index: int) -> int:
	return table[index] if index >= 0 and index < table.size() else 0
