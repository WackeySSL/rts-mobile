class_name AiEconomy
extends RefCounted
## The opponent's economy manager (ADR 0030 sections 1, 4 and 6, plan row P176), slot ECONOMY. It
## reads the match only through the `PlayerView` and `AiMemory`, copies its def and level into ints,
## keeps no Resource and draws no random number (`run` keeps the managers' `rng` parameter). A run:
## `_take_census` (one pass over the rows; the AI places complete buildings through the queue),
## `_place` (a built head on a free slot of `PlacementSpiral`, a defence nearest the staging point),
## `_queue` (the next wish while a queue has room: a tanker, a step of the tier's order, then the
## loop; a consumer that would leave the surplus under `power_margin` gets a plant first).
## `AiMemory.reserve_credits` is what production must leave this think: what this run queued plus
## the price of the structure or tanker it keeps credits for (it waits for money, for room while the
## queue's head is still being built, or for its queued requirement). `mend` (ADR 0037 section 4,
## plan row P274) is called by `OpponentAi` after `AiProduction.run`, so it spends only what is left
## of the think's Command budget: it switches `MEND` on for a damaged own building while the credits
## left after the think's spending and the economy's hold are above `mend_floor` (a building of
## price 0, the Headquarters, goes on whatever they are). It never switches off: `Mend.run` skips a
## period it cannot pay and ends the repair at full hp. The census pass picks the candidates.
## Anti-air (ADR 0036 section 14, plan row P250): while `AiMemory.seen_air_peak` aircraft have been
## seen at once, a wish of the anti-air building comes first, one per `aa_per_seen_aircraft` of them
## up to `aa_max`, whenever it can be queued (the order's own steps give way only then).
## The tech gate (P250b): while the own army's value is under `tech_army_value_min`, the first
## missing order step that is a tech building (found by its role: pads, a research or flight
## producer, a map sweep) is not wished, and the steps after it wait for it; the anti-air wish and
## the loop go on.
## Production spends `maxi(view.credits - reserve_credits, 0)`. Every Command checks `can_send`,
## then `spent`.

## The faction index that matches no type (a roster without the Headquarters).
const _NO_FACTION: int = -2
## A type the roster lacks.
const _NONE: int = PlayerView.MISSING
## `Strike.Kind.REVEAL`, the map sweep of the space centre (a test pins it).
const _REVEAL_KIND: int = 3
## PROBE ONLY (P697g+h, never merged): provisional numbers that need Michael's yes (`_second_aim`).
const _SERVE_WALK: int = 80
const _SECOND_FIELD_MAX: int = 300

## Passes over the view's own rows the last run made (`OpponentAi` adds it to `work`).
var passes: int = 0
## `placement` calls of the last run (at most `place_tries_per_think`), and PLACE Commands sent.
var placement_tries: int = 0
var placed: int = 0

var _player: int = 0
var _hq_id: StringName = &""
var _harvester_id: StringName = &""
var _defence_id: StringName = &""
var _aa_id: StringName = &""
var _aa_per: int = 0
var _aa_max: int = 0
var _tech_min: int = 0
## Per type, 1 for a tech building, and the own army's value as of this run.
var _tech: PackedByteArray = PackedByteArray()
var _army_value: int = 0
## The most aircraft seen at once, as of this run (`AiMemory.seen_air_peak`).
var _air_peak: int = 0
var _steps: Array[StringName] = []
var _queue_target: int = 0
var _stride: int = 1
var _power_margin: int = 0
var _tries_max: int = 0
var _tankers_per_refinery: int = 0
var _refineries_max: int = 0
var _factories_max: int = 0
var _defences_max: int = 0
var _spiral: PackedInt32Array = PackedInt32Array()
## The dense fallback (P697b): every tile offset within the spiral's own reach (the stride times its
## outermost ring), ring by ring as `PlacementSpiral.cells` walks them, made once in `create`. It is
## tried only after the head has missed a full cycle of spiral slots (`_misses`), so a base the
## spiral serves (every authored map) never reaches it and plays as before; a generated base by a
## map corner, whose slots fall off the map or on rough ground, finds the nearest buildable tile.
## `_dense_resume` is where the next think's checks start, as `spiral_resume` for the spiral.
var _dense: PackedInt32Array = PackedInt32Array()
var _misses: int = 0
var _miss_head: int = -1
var _dense_resume: int = 0
## The base's layout, kept once found (`_orient`): the quarter turns (0 to 3, clockwise on the
## screen) of the spiral, found by the first PLACE, so that its first slots lie behind the base as
## seen from the enemy (-1: not yet), and the nearest explored own-kind ore cell to the
## Headquarters as a tile, looked for at each PLACE until found (-1: none seen yet).
var _turns: int = -1
## True on a transpose map for the seat whose enemy lies to the west (ADR 0055 section 8): its
## layout is the reflected one, the canonical offset transposed before the quarter turns, so that
## the two bases are exact mirror images of each other (a quarter turn is no reflection). Always
## false on a half turn map, where `_orient` leaves the frame as it was.
var _reflect: bool = false
var _ore: Vector2i = Vector2i(-1, -1)
## The slot order of a refinery head of type `_ore_head` (-1: not made yet), kept once made: it
## depends only on the head's footprint, `_ore` and `_turns`, which do not change.
var _ore_head: int = -1
var _ore_order: PackedInt32Array = PackedInt32Array()
## What `_ore_order` was ranked for besides the head (P697g): the aim and the buildings placed, so a
## new aim or a new building of the base (one can block a dock or the walk) ranks the slots again.
var _ore_aim: Vector2i = Vector2i(-1, -1)
var _ore_placed: int = -1
var _second_key: Vector3i = Vector3i(-1, -1, -1)
var _second: Vector2i = Vector2i(-1, -1)

