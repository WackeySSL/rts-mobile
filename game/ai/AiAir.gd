class_name AiAir
extends RefCounted
## The air army (plan row P251, ADR 0036 section 14): bomber raids, fighters that guard the base
## and escort the raids, and REPAIR for damaged aircraft. It runs in the ARMY slot after the ground
## army, reads the match only through the view and the intel the same think refreshed
## (`memory.seen_site_id`, `memory.home_x`), sends every Command through `AiMemory.can_send` and
## `spent`, and draws no random number. Aircraft are in no squad (`AiIntel.refresh` leaves them out)
## and fly straight (no flow field), so it holds no goal key. The sim brings an idle or an empty
## aircraft back to its pad, reloads and repairs it there (`Air.run`), so a raid needs no way home.
##
## - Retreat (`air_retreat_percent`): an aircraft in a fight (ATTACK or ATTACK_MOVE) under that
##   share of its hit points gets REPAIR to its airfield.
## - Raid (`raid_size`): while no bomber is out, once `raid_size` bombers sit idle with full ammo
##   and above the retreat share, they ATTACK the target: of the seen and remembered enemy
##   buildings, the one with the fewest anti-air (seen rows that can hit the air, and remembered
##   buildings that can) within `raid_aa_radius_tiles`, then the most valuable, then the lowest id.
##   A remembered target is reached with ATTACK_MOVE to its position. The next raid waits for full
##   ammo.
## - Guard (`air_guard`): idle fighters ATTACK the seen enemy they can hit nearest the Headquarters
##   within `OpponentDef.defend_radius_tiles` of it.
## - Escort (`air_escort`): with no enemy to guard against, the idle fighters ATTACK_MOVE to a new
##   raid's target with the bombers.

## Counted for the suites: passes over the view's rows by the last run, and over the match the raids
## launched, the escorts and guard orders sent, and the REPAIRs.
var passes: int = 0
var raids: int = 0
var escorts: int = 0
var guards: int = 0
var repairs: int = 0

var _player: int = 0
var _raid_size: int = 0
var _aa_radius: int = 0
var _retreat: int = 0
var _guard: bool = false
var _escort: bool = false
var _guard_radius: int = 0
var _bomber_id: StringName = &""
var _fighter_id: StringName = &""
## The aircraft types of the view's roster (MISSING: none), found on the first run.
var _resolved: bool = false
var _bomber: int = PlayerView.MISSING
var _fighter: int = PlayerView.MISSING
## Scratch kept between runs: the idle ready bombers and fighters, the aircraft to send home, and
## the seen enemy anti-air positions (milli-tiles, x and y in turn).
var _bombers: PackedInt32Array = PackedInt32Array()
var _fighters: PackedInt32Array = PackedInt32Array()
var _home_bound: PackedInt32Array = PackedInt32Array()
var _aa: PackedInt32Array = PackedInt32Array()
## Whether a bomber is out on a raid now.
var _out: bool = false


## A manager for `player_id` that copies what it reads of `def` and `level` (null: off).
static func create(def: OpponentDef, level: AiDifficultyDef, player_id: int) -> AiAir:
	var air: AiAir = AiAir.new()
	air._player = player_id
	if level == null:
		return air
	air._raid_size = maxi(level.raid_size, 0)
	air._aa_radius = maxi(level.raid_aa_radius_tiles, 0) * PlayerView.MILLI_PER_TILE
	air._retreat = clampi(level.air_retreat_percent, 0, 100)
	air._guard = level.air_guard > 0
	air._escort = level.air_escort > 0
	air._guard_radius = maxi(def.defend_radius_tiles, 0) * PlayerView.MILLI_PER_TILE
	air._bomber_id = def.bomber_type
	air._fighter_id = def.fighter_type
	return air


## One ARMY think: the REPAIRs, then the guard, then a raid (with its escort).
func run(view: PlayerView, memory: AiMemory, out: Array[Command]) -> void:
	passes = 0
	if _raid_size == 0 and _retreat == 0 and not _guard:
		return
	_resolve(view)
	if _bomber == PlayerView.MISSING and _fighter == PlayerView.MISSING:
		return
	_census(view)
	for id: int in _home_bound:
		_repair(view, memory, out, id)
	if _guard and not _fighters.is_empty() and _defend(view, memory, out):
		_fighters.clear()
	if _raid_size > 0 and not _out and _bombers.size() >= _raid_size:
		_raid(view, memory, out)


## The roster's bomber and fighter of the def's faction.
func _resolve(view: PlayerView) -> void:
	if _resolved:
		return
	_resolved = true
	if _bomber_id != &"":
		_bomber = view.type_index_of(_bomber_id)
	if _fighter_id != &"":
		_fighter = view.type_index_of(_fighter_id)


## One pass over the own rows: the ready idle bombers and the idle fighters (ascending ids), the
## aircraft under the retreat share in a fight, and whether a bomber is out.
func _census(view: PlayerView) -> void:
	_bombers.clear()
	_fighters.clear()
	_home_bound.clear()
	_out = false
	passes += 1
	for row: int in view.own_rows:
		var type: int = view.row_type(row)
		if type != _bomber and type != _fighter:
			continue
		var order: int = view.row_order(row)
		var fighting: bool = (
			order == PlayerView.Order.ATTACK or order == PlayerView.Order.ATTACK_MOVE
		)
		var low: bool = _retreat > 0 and _percent(view, row) < _retreat
		if fighting and low:
			_home_bound.append(view.row_id(row))
		if type == _bomber:
			_out = _out or fighting
			if order == PlayerView.Order.IDLE and not low and view.row_ammo_short(row) == 0:
				_bombers.append(view.row_id(row))
		elif order == PlayerView.Order.IDLE and not low:
			_fighters.append(view.row_id(row))


