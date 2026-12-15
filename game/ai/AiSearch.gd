class_name AiSearch
extends RefCounted
## The close-out search (plan row P250c): once no enemy producer is seen or remembered and the
## mirror estimate of the enemy Headquarters has been explored, the base estimate moves on to the
## sector of the enemy half, nearest to that point, whose centre the player has not explored, so the
## wave walks on and looks. A remembered building that died out of sight stays remembered until the
## spot is seen again (`LastSeen`), so the visit also clears it. Reads only `PlayerView.is_explored`
## and the sector grid of `AiIntel`; no Command and no draw.
##
## Both seats choose mirrored sectors: halves and distances compare the true sector centres in
## doubled tile units (the integer goal tile is only where the wave walks), and a tie goes to the
## sector with the lower offset from the mirror point, taken toward the own side, a rule the point
## mirror keeps. A sector the wave has not explored after `hold_ticks` of marching since the pick
## (unreachable, or the wave is elsewhere) is skipped for good: the clock runs only while the wave
## squad is out. 0 = off.
##
## The re-sweep (plan row P866, ADR 0063 section 11): once an enemy HQ vehicle has been seen and its
## last seen tile looked at (`AiMemory.vehicle_tick` set, `vehicle_id` cleared by `AiIntel`), and no
## unexplored sector is left to search (or the level does not search), the goal is the sector of the
## whole map, explored or not, not yet swept in this round, whose true centre is nearest that tile;
## the same tie key, taken from that tile toward the mirror point, with its parts swapped for the
## seat whose enemy lies to the west on a transpose map (AiEconomy's reflect), so both seats sweep
## mirrored sectors on either symmetry. A sector is swept when an own row comes within
## `visit_tiles` of its centre (`AiMemory.sweep_visited`) or the wave has marched `sweep_hold_ticks`
## since the pick; all swept starts a new round. `visit_tiles` 0 = no re-sweep.
##
## Close-out on generated maps (the lead's row after the generated sweep 49512552123, where 7 of 16
## unfinished timeouts left a producer the winner had neither seen nor remembered):
## - `explored_percent` above 0: a sector is searched once that percent of its cells is explored,
##   not when its centre is. Explored cells never turn back, so each sector's cells are counted at
##   the AI's own cadence until it is done (`AiMemory.search_done`), then never again: at most one
##   sector's cells (`sector_side`², 64 on the shipped side) per INTEL think while one is held; a
##   pick counts each sector not yet done once more (event cadence), and its reach walk another
##   `sector_side`² at most, so up to two such passes a sector when the enemy half is spent. The
##   wave walks to the sector's unexplored cell nearest its current goal that the Headquarters'
##   ground reaches (`ReliefFacts.ground`, the static labels made once per match; on a flat map
##   every cell counts), the tie going to the cell with the lower offset from that goal taken
##   toward the enemy (the key `_pick` uses, which the point mirror keeps); a sector with no such
##   cell is given up at once. The enemy half first, then the own half.
## - `stale_ticks` above 0: once nothing is left to search and no enemy row has been seen for that
##   many ticks, the re-sweep above runs from the mirror point without a seen HQ vehicle, so a
##   building put up in fog after its sector was explored is found.

## Copied from the level when the manager is made.
var hold_ticks: int = 0
## Copied from the level (P866): the re-sweep's reach in tiles (0 = off) and its hold.
var visit_tiles: int = 0
var sweep_hold_ticks: int = 0
## Copied from the level (close-out row): the explored share that marks a sector searched (0: its
## centre, P250c) and the ticks without an enemy sighting that start the re-sweep (0: never).
var explored_percent: int = 0
var stale_ticks: int = 0
## Search goals picked over the match, for the suites, and re-sweep goals among them.
var picks: int = 0
var sweeps: int = 0


static func create(level: AiDifficultyDef) -> AiSearch:
	var search: AiSearch = AiSearch.new()
	search.hold_ticks = maxi(level.search_hold_ticks, 0)
	search.visit_tiles = maxi(level.search_visit_tiles, 0)
	search.sweep_hold_ticks = maxi(level.sweep_hold_ticks, 0)
	search.explored_percent = clampi(level.search_explored_percent, 0, 100)
	search.stale_ticks = maxi(level.search_stale_ticks, 0)
	return search


