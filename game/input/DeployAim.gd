class_name DeployAim
extends RefCounted
## The deploy aim's own rules (plan P861, ADR 0063 section 8): `PlacementController` runs the aim as
## its deploy mode (`begin_deploy`), so the ghost, its gestures, the edge pan, the check mark and
## the X, the exclusion with the strike aim and the order aims and the turn of the phone are
## placement's. This holds what differs: which vehicle (`id`, the lowest own id the DEPLOY button
## acts on, `DeployOrder.target`), where the ghost starts (the footprint centred on the vehicle's
## tile, kept inside the map), when the aim ends by itself (the vehicle dies, sets up or leaves the
## selection) and the verdict. The verdict is `PlayerView.deploy_placement`'s, worked out from the
## snapshot: `Placement.known_reason` over what the local player knows (`known_input`, the same
## input `PlayerView._known_input` builds from the World: own and seen rows, the last-seen records,
## the footprints of own vehicles that set up), with `PlayerView.COMMAND_LAG_TICKS`. No reach. The
## input is built once per snapshot, so a drag judges each tile against the same one.
## View state only: the Command leaves through `PlacementController.confirm`, one DEPLOY.

var id: int = 0  ## The vehicle the aim deploys, 0 while no aim runs.

var _input: PlacementInput = null  ## `known_input` of the snapshot `_from`.
var _from: MatchSnapshot = null


## The DEPLOY button: starts the aim for the selection's vehicle, or ends the one that runs.
static func toggle(placement: PlacementController, ids: PackedInt32Array) -> void:
	if placement == null:
		return
	if placement.active and placement.deploy.id != 0:
		placement.cancel()
		return
	var snap: MatchSnapshot = null if placement.runner == null else placement.runner.snapshot
	var player: int = placement.runner.scenario.local_player if snap != null else 0
	var row: int = DeployOrder.target(snap, ids, player)
	if row >= 0 and not DeployOrder.is_setting_up(snap, row):
		placement.begin_deploy(snap.unit_id[row])


## The vehicle's row while the aim may run: own, alive, a deployer, not setting up and still in
## `ids` (the selection); -1 otherwise.
func row(snap: MatchSnapshot, player: int, ids: PackedInt32Array) -> int:
	return row_of(snap, player, ids, id)


## `row` for the vehicle `vehicle_id`.
static func row_of(snap: MatchSnapshot, player: int, ids: PackedInt32Array, vehicle_id: int) -> int:
	if snap == null or vehicle_id == 0 or not ids.has(vehicle_id):
		return -1
	var at: int = DeployOrder.target(snap, PackedInt32Array([vehicle_id]), player)
	return -1 if at < 0 or DeployOrder.is_setting_up(snap, at) else at


## The tile that holds the footprint's centre as the aim starts: the vehicle's tile, moved in so a
## footprint of `foot` lies inside the map.
@warning_ignore("integer_division")
static func start_tile(snap: MatchSnapshot, at: int, foot: Vector2i) -> Vector2i:
	var tile: Vector2i = Vector2i(snap.pos_x[at], snap.pos_y[at]) / World.MILLI_PER_TILE
	var half: Vector2i = foot / 2
	return Vector2i(
		clampi(tile.x, half.x, maxi(half.x, snap.map_cols - foot.x + half.x)),
		clampi(tile.y, half.y, maxi(half.y, snap.map_rows - foot.y + half.y))
	)


## The Reason a DEPLOY of the vehicle in row `at` with the footprint's top-left tile at `origin`
## gets by what `player` knows, as `PlayerView.deploy_placement` with the command lag.
func judge(snap: MatchSnapshot, player: int, at: int, origin: Vector2i) -> int:
	var target: int = snap.type_deploys_to[snap.type_index[at]]
	if _from != snap:
		_from = snap
		_input = known_input(snap, player)
	return Placement.known_reason(
		_input, player, target, origin.x, origin.y, PlayerView.COMMAND_LAG_TICKS, at
	)


## Forgets the vehicle and the input.
func clear() -> void:
	id = 0
	_input = null
	_from = null


## What `player` knows of the snapshot's map, as `PlayerView._known_input` builds it from the World
## (`PlacementKnown.build`): the rows it owns or sees now (`Targeting.sees`' cell rule over the
## snapshot's fog), its last-seen records (`ghost_*`, the centre of each footprint) and the
## footprints its own vehicles hold while they set up.
@warning_ignore("integer_division")
static func known_input(snap: MatchSnapshot, player: int) -> PlacementInput:
	var input: PlacementInput = snap.placement_input()
	var shown: PackedByteArray = PackedByteArray()
	shown.resize(snap.unit_count())
	var reserved: Array[Rect2i] = []
	for at: int in snap.unit_count():
		if snap.owner[at] != player:
			shown[at] = 1 if _sees(snap.fog, player, snap.pos_x[at], snap.pos_y[at]) else 0
			continue
		shown[at] = 1
		var spot: int = snap.deploy_cell[at] - 1
		var target: int = _entry(snap.type_deploys_to, snap.type_index[at])
		if spot >= 0 and target >= 0 and snap.ready_tick[at] > 0 and snap.map_cols > 0:
			reserved.append(
				Rect2i(
					spot % snap.map_cols,
					spot / snap.map_cols,
					_entry(snap.type_foot_w, target),
					_entry(snap.type_foot_h, target)
				)
			)
	var kinds: PackedInt32Array = PackedInt32Array()
	var owners: PackedInt32Array = PackedInt32Array()
	var xs: PackedInt32Array = PackedInt32Array()
	var ys: PackedInt32Array = PackedInt32Array()
	var counts: PackedInt32Array = snap.ghost_count
	if player >= 1 and player < counts.size() and snap.map_cols > 0:
		var cap: int = snap.ghost_id.size() / counts.size()
		for record: int in range(player * cap, player * cap + clampi(counts[player], 0, cap)):
			var type: int = snap.ghost_type[record]
			var wide: int = _entry(snap.type_foot_w, type)
			var high: int = _entry(snap.type_foot_h, type)
			if wide < 1 or high < 1:
				continue
			var cell: int = snap.ghost_cell[record]
			kinds.append(type)
			owners.append(snap.ghost_owner[record])
			xs.append(cell % snap.map_cols * World.MILLI_PER_TILE + wide % 2 * World.TILE_CENTRE)
			ys.append(cell / snap.map_cols * World.MILLI_PER_TILE + high % 2 * World.TILE_CENTRE)
	return PlacementKnown.build(
		input, snap.terrain_cost, player, shown, kinds, owners, xs, ys, reserved
	)


## `Targeting.sees` over a fog copy: the cell holding the point is visible to `player` now; a
## player the fog has no block for sees everything.
@warning_ignore("integer_division")
static func _sees(fog: FogGrid, player: int, x: int, y: int) -> bool:
	var cols: int = fog.cols
	var lines: int = fog.rows
	if (
		player < 1
		or player > fog.player_count
		or cols < 1
		or lines < 1
		or fog.cells != cols * lines
	):
		return true
	var tile: int = World.MILLI_PER_TILE
	var cell: int = (
		clampi(FixedMath.centre_side(y, lines * tile) / tile, 0, lines - 1) * cols
		+ clampi(FixedMath.centre_side(x, cols * tile) / tile, 0, cols - 1)
	)
	return fog.visible[(player - 1) * fog.cells + cell] > 0


static func _entry(table: PackedInt32Array, index: int) -> int:
	return table[index] if index >= 0 and index < table.size() else -1
