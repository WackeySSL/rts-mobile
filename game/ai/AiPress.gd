class_name AiPress
extends RefCounted
## The press of a wave (review row AI2a): a wave keeps going instead of being pulled home for the
## value it lost since the launch; only a collapse pulls it home. The trade is the enemy value the
## wave has killed against the own value it has lost, both since the launch:
## - lost: the launch value less the wave's value now (`AiArmy`'s tally, cost scaled by hp);
## - killed: an APPROXIMATION from the view alone (no sim counter, no unseen information). Every
##   ARMY think the press watches the seen enemy combat units and armed buildings within the
##   defence radius of the wave's centre (id, type, last point, value). A watched row the view no
##   longer shows counts as killed only when an own wave unit now stands close enough to its last
##   point that the row could not have left that unit's sight since: the unit's sight less
##   `sight_margin` (a cell's edge and the fog's refresh period) and less the row's speed times the
##   ticks since it was watched; and not when the unit stands low and the point is high ground it
##   cannot see: a low unit sees high ground only within `PlayerView.sight_up_tiles` tiles (ADR 0055
##   section 4 and its amendment of 2026-12-16; the fog's rule). A row that walked out of sight, or
##   whose watchers moved away or died, is not counted. Known overcount: a squad that boards a
##   carrier stops being a row and counts as killed. The estimate can still be wrong at the edges;
##   the review row asks for a sim counter if the balance run shows the press misfiring.
## The wave is winning while killed x 100 >= lost x `trade_percent`. With the press on, `AiArmy`
## drops P180's retreat tests (winning or not) and pulls the wave home only on a collapse: its
## value under `collapse_percent` of the launch value, or the seen enemy value near it over
## `collapse_ratio_percent` of its own while it is not winning. Off (Easy, the frozen files) while
## `trade_percent` is 0: P180's retreat tests stay. Ints only, no draws, nothing sent; the watch
## lists are reused (a count, not cleared). The count and the watch run after the pull-back and
## recall reads (`AiArmy._fight`), and every wave unit a gone row is checked against and every row
## the watch scans is one of the army's tests (`AiArmy.tests_max`), so they never starve them.

## Copied from the level.
var trade_percent: int = 0
var collapse_percent: int = 0
var collapse_ratio: int = 0
var sight_margin: int = 0
## Over the match, for the suites: watched rows counted as killed, and waves the press kept out
## that P180's retreat tests would have pulled home (once a wave).
var kills: int = 0
var held: int = 0


static func create(level: AiDifficultyDef) -> AiPress:
	var press: AiPress = AiPress.new()
	press.trade_percent = maxi(level.press_trade_percent, 0)
	press.collapse_percent = clampi(level.collapse_percent, 0, 100)
	press.collapse_ratio = maxi(level.collapse_ratio_percent, 0)
	press.sight_margin = maxi(level.press_sight_margin_milli, 0)
	return press


func on() -> bool:
	return trade_percent > 0


## A launch (or a wave that ended): the trade starts at zero and nothing is watched.
static func reset(memory: AiMemory) -> void:
	memory.wave_killed_value = 0
	memory.wave_held = 0
	memory.watch_tick = AiMemory.NONE
	memory.watch_count = 0


## A pull-back of P180's retreat tests that the press held off: counted once a wave.
func hold(memory: AiMemory) -> void:
	if memory.wave_held == 0:
		memory.wave_held = 1
		held += 1


## The ARMY think of `army`'s wave in the field centred on `at` (milli-tiles), run after the
## wave's pull-back and recall reads: counts the watched rows that are gone where the wave still
## sees, then watches the seen enemy combat units and armed buildings within the defence radius of
## it now. Each wave unit a gone row is checked against, and each row the watch scans, is one of
## the army's tests; a count or a scan cut by the cap counts or watches fewer rows (a row not
## checked is not counted as killed).
func track(army: AiArmy, view: PlayerView, memory: AiMemory, at: Vector2i) -> void:
	if not on():
		return
	if memory.watch_tick != AiMemory.NONE:
		var elapsed: int = maxi(view.tick - memory.watch_tick, 0)
		for slot: int in mini(memory.watch_count, memory.watch_id.size()):
			if army.tests >= army.tests_max:
				break
			if view.row_of(memory.watch_id[slot]) >= 0:
				continue
			var last: Vector2i = Vector2i(memory.watch_x[slot], memory.watch_y[slot])
			var travel: int = _travel(view, memory.watch_type[slot], elapsed)
			if _seen_spot(army, view, memory, last, sight_margin + travel, travel > 0):
				memory.wave_killed_value += memory.watch_value[slot]
				kills += 1
	memory.watch_count = 0
	_watch(army, view, memory, memory.seen_unit_id, at, false)
	_watch(army, view, memory, memory.seen_site_id, at, true)
	memory.watch_tick = view.tick


## Whether the wave is winning the trade: what it killed against what it lost since the launch
## (`lost`, the launch value less its value now).
func winning(memory: AiMemory, lost: int) -> bool:
	return memory.wave_killed_value * 100 >= maxi(lost, 0) * trade_percent