## The tile the base estimate takes in place of the mirror estimate, (-1, -1) for "keep the mirror".
func target(view: PlayerView, memory: AiMemory, home: Vector2i, intel: AiIntel) -> Vector2i:
	if home.x < 0 or intel.sector_side < 1:
		return Vector2i(-1, -1)
	var mirror: Vector2i = AiMemory.mirror(home, view.map_cols, view.map_rows, view.map_symmetry)
	var marching: bool = (
		memory.squad_role.size() > AiArmy.WAVE
		and memory.squad_role[AiArmy.WAVE] != AiMemory.NONE
		and memory.squad_state[AiArmy.WAVE] == AiMemory.SquadState.WAVE
	)
	var mirror_explored: bool = view.is_explored(mirror.y * view.map_cols + mirror.x)
	if hold_ticks > 0 and mirror_explored:
		var goal: Vector2i = _search(view, memory, home, mirror, intel, marching)
		if goal.x >= 0:
			memory.sweep_last = AiMemory.NONE  # No sweep this think: no gap on its hold.
			return goal
	if visit_tiles > 0 and memory.vehicle_tick != AiMemory.NONE:
		if memory.vehicle_id == AiMemory.NONE:
			var last: Vector2i = Vector2i(memory.vehicle_x, memory.vehicle_y)
			return _sweep(view, memory, home, mirror, last, intel, marching)
	if visit_tiles > 0 and stale_ticks > 0 and mirror_explored and _stale(view, memory):
		return _sweep(view, memory, home, mirror, mirror, intel, marching)
	# No sweep this think (the stale one waits while an enemy is seen): the held sector's hold
	# counts only the thinks that sweep, never the gap (lens 1, A1).
	memory.sweep_last = AiMemory.NONE
	return Vector2i(-1, -1)


## Whether no enemy row has been seen for `stale_ticks` (the newest `seen_last_tick` of any type;
## no type ever seen counts from tick 0, the match start). Only rows seen count, not remembered
## buildings: the re-sweep is for an enemy the AI has lost.
func _stale(view: PlayerView, memory: AiMemory) -> bool:
	var last: int = 0
	for tick: int in memory.seen_last_tick:
		last = maxi(last, tick)
	return view.tick - last >= stale_ticks


## The unexplored-sector search of P250c: the goal kept or picked, (-1, -1) when none is left.
func _search(
	view: PlayerView,
	memory: AiMemory,
	home: Vector2i,
	mirror: Vector2i,
	intel: AiIntel,
	marching: bool
) -> Vector2i:
	if marching and memory.search_last != AiMemory.NONE:
		memory.search_spent += maxi(view.tick - memory.search_last, 0)
	memory.search_last = view.tick
	var current: int = memory.search_sector
	if current >= 0:
		if not _searched(view, memory, intel, current):
			if memory.search_spent < hold_ticks:
				var at: Vector2i = _goal_in(view, memory, intel, current, mirror, home)
				if at.x >= 0:
					return at
			memory.search_skipped[current] = 1
		memory.search_sector = AiMemory.NONE
		memory.search_goal = AiMemory.NONE
	var best: int = _pick(view, memory, home, mirror, intel, true)
	if best < 0 and explored_percent > 0:
		best = _pick(view, memory, home, mirror, intel, false)  # The own half once the enemy's is done.
	if best < 0:
		return Vector2i(-1, -1)
	memory.search_sector = best
	memory.search_goal = AiMemory.NONE
	memory.search_spent = 0
	picks += 1
	return _goal_in(view, memory, intel, best, mirror, home)


## Whether `sector` is searched: its centre explored (`explored_percent` 0, P250c), else that
## percent of its cells, counted until it is done and then remembered (`AiMemory.search_done`).
func _searched(view: PlayerView, memory: AiMemory, intel: AiIntel, sector: int) -> bool:
	if explored_percent <= 0:
		var centre: Vector2i = intel.centre_of(view, sector)
		return view.is_explored(centre.y * view.map_cols + centre.x)
	if memory.search_done[sector] != 0:
		return true
	var rect: Rect2i = _rect(view, sector, intel)
	var explored: int = 0
	for line: int in range(rect.position.y, rect.end.y):
		for col: int in range(rect.position.x, rect.end.x):
			explored += int(view.is_explored(line * view.map_cols + col))
	if explored * 100 >= explored_percent * rect.get_area():
		memory.search_done[sector] = 1
		return true
	return false


