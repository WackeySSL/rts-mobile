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

## Copied from the level when the manager is made.
var hold_ticks: int = 0
## Copied from the level (P866): the re-sweep's reach in tiles (0 = off) and its hold.
var visit_tiles: int = 0
var sweep_hold_ticks: int = 0
## Search goals picked over the match, for the suites, and re-sweep goals among them.
var picks: int = 0
var sweeps: int = 0


static func create(level: AiDifficultyDef) -> AiSearch:
	var search: AiSearch = AiSearch.new()
	search.hold_ticks = maxi(level.search_hold_ticks, 0)
	search.visit_tiles = maxi(level.search_visit_tiles, 0)
	search.sweep_hold_ticks = maxi(level.sweep_hold_ticks, 0)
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
	if hold_ticks > 0 and view.is_explored(mirror.y * view.map_cols + mirror.x):
		var goal: Vector2i = _search(view, memory, home, mirror, intel, marching)
		if goal.x >= 0:
			return goal
	if visit_tiles > 0 and memory.vehicle_tick != AiMemory.NONE:
		if memory.vehicle_id == AiMemory.NONE:
			return _sweep(view, memory, home, mirror, intel, marching)
	return Vector2i(-1, -1)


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
		var at: Vector2i = intel.centre_of(view, current)
		if not view.is_explored(at.y * view.map_cols + at.x):
			if memory.search_spent < hold_ticks:
				return at
			memory.search_skipped[current] = 1
		memory.search_sector = AiMemory.NONE
	var best: int = _pick(view, memory, home, mirror, intel)
	if best < 0:
		return Vector2i(-1, -1)
	memory.search_sector = best
	memory.search_spent = 0
	picks += 1
	return intel.centre_of(view, best)


## The unexplored, not skipped sector on the enemy side (strictly nearer the mirror point than the
## own Headquarters) whose true centre is nearest the mirror point; -1 for none.
func _pick(
	view: PlayerView, memory: AiMemory, home: Vector2i, mirror: Vector2i, intel: AiIntel
) -> int:
	var away: Vector2i = Vector2i(signi(mirror.x - home.x), signi(mirror.y - home.y))
	var best: int = -1
	var best_distance: int = 0
	var best_key: Vector2i = Vector2i.ZERO
	for sector: int in mini(memory.search_skipped.size(), intel.sector_count()):
		if memory.search_skipped[sector] != 0:
			continue
		var tile: Vector2i = intel.centre_of(view, sector)
		if view.is_explored(tile.y * view.map_cols + tile.x):
			continue
		var doubled: Vector2i = _doubled(view, sector, intel)
		var distance: int = AiIntel._distance(doubled, 2 * mirror)
		if distance >= AiIntel._distance(doubled, 2 * home):
			continue
		var key: Vector2i = (doubled - 2 * mirror) * away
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
## nearest the vehicle's last seen tile; all swept starts a new round. (-1, -1) for a map with no
## sector.
func _sweep(
	view: PlayerView,
	memory: AiMemory,
	home: Vector2i,
	mirror: Vector2i,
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
	var last: Vector2i = Vector2i(memory.vehicle_x, memory.vehicle_y)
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
	var reflect: bool = (
		view.map_symmetry == MapRelief.SYM_TRANSPOSE
		and view.map_cols == view.map_rows
		and away.x < 0
	)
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


static func _before(key: Vector2i, other: Vector2i) -> bool:
	return key.x < other.x or (key.x == other.x and key.y < other.y)