## REPAIR of the aircraft `id` to its own airfield (none: nothing).
func _repair(view: PlayerView, memory: AiMemory, out: Array[Command], id: int) -> void:
	var field: int = view.row_home(view.row_of(id))
	if field <= 0 or not memory.can_send():
		return
	memory.spent()
	repairs += 1
	out.append(Command.repair(_player, PackedInt32Array([id]), field))


## ATTACK by the idle fighters on the seen enemy they can hit nearest the Headquarters within the
## defence radius. True when the order went.
func _defend(view: PlayerView, memory: AiMemory, out: Array[Command]) -> bool:
	if memory.home_x == AiMemory.NONE or not memory.can_send():
		return false
	var home: Vector2i = (
		Vector2i(memory.home_x, memory.home_y) * PlayerView.MILLI_PER_TILE
		+ Vector2i.ONE * PlayerView.TILE_CENTRE
	)
	var mask: int = AiEnemyScan.hit_mask(view, _fighter)
	var best: int = PlayerView.MISSING
	var best_d: int = _guard_radius * _guard_radius + 1
	for id: int in memory.seen_unit_id:
		var row: int = view.row_of(id)
		var type: int = view.row_type(row)
		if row < 0 or type < 0 or type >= view.type_layer_bit.size():
			continue
		if mask & view.type_layer_bit[type] == 0:
			continue
		var d: Vector2i = view.row_pos(row) - home
		var squared: int = d.x * d.x + d.y * d.y
		if squared < best_d:
			best = id
			best_d = squared
	if best == PlayerView.MISSING:
		return false
	memory.spent()
	guards += 1
	out.append(Command.attack(_player, _fighters.duplicate(), best))
	return true


## The raid: `raid_size` ready bombers to the best target, the idle fighters along on escort.
func _raid(view: PlayerView, memory: AiMemory, out: Array[Command]) -> void:
	_take_aa(view, memory)
	var best_id: int = PlayerView.MISSING
	var best_at: Vector2i = Vector2i.ZERO
	var best_aa: int = 0
	var best_value: int = 0
	for id: int in memory.seen_site_id:
		var row: int = view.row_of(id)
		if row < 0:
			continue
		var at: Vector2i = view.row_pos(row)
		var aa: int = _aa_near(at)
		var value: int = AiIntel.value_at(view, view.row_type(row), view.row_hp(row))
		if best_id == PlayerView.MISSING or _better(aa, value, id, best_aa, best_value, best_id):
			best_id = id
			best_at = at
			best_aa = aa
			best_value = value
	var ghost: bool = false
	for record: int in view.ghost_count:
		if not AiIntel.remembered(view, record):
			continue
		var id: int = view.ghost_id[record]
		var at: Vector2i = view.ghost_pos(record)
		var aa: int = _aa_near(at)
		var value: int = AiIntel.value_at(view, view.ghost_type[record], 0x3FFFFFFF)
		if best_id == PlayerView.MISSING or _better(aa, value, id, best_aa, best_value, best_id):
			best_id = id
			best_at = at
			best_aa = aa
			best_value = value
			ghost = true
	if best_id == PlayerView.MISSING or not memory.can_send():
		return
	memory.spent()
	raids += 1
	var ids: PackedInt32Array = _bombers.slice(0, _raid_size)
	if ghost:
		out.append(Command.attack_move(_player, ids, best_at.x, best_at.y))
	else:
		out.append(Command.attack(_player, ids, best_id))
	if _escort and not _fighters.is_empty() and memory.can_send():
		memory.spent()
		escorts += 1
		out.append(Command.attack_move(_player, _fighters.duplicate(), best_at.x, best_at.y))


## Whether a target with `aa` anti-air near, worth `value`, with id `id` beats the best so far.
static func _better(
	aa: int, value: int, id: int, best_aa: int, best_value: int, best_id: int
) -> bool:
	if aa != best_aa:
		return aa < best_aa
	if value != best_value:
		return value > best_value
	return id < best_id


## The positions of the seen enemy rows and remembered enemy buildings that can hit the air.
func _take_aa(view: PlayerView, memory: AiMemory) -> void:
	_aa.clear()
	passes += 1
	var air: int = PlayerView.Layer.AIR
	for list: PackedInt32Array in [memory.seen_unit_id, memory.seen_site_id]:
		for id: int in list:
			var row: int = view.row_of(id)
			if row >= 0 and AiEnemyScan.hit_mask(view, view.row_type(row)) & air != 0:
				var at: Vector2i = view.row_pos(row)
				_aa.append(at.x)
				_aa.append(at.y)
	for record: int in view.ghost_count:
		if (
			AiIntel.remembered(view, record)
			and AiEnemyScan.hit_mask(view, view.ghost_type[record]) & air != 0
		):
			var at: Vector2i = view.ghost_pos(record)
			_aa.append(at.x)
			_aa.append(at.y)


## The anti-air of `_aa` within the raid radius of `at`.
@warning_ignore("integer_division")
func _aa_near(at: Vector2i) -> int:
	var count: int = 0
	var reach: int = _aa_radius * _aa_radius
	for pair: int in _aa.size() / 2:
		var dx: int = _aa[pair * 2] - at.x
		var dy: int = _aa[pair * 2 + 1] - at.y
		if dx * dx + dy * dy <= reach:
			count += 1
	return count


## The hit points of own row `row` in percent of its type's maximum (100 without one).
@warning_ignore("integer_division")
static func _percent(view: PlayerView, row: int) -> int:
	var type: int = view.row_type(row)
	var top: int = view.type_max_hp[type] if type >= 0 and type < view.type_max_hp.size() else 0
	return 100 if top <= 0 else view.row_hp(row) * 100 / top
