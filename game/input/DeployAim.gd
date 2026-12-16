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
## the footprints of own and seen vehicles that set up), with `PlayerView.COMMAND_LAG_TICKS`. No
## reach. It is judged once per tile change (ADR 0063 section 8), never per tick; the input is built
## at most once per snapshot, on the bare-terrain ground kept for the match
## (`PlacementKnown.bare_ground`).
## While the vehicle still rolls out of its factory (`exit_left` above 0) the sim drops a DEPLOY
## (`Deploy._can_deploy`), so the check mark waits (`rolling_out`).
## View state only: the Command leaves through `PlacementController.confirm`, one DEPLOY.

var id: int = 0  ## The vehicle the aim deploys, 0 while no aim runs.

var _input: PlacementInput = null  ## `known_input` of the snapshot `_from`.
var _from_tick: int = -1  ## The tick and match of the snapshot `_input` is from; -1: none. Numbers,
var _from_serial: int = -1  ## not the snapshot, so the aim never keeps a published one alive.
var _ground: PackedByteArray = PackedByteArray()  ## The bare ground of match `_ground_serial`.
var _ground_serial: int = -1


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
	if _from_tick != snap.tick or _from_serial != snap.match_serial:
		_from_tick = snap.tick
		_from_serial = snap.match_serial
		if _ground_serial != snap.match_serial or _ground.is_empty():
			_ground_serial = snap.match_serial
			_ground = PlacementKnown.bare_ground(snap.placement_input(), snap.terrain_cost)
		_input = known_input(snap, player, _ground)
	return Placement.known_reason(
		_input, player, target, origin.x, origin.y, PlayerView.COMMAND_LAG_TICKS, at
	)


## Whether the vehicle in row `at` still rolls out of its factory: the sim drops a DEPLOY then.
static func rolling_out(snap: MatchSnapshot, at: int) -> bool:
	return at >= 0 and at < snap.exit_left.size() and snap.exit_left[at] > 0


## Forgets the vehicle and the input (the match's ground stays).
func clear() -> void:
	id = 0
	_input = null
	_from_tick = -1
	_from_serial = -1


## What `player` knows of the snapshot's map, as `PlayerView._known_input` builds it from the World
## (`PlacementKnown.build`): the rows it owns or sees now (`Targeting.sees`' cell rule over the
## snapshot's fog, inlined), its last-seen records (`ghost_*`, the centre of each footprint) and the
## footprints its own and its seen vehicles hold while they set up (never an unseen one's).
## `ground` is the match's bare ground, or empty to work it out.
@warning_ignore("integer_division")
static func known_input(
	snap: MatchSnapshot, player: int, ground: PackedByteArray = PackedByteArray()
) -> PlacementInput:
	var input: PlacementInput = snap.placement_input()
	var count: int = snap.unit_count()
	var owners: PackedInt32Array = snap.owner
	var types: PackedInt32Array = snap.type_index
	var xs: PackedInt32Array = snap.pos_x
	var ys: PackedInt32Array = snap.pos_y
	var spots: PackedInt32Array = snap.deploy_cell
	var readies: PackedInt32Array = snap.ready_tick
	var deploys_to: PackedInt32Array = snap.type_deploys_to
	var foot_w: PackedInt32Array = snap.type_foot_w
	var foot_h: PackedInt32Array = snap.type_foot_h
	var map_cols: int = snap.map_cols
	var fog: FogGrid = snap.fog
	var visible: PackedInt32Array = fog.visible
	var cols: int = fog.cols
	var lines: int = fog.rows
	var tile: int = World.MILLI_PER_TILE
	var sees_all: bool = (
		player < 1
		or player > fog.player_count
		or cols < 1
		or lines < 1
		or fog.cells != cols * lines
	)
	var block: int = (player - 1) * fog.cells
	var shown: PackedByteArray = PackedByteArray()
	shown.resize(count)
	var reserved: Array[Rect2i] = []
	for at: int in count:
		shown[at] = 1
		if owners[at] != player and not sees_all:
			# `Targeting.sees`, inlined: the cell holding the point, the border taken off past the
			# middle of the map (`FixedMath.centre_side`).
			var x: int = xs[at]
			var y: int = ys[at]
			if x % tile == 0 and x * 2 > cols * tile:
				x -= 1
			if y % tile == 0 and y * 2 > lines * tile:
				y -= 1
			var cell: int = clampi(y / tile, 0, lines - 1) * cols + clampi(x / tile, 0, cols - 1)
			if visible[block + cell] <= 0:
				shown[at] = 0
				continue
		# An own or a seen vehicle that sets up holds its footprint (P861b): a seen enemy's is
		# blocked in the sim as an own one's is, so the ghost must not read green on it.
		var spot: int = spots[at] - 1
		var type: int = types[at]
		var target: int = deploys_to[type] if type >= 0 and type < deploys_to.size() else -1
		if spot >= 0 and target >= 0 and readies[at] > 0 and map_cols > 0:
			reserved.append(
				Rect2i(
					spot % map_cols, spot / map_cols, _entry(foot_w, target), _entry(foot_h, target)
				)
			)
	var kinds: PackedInt32Array = PackedInt32Array()
	var ghost_owners: PackedInt32Array = PackedInt32Array()
	var ghost_xs: PackedInt32Array = PackedInt32Array()
	var ghost_ys: PackedInt32Array = PackedInt32Array()
	var counts: PackedInt32Array = snap.ghost_count
	if player >= 1 and player < counts.size() and map_cols > 0:
		var cap: int = snap.ghost_id.size() / counts.size()
		var ghost_types: PackedInt32Array = snap.ghost_type
		var ghost_cells: PackedInt32Array = snap.ghost_cell
		var ghost_by: PackedInt32Array = snap.ghost_owner
		for record: int in range(player * cap, player * cap + clampi(counts[player], 0, cap)):
			var type: int = ghost_types[record]
			var wide: int = _entry(foot_w, type)
			var high: int = _entry(foot_h, type)
			if wide < 1 or high < 1:
				continue
			var cell: int = ghost_cells[record]
			kinds.append(type)
			ghost_owners.append(ghost_by[record])
			ghost_xs.append(cell % map_cols * tile + wide % 2 * World.TILE_CENTRE)
			ghost_ys.append(cell / map_cols * tile + high % 2 * World.TILE_CENTRE)
	return PlacementKnown.build(
		input,
		snap.terrain_cost,
		player,
		shown,
		kinds,
		ghost_owners,
		ghost_xs,
		ghost_ys,
		reserved,
		ground
	)


static func _entry(table: PackedInt32Array, index: int) -> int:
	return table[index] if index >= 0 and index < table.size() else -1
