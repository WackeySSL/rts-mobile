class_name AiRebuild
extends RefCounted
## The HQ rebuild (plan row P867, ADR 0063, Michael's answer 6 A): with no Headquarters left but a
## vehicle factory and the HQ vehicle's requirement (the radar), Normal and Hard queue one HQ
## vehicle of their own faction and DEPLOY it at the last Headquarters' origin, or else at the first
## tile of the economy's dense set, framed from that origin in the base's own frame
## (`AiEconomy.frame_from`), that `PlayerView.deploy_placement` accepts. Easy never does
## (`AiDifficultyDef.rebuild_hq` 0). It runs in the ECONOMY slot between the economy and the
## production, keeps the vehicle's price in `AiMemory.reserve_credits` while it waits for money, so
## production leaves it, and sends every Command through `AiMemory.can_send` and `spent`. It reads
## the match only through the view and draws no random number.
##
## A DEPLOY the sim refuses (the vehicle stops in `DEPLOY_REFUSED` with no deploy cell) counts in
## `_refused`, and the next DEPLOY takes the accepted tile after that many: a spot the known ground
## allows but the real one does not is passed over, not retried for ever.

## Commands of the last run, for the suites: vehicles queued and DEPLOYs sent.
var queued: int = 0
var deploys: int = 0

var _on: bool = false
var _player: int = 0
var _resolved: bool = false
var _vehicle: int = PlayerView.MISSING
var _hq: int = PlayerView.MISSING
## The last own Headquarters' footprint origin, kept while one stands (-1: none seen yet).
var _anchor: Vector2i = Vector2i(-1, -1)
## The vehicle the last DEPLOY went to, the tick it was sent, and the refusals counted for it.
var _sent_id: int = 0
var _sent_tick: int = -1
var _refused: int = 0
## The census of a run: the complete own vehicles' rows, a complete vehicle factory, the
## requirement (reused, so a think allocates nothing once the array has grown).
var _vehicles: PackedInt32Array = PackedInt32Array()
var _factory: bool = false
var _needed: bool = false


## A rebuild for `player_id` at `level` (null: off).
static func create(level: AiDifficultyDef, player_id: int) -> AiRebuild:
	var rebuild: AiRebuild = AiRebuild.new()
	rebuild._on = level != null and level.rebuild_hq > 0
	rebuild._player = player_id
	return rebuild


## One ECONOMY think: keep the anchor while a Headquarters stands; without one, deploy an idle own
## vehicle, else queue one when the factory and the requirement stand and none is alive or queued.
func run(view: PlayerView, memory: AiMemory, economy: AiEconomy, out: Array[Command]) -> void:
	queued = 0
	deploys = 0
	if not _on:
		return
	_resolve(view, economy)
	if _vehicle == PlayerView.MISSING:
		return
	var hq_row: int = _census(view)
	if hq_row >= 0:
		_anchor = _origin(view, hq_row)
	elif _anchor.x < 0:
		pass  # It never had a Headquarters (a scripted mission side): nothing to rebuild.
	elif not _vehicles.is_empty():
		_deploy(view, memory, economy, _vehicles[0], out)
	elif _factory and _needed and not _waiting(view):
		_queue(view, memory, out)


## One pass over the own rows: the first complete Headquarters' row (-1: none), and into the
## members the complete own vehicles, whether a complete vehicle factory and the vehicle's
## requirement stand.
func _census(view: PlayerView) -> int:
	var types: PackedInt32Array = view.columns()[PlayerView.Column.TYPE]
	var need: int = view.type_requires[_vehicle]
	_vehicles.clear()
	_factory = false
	_needed = need < 0
	var hq_row: int = -1
	for row: int in view.own_rows:
		if view.row_build_left(row) != 0:
			continue
		var type: int = types[row]
		if type == _hq and hq_row < 0:
			hq_row = row
		elif type == _vehicle:
			_vehicles.append(row)
		_factory = _factory or view.type_produces[type] == PlayerView.Tab.VEHICLES
		_needed = _needed or type == need
	return hq_row


## QUEUE of the vehicle when the credits left after the economy's hold pay for it; else its price
## joins the hold, so production saves it up.
func _queue(view: PlayerView, memory: AiMemory, out: Array[Command]) -> void:
	var price: int = view.type_cost[_vehicle]
	memory.reserve_credits += price
	if view.credits - (memory.reserve_credits - price) < price or not memory.can_send():
		return
	memory.spent()
	queued += 1
	out.append(Command.queue(_player, _vehicle))


## The own faction's HQ vehicle: the type that deploys to the def's Headquarters.
func _resolve(view: PlayerView, economy: AiEconomy) -> void:
	if _resolved:
		return
	_hq = economy.hq_type()
	if _hq == PlayerView.MISSING:
		return
	_resolved = true
	for type: int in view.type_deploys_to.size():
		if view.type_deploys_to[type] == _hq:
			_vehicle = type
			return


## True when a vehicle is in the VEHICLES queue already (one at a time).
func _waiting(view: PlayerView) -> bool:
	var tab: int = PlayerView.Tab.VEHICLES
	for slot: int in view.queue_count[tab]:
		if view.queue_type[tab * view.queue_slots + slot] == _vehicle:
			return true
	return false


## DEPLOY of the idle vehicle `row` (not setting up, no deploy cell) to the anchor or the first
## accepted dense tile after `_refused` accepted ones; nothing while it drives to a spot.
@warning_ignore("integer_division")
func _deploy(
	view: PlayerView, memory: AiMemory, economy: AiEconomy, row: int, out: Array[Command]
) -> void:
	var id: int = view.row_id(row)
	if view.row_deploy_cell(row) != 0:
		return  # On its way or setting up.
	if id == _sent_id and view.tick > _sent_tick + view.lag_ticks:
		_refused += 1  # It was sent and stands again without a spot: the sim refused it.
	elif id != _sent_id:
		_refused = 0
	if id == _sent_id and view.tick <= _sent_tick + view.lag_ticks:
		return  # The DEPLOY has not landed yet.
	var skip: int = _refused
	var tile: Vector2i = Vector2i(-1, -1)
	if view.deploy_placement(row, _anchor.x, _anchor.y, view.lag_ticks) == Placement.Reason.OK:
		if skip == 0:
			tile = _anchor
		skip -= 1
	var offsets: PackedInt32Array = economy.site_offsets()
	var at: int = 0
	while tile.x < 0 and at < offsets.size() / 2:
		var cell: Vector2i = Vector2i(offsets[at * 2], offsets[at * 2 + 1])
		var spot: Vector2i = economy.frame_from(view, _hq, cell, _anchor)
		at += 1
		if view.deploy_placement(row, spot.x, spot.y, view.lag_ticks) != Placement.Reason.OK:
			continue
		if skip <= 0:
			tile = spot
		skip -= 1
	if tile.x < 0 or not memory.can_send():
		return
	memory.spent()
	_sent_id = id
	_sent_tick = view.tick
	deploys += 1
	out.append(
		Command.deploy(
			_player,
			PackedInt32Array([id]),
			tile.x * PlayerView.MILLI_PER_TILE + PlayerView.TILE_CENTRE,
			tile.y * PlayerView.MILLI_PER_TILE + PlayerView.TILE_CENTRE
		)
	)


## The footprint origin of the own building `row`.
@warning_ignore("integer_division")
static func _origin(view: PlayerView, row: int) -> Vector2i:
	var type: int = view.row_type(row)
	var at: Vector2i = view.row_pos(row)
	return Vector2i(
		(at.x - view.type_foot_w[type] * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE,
		(at.y - view.type_foot_h[type] * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE
	)
