class_name AiPress
extends RefCounted
## The press of a wave (review row AI2a): a wave that is winning the trade keeps going instead of
## being pulled home for the value it lost since the launch. The trade is the enemy value the wave
## has killed against the own value it has lost, both since the launch:
## - lost: the launch value less the wave's value now (`AiArmy`'s tally, cost scaled by hp);
## - killed: an approximation from the view alone (no sim counter, no unseen information). Every
##   ARMY think the press watches the seen enemy combat units and armed buildings within the
##   defence radius of the wave's centre (id, type, last point, value). A watched row the view no
##   longer shows counts as killed only when an own wave unit now stands close enough to its last
##   point that the row could not have left that unit's sight since (the unit's sight, less the
##   row's speed times the ticks since it was watched). A row that walked or drove out of sight is
##   therefore never counted, and neither is one whose watchers moved away or died.
## The wave is winning while killed x 100 >= lost x `trade_percent`. With the press on, `AiArmy`
## pulls the wave home only on a collapse: its value under `collapse_percent` of the launch value,
## or the seen enemy value near it over `collapse_ratio_percent` of its own while it is not
## winning. Off (Easy, the frozen files) while `trade_percent` is 0: the retreat tests of
## P180 stay. Ints only, no draws, nothing sent.

## Copied from the level.
var trade_percent: int = 0
var collapse_percent: int = 0
var collapse_ratio: int = 0
## Over the match, for the suites: watched rows counted as killed, and the pull-backs of P180's
## retreat tests that the press held off.
var kills: int = 0
var held: int = 0


static func create(level: AiDifficultyDef) -> AiPress:
	var press: AiPress = AiPress.new()
	press.trade_percent = maxi(level.press_trade_percent, 0)
	press.collapse_percent = clampi(level.collapse_percent, 0, 100)
	press.collapse_ratio = maxi(level.collapse_ratio_percent, 0)
	return press


func on() -> bool:
	return trade_percent > 0


## A launch: the trade starts at zero and nothing is watched.
static func reset(memory: AiMemory) -> void:
	memory.wave_killed_value = 0
	memory.watch_tick = AiMemory.NONE
	memory.watch_id.clear()
	memory.watch_type.clear()
	memory.watch_x.clear()
	memory.watch_y.clear()
	memory.watch_value.clear()


## The ARMY think of a wave in the field centred on `at` (milli-tiles) with defence radius
## `radius`: counts the watched rows that are gone where the wave still sees, then watches the
## seen enemy combat units and armed buildings near it now.
func track(view: PlayerView, memory: AiMemory, at: Vector2i, radius: int) -> void:
	if not on():
		return
	if memory.watch_tick != AiMemory.NONE:
		var elapsed: int = maxi(view.tick - memory.watch_tick, 0)
		for slot: int in memory.watch_id.size():
			if view.row_of(memory.watch_id[slot]) >= 0:
				continue
			var last: Vector2i = Vector2i(memory.watch_x[slot], memory.watch_y[slot])
			if _seen_spot(view, memory, last, _travel(view, memory.watch_type[slot], elapsed)):
				memory.wave_killed_value += memory.watch_value[slot]
				kills += 1
	memory.watch_id.clear()
	memory.watch_type.clear()
	memory.watch_x.clear()
	memory.watch_y.clear()
	memory.watch_value.clear()
	_watch(view, memory, memory.seen_unit_id, at, radius, false)
	_watch(view, memory, memory.seen_site_id, at, radius, true)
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


## Watches the rows of `list` (ids) seen within `radius` of `at`: a building only when armed.
func _watch(
	view: PlayerView,
	memory: AiMemory,
	list: PackedInt32Array,
	at: Vector2i,
	radius: int,
	sites: bool
) -> void:
	for id: int in list:
		var row: int = view.row_of(id)
		if row < 0 or (sites and not AiEnemyScan.armed(view, row)):
			continue
		var pos: Vector2i = view.row_pos(row)
		var gap: Vector2i = pos - at
		if absi(gap.x) > radius or absi(gap.y) > radius:
			continue
		if gap.x * gap.x + gap.y * gap.y > radius * radius:
			continue
		var type: int = view.row_type(row)
		memory.watch_id.append(id)
		memory.watch_type.append(type)
		memory.watch_x.append(pos.x)
		memory.watch_y.append(pos.y)
		memory.watch_value.append(AiIntel.value_at(view, type, view.row_hp(row)))


## The farthest a row of `type` can have moved in `ticks` (milli-tiles).
static func _travel(view: PlayerView, type: int, ticks: int) -> int:
	var speed: int = view.type_speed[type] if type >= 0 and type < view.type_speed.size() else 0
	return maxi(speed, 0) * ticks


## Whether an own wave unit stands within its sight, less `margin`, of `spot` (milli-tiles).
func _seen_spot(view: PlayerView, memory: AiMemory, spot: Vector2i, margin: int) -> bool:
	for at: int in memory.member_id.size():
		if memory.member_squad[at] != AiArmy.WAVE:
			continue
		var row: int = view.row_of(memory.member_id[at])
		if row < 0:
			continue
		var type: int = view.row_type(row)
		var sight: int = view.type_sight[type] if type >= 0 and type < view.type_sight.size() else 0
		var reach: int = sight - margin
		if reach <= 0:
			continue
		var gap: Vector2i = view.row_pos(row) - spot
		if gap.x * gap.x + gap.y * gap.y <= reach * reach:
			return true
	return false