## The cell the wave walks to in `sector`: its centre (`explored_percent` 0), else the goal already
## held while it is unexplored, else the unexplored cell the Headquarters' ground reaches nearest
## the base estimate the wave now marches on, ties to the lower offset taken toward the enemy (the
## `_pick` key). (-1, -1) when the sector has no such cell.
@warning_ignore("integer_division")
func _goal_in(
	view: PlayerView,
	memory: AiMemory,
	intel: AiIntel,
	sector: int,
	mirror: Vector2i,
	home: Vector2i
) -> Vector2i:
	if explored_percent <= 0:
		return intel.centre_of(view, sector)
	var cols: int = view.map_cols
	var held: int = memory.search_goal
	if held >= 0 and not view.is_explored(held):
		return Vector2i(held % cols, held / cols)
	var origin: Vector2i = Vector2i(memory.base_x, memory.base_y)
	if origin.x < 0:
		origin = mirror
	var away: Vector2i = Vector2i(signi(mirror.x - home.x), signi(mirror.y - home.y))
	var reflect: bool = _reflects(view, away)
	var rect: Rect2i = _rect(view, sector, intel)
	var best: int = AiMemory.NONE
	var best_distance: int = 0
	var best_key: Vector2i = Vector2i.ZERO
	for line: int in range(rect.position.y, rect.end.y):
		for col: int in range(rect.position.x, rect.end.x):
			var cell: int = line * cols + col
			if view.is_explored(cell) or not _reached(memory, cell):
				continue
			var at: Vector2i = Vector2i(col, line)
			var distance: int = AiIntel._distance(at, origin)
			var key: Vector2i = (at - origin) * away
			if reflect:
				key = Vector2i(key.y, key.x)
			if (
				best < 0
				or distance < best_distance
				or (distance == best_distance and _before(key, best_key))
			):
				best = cell
				best_distance = distance
				best_key = key
	memory.search_goal = best
	if best < 0:
		return Vector2i(-1, -1)
	return Vector2i(best % cols, best / cols)


## Whether the Headquarters' ground reaches `cell` (the static `ReliefFacts.ground`, made once per
## match; a flat map, or one with no facts yet, reaches every cell).
static func _reached(memory: AiMemory, cell: int) -> bool:
	var relief: ReliefFacts = memory.relief
	if relief == null or not relief.active or cell >= relief.ground.size():
		return true
	return relief.ground[cell] >= 0


## Whether `sector` has an unexplored cell the Headquarters' ground reaches.
func _any_reached(view: PlayerView, memory: AiMemory, intel: AiIntel, sector: int) -> bool:
	var rect: Rect2i = _rect(view, sector, intel)
	for line: int in range(rect.position.y, rect.end.y):
		for col: int in range(rect.position.x, rect.end.x):
			var cell: int = line * view.map_cols + col
			if not view.is_explored(cell) and _reached(memory, cell):
				return true
	return false


## The cells of `sector`: its rect on the map (a sector at the far edge may be cut short).
@warning_ignore("integer_division")
static func _rect(view: PlayerView, sector: int, intel: AiIntel) -> Rect2i:
	var side: int = intel.sector_side
	var col: int = sector % intel.sector_cols * side
	var line: int = sector / intel.sector_cols * side
	return Rect2i(col, line, mini(side, view.map_cols - col), mini(side, view.map_rows - line))


## The unsearched, not skipped sector on the enemy side (strictly nearer the mirror point than the
## own Headquarters; with `enemy_half` false, on either side) whose true centre is nearest the
## mirror point; -1 for none. With `explored_percent` above 0 a sector the Headquarters' ground
## does not reach in any unexplored cell is given up on the way (`_goal_in` would find none).
func _pick(
	view: PlayerView,
	memory: AiMemory,
	home: Vector2i,
	mirror: Vector2i,
	intel: AiIntel,
	enemy_half: bool
) -> int:
	var away: Vector2i = Vector2i(signi(mirror.x - home.x), signi(mirror.y - home.y))
	var reflect: bool = _reflects(view, away)
	var best: int = -1
	var best_distance: int = 0
	var best_key: Vector2i = Vector2i.ZERO
	for sector: int in mini(memory.search_skipped.size(), intel.sector_count()):
		if memory.search_skipped[sector] != 0 or _searched(view, memory, intel, sector):
			continue
		var doubled: Vector2i = _doubled(view, sector, intel)
		var distance: int = AiIntel._distance(doubled, 2 * mirror)
		if enemy_half and distance >= AiIntel._distance(doubled, 2 * home):
			continue
		if explored_percent > 0 and not _any_reached(view, memory, intel, sector):
			memory.search_skipped[sector] = 1  # No unexplored cell the ground reaches: given up.
			continue
		var key: Vector2i = (doubled - 2 * mirror) * away
		if reflect:
			key = Vector2i(key.y, key.x)
		if (
			best < 0
			or distance < best_distance
			or (distance == best_distance and _before(key, best_key))
		):
			best = sector
			best_distance = distance
			best_key = key
	return best


