class_name AiRecover
extends RefCounted
## Recovery from a raid (row 278, Michael 2026-12-23): a computer player that has lost its last
## harvester and cannot pay for a new one would never earn again. With the level's `raid_recovery`
## (Normal), in a Skirmish against a human (`OpponentAi.adapt_target`, like the cap of ADR 0069), it
## raises the price as a player would: it cancels queued items (the whole price back), then sells
## buildings, one Command a run, until the credits cover a harvester, or a refinery (which brings
## one) while no refinery stands. `AiEconomy` then buys it by its own rules, which already keep the
## credits from production.
##
## - It never acts for a side that had no harvester yet, nor while a harvester or a refinery is
##   queued or under construction, nor with a refinery but no producer of harvesters (the economy
##   builds that first).
## - It never cancels or sells what the side needs to go on: a producer (Headquarters, barracks,
##   factory), a refinery, a harvester or an HQ vehicle; and it sells no power plant.
## - Unarmed buildings (the radar) go before armed ones (the defences).
## - When all of it together would not reach the price, it does nothing and keeps its defences.
##
## It runs in the ECONOMY slot before the economy, reads only the `PlayerView`, sends through
## `AiMemory.can_send` and `spent`, and draws no random number.

const _NONE: int = PlayerView.MISSING

## CANCELs and SELLs sent over the match, for the suites.
var cancels: int = 0
var sales: int = 0

var _on: bool = false
var _player: int = 0
var _harvester_id: StringName = &""
var _resolved: bool = false
var _harvester: int = _NONE
var _refinery: int = _NONE
## Whether the side has had a harvester.
var _had: bool = false
## The census of a run: a live harvester, a complete refinery, one under construction, a producer of
## harvesters, and the building to sell next (its unit id, 0: none; whether it is armed), with what
## all the buildings it may sell would pay.
var _alive: bool = false
var _docks: bool = false
var _site: bool = false
var _makes: bool = false
var _sell_id: int = 0
var _sell_armed: bool = false
var _sale_value: int = 0


## A recovery for `player_id` on `def` at `level`, which it copies and does not keep.
static func create(def: OpponentDef, level: AiDifficultyDef, player_id: int) -> AiRecover:
	var recover: AiRecover = AiRecover.new()
	recover._on = level.raid_recovery > 0
	recover._player = player_id
	recover._harvester_id = def.harvester_type
	return recover


## One ECONOMY think: at most one CANCEL or SELL.
func run(view: PlayerView, memory: AiMemory, out: Array[Command]) -> void:
	if not _on or view.queue_count.size() < PlayerView.TABS:
		return
	_resolve(view)
	if _harvester == _NONE or _refinery == _NONE:
		return
	_take_census(view)
	_had = _had or _alive
	if not _had or _alive or _site or (_docks and not _makes) or not memory.can_send():
		return
	var price: int = view.type_cost[_harvester if _docks else _refinery]
	if view.credits >= price:
		return
	var tab: int = _NONE
	var slot: int = _NONE
	var value: int = view.credits + _sale_value
	for at: int in PlayerView.TABS:
		for place: int in view.queue_count[at]:
			var type: int = view.queue_type[at * view.queue_slots + place]
			if type == _harvester or view.is_refinery(type):
				return
			if not _keeps(view, type):
				value += view.type_cost[type]
				if tab == _NONE or tab == at:
					tab = at
					slot = place  # The last of the tab's queue: the head has work done.
	if value < price:
		return
	if tab != _NONE:
		out.append(Command.cancel(_player, tab, slot))
		cancels += 1
	else:
		out.append(Command.sell(_player, _sell_id))
		sales += 1
	memory.spent()


## The harvester and the refinery of its faction as indexes of the view's roster, once.
func _resolve(view: PlayerView) -> void:
	if _resolved:
		return
	_resolved = true
	_harvester = view.type_index_of(_harvester_id)
	if _harvester == _NONE:
		return
	for type: int in view.type_cost.size():
		if view.type_faction[type] == view.type_faction[_harvester] and view.is_refinery(type):
			_refinery = type
			return


## One pass over the own rows.
func _take_census(view: PlayerView) -> void:
	_alive = false
	_docks = false
	_site = false
	_makes = false
	_sell_id = 0
	_sell_armed = false
	_sale_value = 0
	var columns: Array[PackedInt32Array] = view.columns()
	var types: PackedInt32Array = columns[PlayerView.Column.TYPE]
	var lefts: PackedInt32Array = columns[PlayerView.Column.BUILD_LEFT]
	var hps: PackedInt32Array = columns[PlayerView.Column.HP]
	for row: int in view.own_rows:
		var type: int = types[row]
		if hps[row] <= 0:
			continue
		if view.type_foot_w[type] <= 0:
			_alive = _alive or type == _harvester
			continue
		if view.is_refinery(type):
			_docks = _docks or lefts[row] == 0
			_site = _site or lefts[row] > 0
			continue
		if lefts[row] != 0:
			continue
		_makes = _makes or view.type_produces[type] == view.type_tab[_harvester]
		if view.type_cost[type] <= 0 or view.type_power[type] > 0 or _keeps(view, type):
			continue
		_sale_value += Production.sale_refund(
			view.type_cost[type], view.sell_refund_percent, hps[row], view.type_max_hp[type]
		)
		var armed: bool = view.type_weapon[type] >= 0
		if _sell_id == 0 or (_sell_armed and not armed):
			_sell_id = view.row_id(row)
			_sell_armed = armed


## Whether `type` is one the side cannot go on without: a producer, a refinery, a harvester or a
## vehicle that deploys into a Headquarters.
func _keeps(view: PlayerView, type: int) -> bool:
	return (
		view.type_produces[type] >= 0
		or view.is_refinery(type)
		or type == _harvester
		or (type < view.type_deploys_to.size() and view.type_deploys_to[type] >= 0)
	)