## Whether the wave collapsed: its value under `collapse_percent` of the launch value, or the seen
## enemy value `near` it over `collapse_ratio` percent of its own while it is not winning.
func collapsed(memory: AiMemory, value: int, launch: int, near: int) -> bool:
	if collapse_percent > 0 and value * 100 < launch * collapse_percent:
		return true
	if collapse_ratio > 0 and near * 100 > value * collapse_ratio:
		return not winning(memory, launch - value)
	return false


## Watches the rows of `list` (ids) seen within the defence radius of `at`: a building only when
## armed. The memory's lists grow to the most rows ever watched and are reused after that.
func _watch(
	army: AiArmy,
	view: PlayerView,
	memory: AiMemory,
	list: PackedInt32Array,
	at: Vector2i,
	sites: bool
) -> void:
	var radius: int = army.defend_radius
	for id: int in list:
		if army.tests >= army.tests_max:
			return
		var row: int = view.row_of(id)
		if row < 0 or (sites and not AiEnemyScan.armed(view, row)):
			continue
		var pos: Vector2i = view.row_pos(row)
		var gap: Vector2i = pos - at
		if absi(gap.x) > radius or absi(gap.y) > radius:
			continue
		army.tests += 1
		if gap.x * gap.x + gap.y * gap.y > radius * radius:
			continue
		var type: int = view.row_type(row)
		var slot: int = memory.watch_count
		if slot >= memory.watch_id.size():
			memory.watch_id.resize(slot + 1)
			memory.watch_type.resize(slot + 1)
			memory.watch_x.resize(slot + 1)
			memory.watch_y.resize(slot + 1)
			memory.watch_value.resize(slot + 1)
		memory.watch_id[slot] = id
		memory.watch_type[slot] = type
		memory.watch_x[slot] = pos.x
		memory.watch_y[slot] = pos.y
		memory.watch_value[slot] = AiIntel.value_at(view, type, view.row_hp(row))
		memory.watch_count = slot + 1


## The farthest a row of `type` can have moved in `ticks` (milli-tiles).
static func _travel(view: PlayerView, type: int, ticks: int) -> int:
	var speed: int = view.type_speed[type] if type >= 0 and type < view.type_speed.size() else 0
	return maxi(speed, 0) * ticks


## Whether an own wave unit stands within its sight, less `margin`, of `spot` (milli-tiles), and
## can see that spot's height: a unit on low ground sees high ground only within
## `view.sight_up_tiles` tiles of it (ADR 0055 section 4, amended 2026-12-16), taken less `margin`
## as the sight is: the row may have moved that far inside the plateau, and the fog counts cells
## where this counts points. A row that may have `moved` since it was watched may have stepped up
## onto the plateau from a ramp, so then any spot that is not low ground counts as high, and a low
## unit does not see a spot on a ramp at all (the row may be anywhere up there). Each unit checked
## is one of the army's tests; the cap ends the check unseen.
func _seen_spot(
	army: AiArmy, view: PlayerView, memory: AiMemory, spot: Vector2i, margin: int, moved: bool
) -> bool:
	var spot_high: bool = memory.relief_on() and _high(view, memory, spot, moved)
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = view.row_of(memory.member_id[at])
		if row < 0:
			continue
		if army.tests >= army.tests_max:
			return false
		army.tests += 1
		var type: int = view.row_type(row)
		var sight: int = view.type_sight[type] if type >= 0 and type < view.type_sight.size() else 0
		var reach: int = sight - margin
		if reach <= 0:
			continue
		var pos: Vector2i = view.row_pos(row)
		if spot_high and not _high(view, memory, pos, false):
			if not _high(view, memory, spot, false) or not _within_up(view, pos, spot, margin):
				continue
		var gap: Vector2i = pos - spot
		if gap.x * gap.x + gap.y * gap.y <= reach * reach:
			return true
	return false


## Whether the cell of `pos` (milli-tiles) is high ground or a cliff (`AiMemory.relief`); with
## `any`, whether it is anything but low ground (a ramp too).
static func _high(view: PlayerView, memory: AiMemory, pos: Vector2i, any: bool) -> bool:
	var tile: Vector2i = AiIntel.tile_of(pos)
	var level: int = memory.relief.level_at(tile.y * view.map_cols + tile.x)
	if any:
		return level != MapRelief.LOW
	return level == MapRelief.HIGH or level == MapRelief.CLIFF


## Whether `pos` lies within the reach of a low unit's sight up of `spot` (milli-tiles): the
## view's `sight_up_tiles` less `margin`, 0 or less for none (the rule off, or no room left).
static func _within_up(view: PlayerView, pos: Vector2i, spot: Vector2i, margin: int) -> bool:
	var reach: int = maxi(view.sight_up_tiles, 0) * PlayerView.MILLI_PER_TILE - margin
	if reach <= 0:
		return false
	var gap: Vector2i = pos - spot
	return gap.x * gap.x + gap.y * gap.y <= reach * reach