## The types as indexes of the view's roster (MISSING: the roster lacks it), found on the first run
## (the rules never change in a match): the steps that a tab builds, the tanker, the defence and, of
## the player's own faction, the cheapest power plant, a refinery and a vehicle factory.
var _resolved: bool = false
var _order: PackedInt32Array = PackedInt32Array()
var _hq_type: int = _NONE
var _harvester_type: int = _NONE
var _defence_type: int = _NONE
var _power_type: int = _NONE
var _refinery_type: int = _NONE
var _factory_type: int = _NONE
var _aa_type: int = _NONE

## Read off the view by each run, used only inside it (`_have`: owned and queued per type).
var _owned: PackedInt32Array = PackedInt32Array()
var _have: PackedInt32Array = PackedInt32Array()
var _producers: PackedInt32Array = PackedInt32Array()
var _added: PackedInt32Array = PackedInt32Array()
var _refineries: int = 0
var _buildings: int = 0
var _units: int = 0
var _surplus: int = 0
var _anchor: Vector2i = Vector2i(-1, -1)
var _hold: int = 0
var _spent: int = 0
var _head_ready: bool = false
## Building repair: the level's thresholds (`mend_below_percent` 0 = never), and the rows the census
## found this run: complete buildings under the threshold with the switch off, ascending by row.
var _mend_below: int = 0
var _mend_floor: int = 0
var _mend_on: PackedInt32Array = PackedInt32Array()
## Whether the level uses the repair building (`repair_retreat_percent` above 0), P283.
var _repair_wanted: bool = false
## Spend priority (AI2d): the level's `rebuild_army_percent` (0 = rebuild at once) and
## `hold_order_only`; the most of each type owned at once so far (a step at or under it is a
## rebuild); the threat value the army keeps; whether this run's wish keeps its price on hold.
var _rebuild_percent: int = 0
var _hold_order_only: bool = false
var _peak: PackedInt32Array = PackedInt32Array()
var _threat_value: int = 0
var _keeps_hold: bool = true


## An economy for `player_id` on `def` at `level`, which it copies and does not keep.
static func create(def: OpponentDef, level: AiDifficultyDef, player_id: int) -> AiEconomy:
	var economy: AiEconomy = AiEconomy.new()
	var tier: int = clampi(level.build_order_tier, 0, OpponentDef.TIERS - 1)
	economy._player = player_id
	economy._hq_id = def.hq_type
	economy._harvester_id = def.harvester_type
	economy._defence_id = def.defence_type
	economy._aa_id = def.aa_type
	economy._aa_per = maxi(level.aa_per_seen_aircraft, 0)
	economy._aa_max = maxi(level.aa_max, 0)
	economy._tech_min = maxi(level.tech_army_value_min, 0)
	if tier < def.build_orders.size() and def.build_orders[tier] != null:
		economy._steps = def.build_orders[tier].steps.duplicate()
	if level.uses_strike == 0:
		while economy._steps.has(def.strike_type):
			economy._steps.erase(def.strike_type)
	economy._queue_target = def.queue_target
	economy._stride = maxi(def.place_stride_tiles, 1)
	economy._power_margin = def.power_margin
	economy._tries_max = maxi(def.place_tries_per_think, 0)
	economy._tankers_per_refinery = level.harvesters_per_refinery
	economy._refineries_max = level.refineries_max
	economy._factories_max = level.factories_max
	economy._defences_max = level.defences_max
	economy._mend_below = maxi(level.mend_below_percent, 0)
	economy._mend_floor = maxi(level.mend_floor, 0)
	economy._repair_wanted = level.repair_retreat_percent > 0
	economy._rebuild_percent = maxi(level.rebuild_army_percent, 0)
	economy._hold_order_only = level.hold_order_only > 0
	economy._spiral = PlacementSpiral.cells(def.spiral_slots)
	var reach: int = 0
	for value: int in economy._spiral:
		reach = maxi(reach, absi(value))
	reach *= economy._stride
	economy._dense = PlacementSpiral.cells((reach * 2 + 1) * (reach * 2 + 1) - 1)
	return economy


func run(view: PlayerView, memory: AiMemory, _rng: DetRandom, out: Array[Command]) -> void:
	passes = 0
	placement_tries = 0
	_hold = 0
	_spent = 0
	_mend_on.clear()
	_air_peak = memory.seen_air_peak
	_army_value = memory.army_value
	_threat_value = memory.threat_value
	_resolve(view)
	if not _take_census(view):
		memory.reserve_credits = memory.mine_reserve
		return
	_head_ready = view.structure_ready()
	if _head_ready:
		_place(view, memory, out)
	_queue(view, memory, out)
	memory.reserve_credits = _spent + _hold + memory.mine_reserve


## The types as indexes of the view's roster, once. A step the roster lacks, or no tab builds, is
## left out of the order.
func _resolve(view: PlayerView) -> void:
	if _resolved:
		return
	_resolved = true
	_hq_type = view.type_index_of(_hq_id)
	_harvester_type = view.type_index_of(_harvester_id)
	_defence_type = view.type_index_of(_defence_id)
	if _aa_per > 0 and _aa_id != &"":
		_aa_type = view.type_index_of(_aa_id)
	if _tech_min > 0:
		_find_tech(view)
	for id: StringName in _steps:
		var type: int = view.type_index_of(id)
		if type != _NONE and view.type_tab[type] >= 0:
			_order.append(type)
	var faction: int = view.type_faction[_hq_type] if _hq_type != _NONE else _NO_FACTION
	_add_repair_building(view, faction)
	var cheapest: int = 0
	for type: int in view.type_cost.size():
		if view.type_tab[type] != PlayerView.Tab.STRUCTURES or view.type_foot_w[type] <= 0:
			continue
		if view.type_faction[type] != faction:
			continue
		if view.type_power[type] > 0 and (_power_type == _NONE or view.type_cost[type] < cheapest):
			_power_type = type
			cheapest = view.type_cost[type]
		if view.is_refinery(type) and _refinery_type == _NONE:
			_refinery_type = type
		if view.type_produces[type] == PlayerView.Tab.VEHICLES and _factory_type == _NONE:
			_factory_type = type