## The re-sweep's goal (P866): the sector kept until it is swept, else the next unswept sector
## nearest `last` (the vehicle's last seen tile, or the mirror point for a stale close-out); all
## swept starts a new round. (-1, -1) for a map with no
## sector.
func _sweep(
	view: PlayerView,
	memory: AiMemory,
	home: Vector2i,
	mirror: Vector2i,
	last: Vector2i,
	intel: AiIntel,
	marching: bool
) -> Vector2i:
	if marching and memory.sweep_last != AiMemory.NONE:
		memory.sweep_spent += maxi(view.tick - memory.sweep_last, 0)
	memory.sweep_last = view.tick
	var current: int = memory.sweep_sector
	if current >= 0:
		var held: bool = sweep_hold_ticks <= 0 or memory.sweep_spent < sweep_hold_ticks
		if memory.sweep_visited == 0 and held:
			return intel.centre_of(view, current)
		memory.search_swept[current] = 1
		memory.sweep_sector = AiMemory.NONE
	var best: int = _pick_sweep(view, memory, home, mirror, last, intel)
	if best < 0:
		memory.search_swept.fill(0)  # A new round.
		best = _pick_sweep(view, memory, home, mirror, last, intel)
	if best < 0:
		return Vector2i(-1, -1)
	memory.sweep_sector = best
	memory.sweep_spent = 0
	memory.sweep_visited = 0
	picks += 1
	sweeps += 1
	return intel.centre_of(view, best)


## The sector not swept in this round whose true centre is nearest `last`, the tie key taken from
## `last` toward the mirror point and reflected on a transpose map for the seat whose enemy lies to
## the west (`away.x` < 0), as `AiEconomy._orient` reflects; -1 for none.
func _pick_sweep(
	view: PlayerView,
	memory: AiMemory,
	home: Vector2i,
	mirror: Vector2i,
	last: Vector2i,
	intel: AiIntel
) -> int:
	var away: Vector2i = Vector2i(signi(mirror.x - home.x), signi(mirror.y - home.y))
	var reflect: bool = _reflects(view, away)
	var best: int = -1
	var best_distance: int = 0
	var best_key: Vector2i = Vector2i.ZERO
	for sector: int in mini(memory.search_swept.size(), intel.sector_count()):
		if memory.search_swept[sector] != 0:
			continue
		var doubled: Vector2i = _doubled(view, sector, intel)
		var distance: int = AiIntel._distance(doubled, 2 * last)
		var key: Vector2i = (doubled - 2 * last) * away
		if reflect:
			key = Vector2i(key.y, key.x)
		if (
			best < 0
			or distance < best_distance
			or (distance == best_distance and _before(key, best_key))
		):
			best = sector
			best_distance = distance
			best_key = key
	return best


## The true centre of `sector` in doubled tile units (an even side has no centre tile).
@warning_ignore("integer_division")
static func _doubled(view: PlayerView, sector: int, intel: AiIntel) -> Vector2i:
	var side: int = intel.sector_side
	var origin_col: int = sector % intel.sector_cols * side
	var origin_line: int = sector / intel.sector_cols * side
	return Vector2i(
		2 * origin_col + mini(side, view.map_cols - origin_col) - 1,
		2 * origin_line + mini(side, view.map_rows - origin_line) - 1
	)


## Whether a tie key taken toward the enemy (`away`) is reflected (its parts swapped) for this seat:
## on a square transpose map for the seat whose enemy lies to the west, as `AiEconomy._orient`
## reflects, so both seats break a tie on mirrored cells (lens 2: the transpose mirror maps x to
## y, and `_before` compares x first).
static func _reflects(view: PlayerView, away: Vector2i) -> bool:
	return (
		view.map_symmetry == MapRelief.SYM_TRANSPOSE
		and view.map_cols == view.map_rows
		and away.x < 0
	)


static func _before(key: Vector2i, other: Vector2i) -> bool:
	return key.x < other.x or (key.x == other.x and key.y < other.y)