## `_tech`: a building that produces the FLIGHT (an airfield) or RESEARCH tab, or sweeps the map.
func _find_tech(view: PlayerView) -> void:
	_tech.resize(view.type_cost.size())
	for type: int in _tech.size():
		var tab: int = view.type_produces[type]
		_tech[type] = int(
			(
				view.type_foot_w[type] > 0
				and (
					tab == PlayerView.Tab.FLIGHT
					or tab == PlayerView.Tab.RESEARCH
					or view.type_strike_kind[type] == _REVEAL_KIND
				)
			)
		)


## The faction's repair building (found by its role, so none before its art), put into the order
## right after the first step a vehicle tab builds on (the vehicle factory), else at its end, once.
func _add_repair_building(view: PlayerView, faction: int) -> void:
	if not _repair_wanted:
		return
	var repair: int = AiRepair.role_type_of(view, faction, true)
	if repair == _NONE or _order.has(repair):
		return
	var at: int = _order.size()
	for index: int in _order.size():
		if view.type_produces[_order[index]] == PlayerView.Tab.VEHICLES:
			at = index + 1
			break
	_order.insert(at, repair)


## One pass over the player's rows: the census of the header. False when there is nothing to do: the
## player has no queues in the view, or no building that produces a tab.
@warning_ignore("integer_division")
func _take_census(view: PlayerView) -> bool:
	var tabs: int = PlayerView.TABS
	if view.queue_count.size() < tabs:
		return false
	var types: int = view.type_cost.size()
	_owned = PackedInt32Array()
	_owned.resize(types)
	_producers = PackedInt32Array()
	_producers.resize(tabs)
	_added = PackedInt32Array()
	_added.resize(tabs)
	_refineries = 0
	_buildings = 0
	_units = 0
	_anchor = Vector2i(-1, -1)
	_surplus = view.power_made - view.power_used
	var producing: int = 0
	var hq_seen: bool = false
	var columns: Array[PackedInt32Array] = view.columns()
	var type_col: PackedInt32Array = columns[PlayerView.Column.TYPE]
	var hp_col: PackedInt32Array = columns[PlayerView.Column.HP]
	var left_col: PackedInt32Array = columns[PlayerView.Column.BUILD_LEFT]
	var max_hp: PackedInt32Array = view.type_max_hp
	var foot_w: PackedInt32Array = view.type_foot_w
	for row: int in view.own_rows:
		var type: int = type_col[row]
		_owned[type] += 1
		var wide: int = foot_w[type]
		if wide <= 0:
			_units += 1
			continue
		_buildings += 1
		if _mend_below > 0 and left_col[row] == 0 and hp_col[row] < max_hp[type]:
			if hp_col[row] * 100 < max_hp[type] * _mend_below and view.row_mend(row) == 0:
				# A building that holds captives is never mended (ADR 0056 section 11, P706b).
				if view.own_mission(view.row_id(row)) & PlayerView.MISSION_HOLDING == 0:
					_mend_on.append(row)
		var at: Vector2i = view.row_pos(row)
		if (type == _hq_type and not hq_seen) or _anchor.x < 0:
			hq_seen = hq_seen or type == _hq_type
			_anchor = Vector2i(
				(at.x - wide * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE,
				(at.y - view.type_foot_h[type] * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE
			)
		var tab: int = view.type_produces[type]
		if tab >= 0 and tab < tabs:
			_producers[tab] += 1
			producing += 1
		if view.is_refinery(type):
			_refineries += 1
	passes = 1
	if _rebuild_percent > 0:
		if _peak.size() != types:
			_peak.resize(types)
		for type: int in types:
			_peak[type] = maxi(_peak[type], _owned[type])
	_have = _owned.duplicate()
	for tab: int in tabs:
		for slot: int in view.queue_count[tab]:
			var type: int = view.queue_type[tab * view.queue_slots + slot]
			_have[type] += 1
			if tab == PlayerView.Tab.STRUCTURES:
				_surplus += view.type_power[type]
	return producing > 0


## PLACE for the built STRUCTURES head: at most `_tries_max` `placement` calls from the resume
## index of the memory, the first slot that answers OK wins and the next search starts at the
## first slot again; a search that finds none moves the resume index on by the calls made. Only
## after the head has missed a full cycle of slots does a think try the dense fallback instead
## (`_place_dense`, the same budget), so a base the spiral serves plays exactly as before.
func _place(view: PlayerView, memory: AiMemory, out: Array[Command]) -> void:
	var slots: int = _spiral.size() / 2
	if _anchor.x < 0 or slots == 0 or not memory.can_send():
		return
	var head: int = view.queue_type[PlayerView.Tab.STRUCTURES * view.queue_slots]
	if head != _miss_head:
		_miss_head = head
		_misses = 0
		_dense_resume = 0
	_orient(view, memory)
	if _misses >= slots and not _dense.is_empty():
		_place_dense(view, head, memory, out)
		return
	var order: PackedInt32Array = PackedInt32Array()
	var near: bool = head == _defence_type and memory.has_staging()
	var ore: bool = view.is_refinery(head) and _ore.x >= 0
	var aim: Vector2i = Vector2i(AiMemory.NONE, AiMemory.NONE)
	if near:
		aim = Vector2i(memory.staging_x, memory.staging_y)
	elif ore:
		aim = _ore
		if _refineries > 0:
			var second: Vector2i = _second_aim(view)
			if second.x >= 0:
				aim = second
	if memory.spiral_for_x != aim.x or memory.spiral_for_y != aim.y:
		# The resume index belongs to one order of the slots; a new order starts at its first slot.
		memory.spiral_for_x = aim.x
		memory.spiral_for_y = aim.y
		memory.spiral_resume = 0
	if near:
		order = _nearest_first(view, head, aim, slots)
	elif ore:
		if _ore_head != head or _ore_aim != aim or _ore_placed != placed:
			_ore_head = head
			_ore_aim = aim
			_ore_placed = placed
			if _refineries > 0:
				_ore_order = _walk_first(view, head, aim, slots)
			else:
				_ore_order = _nearest_first(view, head, aim, slots)
		order = _ore_order
	var start: int = posmod(memory.spiral_resume, slots)
	var tries: int = mini(_tries_max, slots)
	for step: int in tries:
		var at: int = (start + step) % slots
		var slot: int = at if order.is_empty() else order[at]
		var tile: Vector2i = _slot_tile(view, head, slot)
		var col: int = tile.x
		var line: int = tile.y
		placement_tries += 1
		if view.placement(head, col, line, view.lag_ticks) == Placement.Reason.OK:
			memory.spiral_resume = 0
			_placed_at(memory, col, line, out)
			return
	memory.spiral_resume = (start + tries) % slots
	_misses += tries


## The dense fallback's think: at most `_tries_max` `placement` calls over the tile offsets of
## `_dense` from `_dense_resume`, each turned into the base's own frame (`_frame_tile`, as a spiral
## slot is), so mirrored and transposed bases try mirrored tiles in the same order. The first OK
## wins; a think that finds none moves the resume index on by the calls made.
func _place_dense(view: PlayerView, head: int, memory: AiMemory, out: Array[Command]) -> void:
	var count: int = _dense.size() / 2
	var start: int = posmod(_dense_resume, count)
	var tries: int = mini(_tries_max, count)
	for step: int in tries:
		var at: int = (start + step) % count
		var tile: Vector2i = _frame_tile(view, head, Vector2i(_dense[at * 2], _dense[at * 2 + 1]))
		placement_tries += 1
		if view.placement(head, tile.x, tile.y, view.lag_ticks) == Placement.Reason.OK:
			memory.spiral_resume = 0
			_placed_at(memory, tile.x, tile.y, out)
			return
	_dense_resume = (start + tries) % count


## The PLACE of the head at tile (`col`, `line`), and the search state reset for the next head.
func _placed_at(memory: AiMemory, col: int, line: int, out: Array[Command]) -> void:
	memory.spent()
	placed += 1
	_misses = 0
	_dense_resume = 0
	_head_ready = false  # The view still shows the head; the next tick it is gone.
	out.append(
		Command.place(
			_player,
			col * PlayerView.MILLI_PER_TILE + PlayerView.TILE_CENTRE,
			line * PlayerView.MILLI_PER_TILE + PlayerView.TILE_CENTRE
		)
	)


## The top-left tile of the footprint of `head` on spiral slot `slot`: the base's origin plus the
## cell times the stride, turned by `_turns` quarter turns about the Headquarters' centre. The
## footprint's centre is what turns (in half tiles), the footprint itself keeps its shape; a half
## turn of two footprints is then exactly their mirror image about that centre. On a transpose map
## the right seat's offset is transposed first (`_reflect`), and then two footprints are mirror
## images across the map's main diagonal.
func _slot_tile(view: PlayerView, head: int, slot: int) -> Vector2i:
	return _frame_tile(view, head, Vector2i(_spiral[slot * 2], _spiral[slot * 2 + 1]) * _stride)


## The top-left tile of the footprint of `head` at the tile offset `cell` from the base's origin in
## the base's own frame (`_turns`, `_reflect`): a spiral slot's cell times the stride, or a dense
## fallback offset.
func _frame_tile(view: PlayerView, head: int, cell: Vector2i) -> Vector2i:
	if _turns <= 0 and not _reflect:
		return _anchor + cell
	var wide: int = view.type_foot_w[head]
	var tall: int = view.type_foot_h[head]
	var across: int = view.type_foot_w[_hq_type] if _hq_type != _NONE else wide
	var down: int = view.type_foot_h[_hq_type] if _hq_type != _NONE else tall
	# Footprints are square today, so a quarter turn is exact; for others `>> 1` floors it.
	var off: Vector2i = Vector2i(cell.x * 2 + wide - across, cell.y * 2 + tall - down)
	if _reflect:
		off = Vector2i(off.y, off.x)
	off = _turned(off, _turns)
	return Vector2i(
		(_anchor.x * 2 + across + off.x - wide) >> 1, (_anchor.y * 2 + down + off.y - tall) >> 1
	)


## `off` turned by `turns` quarter turns clockwise on the screen (y grows downwards).
static func _turned(off: Vector2i, turns: int) -> Vector2i:
	match turns % 4:
		1:
			return Vector2i(-off.y, off.x)
		2:
			return -off
		3:
			return Vector2i(off.y, -off.x)
	return off


## At the first PLACE, once: the quarter turns that put the first slots behind the base (the
## spiral starts at its top-left corner, which is behind a base whose enemy lies south-east; a tie
## keeps that corner). The enemy is where `AiMemory` estimates its base, else at the Headquarters'
## point mirror (as `AiIntel` starts its estimate). On a transpose map the enemy is at the
## transposed tile, and the seat whose enemy lies to the west takes the reflected frame: the turns
## are those of its partner (the seat to the east, whose enemy offset is this one's transposed)
## conjugated by the transpose, `T R^k = R^-k T`, so the first slots stay behind the base and the
## layouts are exact mirrors.
## At each PLACE until it is set: the explored ore cell nearest the Headquarters, which is static
## terrain. In a mixed match only cells of its harvester's kind are ranked (ADR 0061 sections 2
## and 5, `_own_kind`): a field is one side's whole, and the other side's field is never the aim
## (P827 withdrew P814b's any-kind fallback). With no own cell explored yet the aim stays unset (a
## refinery goes by the plain spiral) and is taken at the first later PLACE that sees one; once
## set it is kept.
func _orient(view: PlayerView, memory: AiMemory) -> void:
	if _turns >= 0 and _ore.x >= 0:
		return
	var wide: int = view.type_foot_w[_hq_type] if _hq_type != _NONE else 1
	var tall: int = view.type_foot_h[_hq_type] if _hq_type != _NONE else 1
	var centre: Vector2i = Vector2i(_anchor.x * 2 + wide, _anchor.y * 2 + tall)
	if _turns < 0:
		_latch_turns(view, memory, centre)
	_ore = _nearest_ore(view, memory, centre, _own_kind(view), _turns, _reflect)


## The quarter turns and the frame of `_orient`, from the Headquarters' half-tile `centre`.
func _latch_turns(view: PlayerView, memory: AiMemory, centre: Vector2i) -> void:
	var enemy: Vector2i = Vector2i(view.map_cols * 2 - centre.x, view.map_rows * 2 - centre.y)
	var transpose: bool = view.map_symmetry == MapRelief.SYM_TRANSPOSE
	if transpose and view.map_cols == view.map_rows:
		enemy = Vector2i(centre.y, centre.x)
	if memory.has_base_estimate():
		enemy = Vector2i(memory.base_x * 2 + 1, memory.base_y * 2 + 1)
	var way: Vector2i = enemy - centre
	_reflect = transpose and way.x < 0
	if _reflect:
		way = Vector2i(way.y, way.x)
	var west: bool = way.x < 0
	var north: bool = way.y < 0
	_turns = (2 if north else 1) if west else (3 if north else 0)
	if _reflect:
		_turns = (4 - _turns) % 4


## The explored ore cell of `kind` (-1: any kind) nearest the half-tile `centre`, a tie going to the
## one that comes first (row, then column) in the base's own frame (`turns`, `reflect`), turned
## back: two mirrored bases then pick mirrored cells. (-1, -1) when no cell is ranked.
static func _nearest_ore(
	view: PlayerView, memory: AiMemory, centre: Vector2i, kind: int, turns: int, reflect: bool
) -> Vector2i:
	var least: int = 1 << 40
	var first: Vector2i = Vector2i.ZERO
	var found: Vector2i = Vector2i(-1, -1)
	var by_ground: bool = memory.relief_on() and not memory.relief.ground.is_empty()
	for index: int in view.ore_cells.size():
		var cell: int = view.ore_cells[index]
		if not view.is_explored(cell):
			continue  # Ore the player has not seen is not known to it (GDD pillar 4).
		if kind >= 0 and index < view.ore_kind.size() and view.ore_kind[index] != kind:
			continue  # The other faction's kind: its tankers would never take it.
		var off: Vector2i = Vector2i(
			cell % view.map_cols * 2 + 1 - centre.x, cell / view.map_cols * 2 + 1 - centre.y
		)
		var gap: int = off.x * off.x + off.y * off.y
		if by_ground:
			# On relief the ore is ranked by the way a unit walks (ADR 0055 section 11): a field
			# across a cliff is far, one no ramp leads to is not an option.
			gap = memory.relief.ground_at(cell)
			if gap < 0:
				continue
		var canon: Vector2i = _turned(off, 4 - turns)
		if reflect:
			canon = Vector2i(canon.y, canon.x)
		if (
			gap < least
			or (gap == least and (canon.y < first.y or (canon.y == first.y and canon.x < first.x)))
		):
			least = gap
			first = canon
			found = Vector2i(cell % view.map_cols, cell / view.map_cols)
	return found


## The harvest kind the cells `_orient` ranks must be: its harvester type's in a mixed match
## (`ore_mixed` 1), else -1 for any cell (one kind in the match, no harvester in the roster, or a
## view built without the kinds).
func _own_kind(view: PlayerView) -> int:
	if view.ore_mixed != 1:
		return -1
	var kinds: PackedInt32Array = view.type_harvest_kind
	if _harvester_type == _NONE or _harvester_type < 0 or _harvester_type >= kinds.size():
		return -1
	return kinds[_harvester_type]


## PROBE ONLY (P697g+h): the aim of a refinery after the first: the explored own-kind ore cell
## nearest an own dock by the known walk, in a field (8-connected cells) no own dock reaches within
## `_SERVE_WALK`, at most `_SECOND_FIELD_MAX` away; (-1, -1) when none (the caller keeps `_ore`).
@warning_ignore("integer_division")
func _second_aim(view: PlayerView) -> Vector2i:
	if _harvester_type == _NONE or _harvester_type < 0 or _refinery_type == _NONE:
		return Vector2i(-1, -1)
	var kind: int = _own_kind(view)
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var known: PackedInt32Array = PackedInt32Array()
	for index: int in view.ore_cells.size():
		var cell: int = view.ore_cells[index]
		if not view.is_explored(cell):
			continue
		if kind >= 0 and index < view.ore_kind.size() and view.ore_kind[index] != kind:
			continue
		known.append(cell)
	var key: Vector3i = Vector3i(placed, _refineries, known.size())
	if key == _second_key:
		return _second
	_second_key = key
	_second = Vector2i(-1, -1)
	if known.is_empty():
		return _second
	var move_class: int = view.type_move_class[_harvester_type]
	var costs: PackedByteArray = KnownGround.costs_of(view, move_class)
	var cells: int = cols * lines
	var near: PackedInt32Array = PackedInt32Array()
	near.resize(cells)
	near.fill(-1)
	var type_col: PackedInt32Array = view.columns()[PlayerView.Column.TYPE]
	for row: int in view.own_rows:
		var type: int = type_col[row]
		if not view.is_refinery(type):
			continue
		var size: Vector2i = Vector2i(view.type_foot_w[type], view.type_foot_h[type])
		var at: Vector2i = view.row_pos(row)
		var tile: Vector2i = Vector2i(
			(at.x - size.x * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE,
			(at.y - size.y * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE
		)
		var facing: int = Buildings.facing(cols, lines, at.x, at.y, view.map_symmetry)
		var back: bool = (
			view.map_symmetry == MapRelief.SYM_TRANSPOSE
			and (facing == Buildings.Facing.EAST or facing == Buildings.Facing.NORTH)
		)
		var point: Vector3i = Harvest.dock_point(
			tile,
			size,
			Buildings.turned(view.dock_of(type), size.x, facing),
			back,
			costs,
			move_class,
			cols,
			lines
		)
		var walk: PackedInt32Array = KnownGround.walk_from(
			costs, move_class, cols, lines, point.y * cols + point.x
		)
		for cell: int in cells:
			if walk[cell] >= 0 and (near[cell] < 0 or walk[cell] < near[cell]):
				near[cell] = walk[cell]
	# Group the known cells into fields (8-connected), as `WorldLoad.ore_fields` does.
	known.sort()
	var field: PackedInt32Array = PackedInt32Array()
	field.resize(known.size())
	field.fill(-1)
	var fields: int = 0
	var queue: PackedInt32Array = PackedInt32Array()
	for start: int in known.size():
		if field[start] >= 0:
			continue
		field[start] = fields
		queue.clear()
		queue.append(start)
		var head_at: int = 0
		while head_at < queue.size():
			var index: int = queue[head_at]
			head_at += 1
			var x: int = known[index] % cols
			var y: int = known[index] / cols
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var nx: int = x + dx
					var ny: int = y + dy
					if (dx == 0 and dy == 0) or nx < 0 or ny < 0 or nx >= cols or ny >= lines:
						continue
					var other: int = known.bsearch(ny * cols + nx)
					if other < known.size() and known[other] == ny * cols + nx and field[other] < 0:
						field[other] = fields
						queue.append(other)
		fields += 1
	var served: PackedByteArray = PackedByteArray()
	served.resize(fields)
	for index: int in known.size():
		var walk_here: int = near[known[index]]
		if walk_here >= 0 and walk_here <= _SERVE_WALK:
			served[field[index]] = 1
	var least: int = _SECOND_FIELD_MAX + 1
	var first: Vector2i = Vector2i.ZERO
	var wide: int = view.type_foot_w[_hq_type] if _hq_type != _NONE else 1
	var tall: int = view.type_foot_h[_hq_type] if _hq_type != _NONE else 1
	var centre: Vector2i = Vector2i(_anchor.x * 2 + wide, _anchor.y * 2 + tall)
	for index: int in known.size():
		var walk_here: int = near[known[index]]
		if served[field[index]] == 1 or walk_here < 0 or walk_here > _SECOND_FIELD_MAX:
			continue
		var cell: int = known[index]
		var off: Vector2i = Vector2i(cell % cols * 2 + 1 - centre.x, cell / cols * 2 + 1 - centre.y)
		var canon: Vector2i = _turned(off, 4 - _turns)
		if _reflect:
			canon = Vector2i(canon.y, canon.x)
		if (
			walk_here < least
			or (
				walk_here == least
				and (canon.y < first.y or (canon.y == first.y and canon.x < first.x))
			)
		):
			least = walk_here
			first = canon
			_second = Vector2i(cell % cols, cell / cols)
	return _second


## The refinery head's slot indexes by the tankers' walk (plan row P697g, docs/plans/2026-12-04-
## p697g-refinery-walk.md): for each slot, the point its tankers would unload at there (the sim's
## own rule, `Harvest.dock_point`: the dock turned to the slot's facing, P697e's ring tile when it
## is closed) and the walk from the ore cell `aim` to it over the ground the player knows
## (`KnownGround`). The walk goes round the slot's own footprint: the least, over the slot's ring
## tiles, of the walk to the tile plus the steps along the ring from it to the point. Order: slots
## whose point the walk reaches first, by walk, then by `_nearest_first`'s distance, then the lower
## index; slots it cannot reach after those, by distance and index. The slots are in the base's
## own frame, so mirrored seats rank mirrored slots alike. With no harvester type the order is
## `_nearest_first`'s.
@warning_ignore("integer_division")
func _walk_first(view: PlayerView, head: int, aim: Vector2i, slots: int) -> PackedInt32Array:
	if _harvester_type == _NONE or _harvester_type < 0:
		return _nearest_first(view, head, aim, slots)
	var move_class: int = view.type_move_class[_harvester_type]
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var costs: PackedByteArray = KnownGround.costs_of(view, move_class)
	var walk: PackedInt32Array = KnownGround.walk_from(
		costs, move_class, cols, lines, aim.y * cols + aim.x
	)
	var size: Vector2i = Vector2i(view.type_foot_w[head], view.type_foot_h[head])
	var dock: Vector2i = view.dock_of(head)
	var keys: PackedInt64Array = PackedInt64Array()
	for slot: int in slots:
		var tile: Vector2i = _slot_tile(view, head, slot)
		var facing: int = Buildings.facing(
			cols,
			lines,
			tile.x * PlayerView.MILLI_PER_TILE + size.x * PlayerView.TILE_CENTRE,
			tile.y * PlayerView.MILLI_PER_TILE + size.y * PlayerView.TILE_CENTRE,
			view.map_symmetry
		)
		var back: bool = (
			view.map_symmetry == MapRelief.SYM_TRANSPOSE
			and (facing == Buildings.Facing.EAST or facing == Buildings.Facing.NORTH)
		)
		var point: Vector3i = Harvest.dock_point(
			tile, size, Buildings.turned(dock, size.x, facing), back, costs, move_class, cols, lines
		)
		var steps: int = _ring_walk_to(walk, tile, size, Vector2i(point.x, point.y), cols, lines)
		var dx: int = tile.x * 2 + size.x - (aim.x * 2 + 1)
		var dy: int = tile.y * 2 + size.y - (aim.y * 2 + 1)
		var far: int = 1 if steps < 0 else 0
		keys.append((((far << 20) + maxi(steps, 0)) << 29) + (dx * dx + dy * dy) * slots + slot)
	keys.sort()
	var order: PackedInt32Array = PackedInt32Array()
	for key: int in keys:
		order.append(key % slots)
	return order


## The walk to `point`, a tile on the ring of the footprint at `origin` of `size`, that goes round
## the footprint: the least, over the ring tiles the walk reaches, of the walk there plus 10 a ring
## step from there to `point` (the shorter way round). -1 when none is reached or `point` is not
## on the ring (a dock with no open ring tile keeps its own tile, which `walk` gives then).
static func _ring_walk_to(
	walk: PackedInt32Array, origin: Vector2i, size: Vector2i, point: Vector2i, cols: int, lines: int
) -> int:
	var length: int = ProductionSpawn.ring_length(size)
	var at_point: int = -1
	for at: int in length:
		if ProductionSpawn.ring_tile(origin, size, at) == point:
			at_point = at
			break
	if at_point < 0:
		if point.x < 0 or point.y < 0 or point.x >= cols or point.y >= lines:
			return -1
		return walk[point.y * cols + point.x]
	var best: int = -1
	for at: int in length:
		var tile: Vector2i = ProductionSpawn.ring_tile(origin, size, at)
		if tile.x < 0 or tile.y < 0 or tile.x >= cols or tile.y >= lines:
			continue
		var there: int = walk[tile.y * cols + tile.x]
		if there < 0:
			continue
		var round: int = absi(at - at_point)
		var steps: int = there + 10 * mini(round, length - round)
		if best < 0 or steps < best:
			best = steps
	return best


## The slot indexes by distance of the footprint of `head` (its centre) from the tile `aim`, nearest
## first (the lower index first among equals).
func _nearest_first(view: PlayerView, head: int, aim: Vector2i, slots: int) -> PackedInt32Array:
	var keys: PackedInt64Array = PackedInt64Array()
	for slot: int in slots:
		var tile: Vector2i = _slot_tile(view, head, slot)
		var dx: int = tile.x * 2 + view.type_foot_w[head] - (aim.x * 2 + 1)
		var dy: int = tile.y * 2 + view.type_foot_h[head] - (aim.y * 2 + 1)
		keys.append((dx * dx + dy * dy) * slots + slot)
	keys.sort()
	var order: PackedInt32Array = PackedInt32Array()
	for key: int in keys:
		order.append(key % slots)
	return order


## MEND on for the damaged buildings the census found, while the Command budget lasts. Called after
## `AiProduction.run` with the credits it queued (`production_spent`), also when `run` found nothing
## to do. The credits left are production's own measure, `credits - reserve_credits`, less what
## production spent; they must be strictly above the floor (ADR 0037 section 4, "above"). A building
## that costs nothing (the Headquarters mends free) goes on whatever they are.
func mend(view: PlayerView, memory: AiMemory, out: Array[Command], production_spent: int) -> void:
	var left: int = view.credits - memory.reserve_credits - production_spent
	for row: int in _mend_on:
		if left <= _mend_floor and view.type_cost[view.row_type(row)] > 0:
			continue
		if not memory.can_send():
			return
		memory.spent()
		out.append(Command.mend(_player, view.row_id(row), true))


## QUEUE for each wish in turn while one can be queued and paid.
func _queue(view: PlayerView, memory: AiMemory, out: Array[Command]) -> void:
	var budget: int = view.credits - memory.mine_reserve
	var room: int = mini(_queue_target, view.queue_slots)
	for _step: int in room * PlayerView.TABS:
		var type: int = _next(view, room)
		if type < 0:
			return
		if view.type_cost[type] > budget:
			if _keeps_hold:
				_hold = view.type_cost[type]
			return
		if not memory.can_send():
			return
		memory.spent()
		budget -= view.type_cost[type]
		_spent += view.type_cost[type]
		_added[view.type_tab[type]] += 1
		_have[type] += 1
		if view.type_tab[type] == PlayerView.Tab.STRUCTURES:
			_surplus += view.type_power[type]
		out.append(Command.queue(_player, type))


## The type to queue next, or -1 for none now: a tanker while there are too few and one can be
## queued, else the wish (`_wanted`) if it can be queued. A structure that waits only for its queued
## requirement, or for room while the queue's head is still being built, sets `_hold` to its price
## (also right after a PLACE of this run, whose view still shows the head; a head that is ready and
## cannot be placed keeps nothing: the credits would sit idle).
func _next(view: PlayerView, room: int) -> int:
	_keeps_hold = true
	var tanker: int = _harvester_type
	if (
		tanker != _NONE
		and _have[tanker] < _tankers_per_refinery * _refineries
		and _buildable(view, tanker)
		and _has_room(view, tanker, room)
	):
		return tanker
	var wish: int = _wanted(view)
	if wish < 0:
		return -1
	if not _buildable(view, wish):
		if _keeps_hold and _waits_for_requirement(view, wish):
			_hold = view.type_cost[wish]
		return -1
	if not _has_room(view, wish, room):
		if _keeps_hold and view.type_tab[wish] == PlayerView.Tab.STRUCTURES and not _head_ready:
			_hold = view.type_cost[wish]
		return -1
	return wish


## The next structure the player wants, -1 for none: the first missing step of the order, else the
## first need of the loop, and a power plant instead of a consumer that would leave the surplus
## under the margin.
func _wanted(view: PlayerView) -> int:
	var wish: int = _aa_need(view)
	var from_order: bool = false
	if wish < 0:
		wish = _first_missing(view)
		from_order = wish >= 0
	if wish < 0:
		wish = _loop_need(view)
	_keeps_hold = not _hold_order_only or from_order
	if wish < 0:
		return -1
	if (
		_power_type != _NONE
		and view.type_power[wish] < 0
		and _surplus + view.type_power[wish] < _power_margin
		and view.own_allowed(_power_type)
	):
		return _power_type
	return wish


## The anti-air building while fewer stand (owned or queued) than the aircraft seen call for and it
## can be queued now, else -1 (a missing requirement leaves the order's own wish alone).
@warning_ignore("integer_division")
func _aa_need(view: PlayerView) -> int:
	if _aa_type == _NONE or _air_peak <= 0:
		return -1
	var wanted: int = mini((_air_peak + _aa_per - 1) / _aa_per, _aa_max)
	return _aa_type if _have[_aa_type] < wanted and _buildable(view, _aa_type) else -1


## The first step of the order that the player has fewer of (owned or queued) than the list has. A
## step the mission forbids (`own_allowed`, ADR 0056 section 11) counts as done, so the order goes
## on past it.
func _first_missing(view: PlayerView) -> int:
	var counted: PackedInt32Array = PackedInt32Array()
	counted.resize(_have.size())
	for type: int in _order:
		if not view.own_allowed(type):
			continue
		counted[type] += 1
		if _have[type] < counted[type]:
			if _deferred(view, type, counted[type]):
				continue
			var gated: bool = _tech_min > 0 and _tech[type] == 1 and _army_value < _tech_min
			return -1 if gated else type
	return -1


## What the loop after the order wants, -1 for nothing: power under the margin, then refineries,
## factories and defences up to the level's caps; a type the mission forbids is passed over.
func _loop_need(view: PlayerView) -> int:
	if _power_type != _NONE and _surplus < _power_margin and view.own_allowed(_power_type):
		return _power_type
	if (
		_refinery_type != _NONE
		and _have[_refinery_type] < _refineries_max
		and view.own_allowed(_refinery_type)
	):
		return _refinery_type
	if (
		_factory_type != _NONE
		and _have[_factory_type] < _factories_max
		and view.own_allowed(_factory_type)
	):
		return _factory_type
	if (
		_defence_type != _NONE
		and _have[_defence_type] < _defences_max
		and view.own_allowed(_defence_type)
		and not _deferred(view, _defence_type, _have[_defence_type] + 1)
	):
		return _defence_type
	return -1


## Whether the `nth` of `type` is a rebuild that waits for the army (AI2d): the player owned that
## many before, it is no producer, refinery or power plant, a threat stands at the base and the army
## is worth under `rebuild_army_percent` of the enemy near it.
func _deferred(view: PlayerView, type: int, nth: int) -> bool:
	if _rebuild_percent <= 0 or nth > _peak[type]:
		return false
	if view.type_produces[type] >= 0 or view.is_refinery(type) or view.type_power[type] > 0:
		return false
	return _threat_value > 0 and _army_value * 100 < _threat_value * _rebuild_percent


## Whether a QUEUE of `type` would be applied but for the credits and the queue's room: a producer
## of its tab and a row of its requirement. The rules' building and unit caps act at PLACE and at
## spawn, not at QUEUE; a wish that could never be placed or spawned is not queued either, nor a
## type the mission forbids (`own_allowed`), which the sim would drop.
func _buildable(view: PlayerView, type: int) -> bool:
	if not view.own_allowed(type):
		return false
	var tab: int = view.type_tab[type]
	if tab < 0 or tab >= PlayerView.TABS or _producers[tab] == 0:
		return false
	var need: int = view.type_requires[type]
	if need >= 0 and _owned[need] == 0:
		return false
	if tab == PlayerView.Tab.RESEARCH:
		return true  # A research item spawns nothing, so no unit cap applies (ADR 0036 section 10).
	var waiting: int = view.queue_count[tab] + _added[tab]
	if tab == PlayerView.Tab.STRUCTURES:
		return _buildings + waiting < view.building_cap
	var mobile: int = _units + waiting
	var other: int = (
		PlayerView.Tab.INFANTRY if tab == PlayerView.Tab.VEHICLES else PlayerView.Tab.VEHICLES
	)
	return mobile + view.queue_count[other] + _added[other] < view.unit_cap


## Whether `type` is a structure that waits only for its requirement, which is queued (the head of
## the queue may be building it; the player keeps its credits for it).
func _waits_for_requirement(view: PlayerView, type: int) -> bool:
	var need: int = view.type_requires[type]
	return (
		view.type_tab[type] == PlayerView.Tab.STRUCTURES
		and need >= 0
		and _owned[need] == 0
		and _have[need] > 0
	)


## Whether the tab's queue has room for one more of `type`, counting what this run queued.
func _has_room(view: PlayerView, type: int, room: int) -> bool:
	var tab: int = view.type_tab[type]
	return view.queue_count[tab] + _added[tab] < room
