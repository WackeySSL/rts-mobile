class_name MissionMarkers
extends Node2D
## The mission's marks on the ground (ADR 0056 section 14, plan row P711b), at z 5: over the fog
## (4), since the mission tells the player where to go, and under the sorted rows (10).
## - Every area an ACTIVE objective names (`Obj.AREA`, and an ACTIVE VISIT's listed areas not yet
##   visited, P723b) is outlined: its border runs along the tile edges, one point per tile corner,
##   each lifted by the relief at that corner (`WorldSort.relief`), so the line climbs a plateau
##   with the ground. A dark outline under a light stroke, both in dp.
## - A named target, every living building of the group of an ACTIVE DESTROY_GROUP objective, gets
##   a ring round its footprint only while the local player sees it (`BuildingLayer.is_seen`, any
##   cell of the footprint) or, out of sight, at its last-seen record (`ghost_id`). An unseen target
##   never seen gets none (the fog rules hold).
## The outlines are made again only when the objectives' states, the relief or the match change, and
## the rings only on a new snapshot; a frame between draws what it holds and allocates nothing. With
## no mission (`mission_period` 0) it draws nothing. The radar's outlines are MinimapImage's.

const Z_MARKERS: int = 5
const STROKE_DP: float = 2.5
const COLOUR: Color = Color("F2F4F5")  ## The light stroke; FeedbackStyle.OUTLINE under it.
const RING_COLOUR: Color = Color("F5B93C")  ## The target ring's amber, on a dark outline.
const RING_POINTS: int = 40

@export var runner: MatchRunner
## The unit layer, for its WorldSort's relief.
@export var unit_layer: UnitLayer

var builds: int = 0  ## Outline rebuilds, for the tests.

## One closed polyline per outlined area, px, lifted.
var _outlines: Array[PackedVector2Array] = []
## Per ring, its centre (px, lifted) and its half-axes; filled on a new snapshot.
var _ring_at: PackedVector2Array = PackedVector2Array()
var _ring_size: PackedVector2Array = PackedVector2Array()
var _rings: int = 0
var _unit: PackedVector2Array = PackedVector2Array()  ## The unit circle, closed.
var _ring: PackedVector2Array = PackedVector2Array()  ## A ring's points, reused.
var _states: PackedInt32Array = PackedInt32Array()  ## The objective states the outlines are for.
var _visits: int = 0  ## And the VISIT progress (`visit_key`).
var _relief_version: int = -1
var _serial: int = -1
var _tick: int = -1


func _init() -> void:
	z_index = Z_MARKERS
	z_as_relative = false
	for step: int in RING_POINTS + 1:
		_unit.append(Vector2.from_angle(TAU * step / RING_POINTS))
	_ring.resize(RING_POINTS + 1)


func _process(_delta: float) -> void:
	refresh()


## Brings the outlines and the rings up to the runner's snapshot (what each frame does).
func refresh() -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return
	var relief: int = unit_layer.world_sort.relief_version if unit_layer != null else 0
	var visits: int = visit_key(snap)
	if (
		snap.match_serial != _serial
		or relief != _relief_version
		or snap.mission_obj_state != _states
		or visits != _visits
	):
		_serial = snap.match_serial
		_relief_version = relief
		_states = snap.mission_obj_state
		_visits = visits
		_build_outlines(snap)
		queue_redraw()
	if snap.tick != _tick:
		_tick = snap.tick
		var had: int = _rings
		_find_rings(snap)
		if _rings > 0 or had > 0:
			queue_redraw()


## How many outlines and rings it holds now.
func outline_count() -> int:
	return _outlines.size()


func ring_count() -> int:
	return _rings


## The outlined areas: one closed polyline per area, px.
func outlines() -> Array[PackedVector2Array]:
	return _outlines


func ring_centre(index: int) -> Vector2:
	return _ring_at[index]


## The areas the ACTIVE objectives name, each once, ascending: what the ground and the radar
## outline. An ACTIVE VISIT names its listed areas that are not visited yet (bit k of its progress
## clear for its k-th listed area, P723b).
static func active_areas(snap: MatchSnapshot) -> PackedInt32Array:
	var areas: PackedInt32Array = PackedInt32Array()
	var records: PackedInt32Array = snap.mission_objectives
	var stride: int = MissionLoad.Obj.STRIDE
	for objective: int in snap.mission_obj_state.size():
		if snap.mission_obj_state[objective] != MissionObjectiveDef.State.ACTIVE:
			continue
		var at: int = objective * stride
		var area: int = records[at + MissionLoad.Obj.AREA]
		if area >= 0 and not areas.has(area):
			areas.append(area)
		if records[at + MissionLoad.Obj.KIND] != MissionObjectiveDef.Kind.VISIT:
			continue
		var first: int = records[at + MissionLoad.Obj.LIST_FIRST]
		var visited: int = snap.mission_obj_progress[objective]
		for entry: int in records[at + MissionLoad.Obj.LIST_COUNT]:
			var listed: int = snap.mission_obj_list[first + entry]
			if visited & (1 << entry) == 0 and not areas.has(listed):
				areas.append(listed)
	areas.sort()
	return areas


## A key of every VISIT's progress bits: the outlines are made again when it changes, as when the
## objective states do. No allocation.
static func visit_key(snap: MatchSnapshot) -> int:
	var key: int = 0
	var records: PackedInt32Array = snap.mission_objectives
	var stride: int = MissionLoad.Obj.STRIDE
	for objective: int in snap.mission_obj_progress.size():
		if records[objective * stride + MissionLoad.Obj.KIND] == MissionObjectiveDef.Kind.VISIT:
			key = key * 257 + snap.mission_obj_progress[objective] + 1
	return key


## The border of area `area` in milli-tiles, one point per tile corner, closed: along the top edge,
## down the right, back along the bottom and up the left.
static func border_points(snap: MatchSnapshot, area: int) -> PackedVector2Array:
	var at: int = area * MissionLoad.Area.STRIDE
	var x0: int = snap.mission_areas[at + MissionLoad.Area.X0]
	var y0: int = snap.mission_areas[at + MissionLoad.Area.Y0]
	var x1: int = snap.mission_areas[at + MissionLoad.Area.X1]
	var y1: int = snap.mission_areas[at + MissionLoad.Area.Y1]
	var milli: float = float(World.MILLI_PER_TILE)
	var points: PackedVector2Array = PackedVector2Array()
	for x: int in range(x0, x1):
		points.append(Vector2(x, y0) * milli)
	for y: int in range(y0, y1):
		points.append(Vector2(x1, y) * milli)
	for x: int in range(x1, x0, -1):
		points.append(Vector2(x, y1) * milli)
	for y: int in range(y1, y0, -1):
		points.append(Vector2(x0, y) * milli)
	points.append(Vector2(x0, y0) * milli)
	return points


func _build_outlines(snap: MatchSnapshot) -> void:
	builds += 1
	_outlines.clear()
	if snap.mission_period == 0:
		return
	var relief: ReliefField = unit_layer.world_sort.relief if unit_layer != null else null
	for area: int in active_areas(snap):
		var line: PackedVector2Array = PackedVector2Array()
		for ground: Vector2 in border_points(snap, area):
			var px: Vector2 = IsoProjection.ground_to_px(int(ground.x), int(ground.y))
			if relief != null:
				px.y -= relief.lift_at(int(ground.x), int(ground.y))
			line.append(px)
		_outlines.append(line)


## The rings of this snapshot: the named targets the local player sees or remembers.
func _find_rings(snap: MatchSnapshot) -> void:
	_rings = 0
	if snap.mission_period == 0:
		return
	var player: int = FogLayer.local_player_of(runner)
	var records: PackedInt32Array = snap.mission_objectives
	var stride: int = MissionLoad.Obj.STRIDE
	for objective: int in snap.mission_obj_state.size():
		var kind: int = records[objective * stride + MissionLoad.Obj.KIND]
		if (
			snap.mission_obj_state[objective] != MissionObjectiveDef.State.ACTIVE
			or kind != MissionObjectiveDef.Kind.DESTROY_GROUP
		):
			continue
		var group: int = records[objective * stride + MissionLoad.Obj.GROUP]
		var first: int = snap.mission_groups[
			group * MissionLoad.Group.STRIDE + MissionLoad.Group.FIRST
		]
		for slot: int in range(first, first + snap.mission_group_size[group]):
			_ring_for(snap, player, snap.mission_member_id[slot])


## One target's ring, where the player sees it or last saw it; none when neither.
@warning_ignore("integer_division")
func _ring_for(snap: MatchSnapshot, player: int, id: int) -> void:
	var row: int = snap.index_of(id)
	if row >= 0 and snap.hp[row] > 0 and snap.type_foot_w[snap.type_index[row]] > 0:
		if BuildingLayer.is_seen(snap, player, row):
			var foot: Rect2i = BuildingLayer.footprint_of(snap, row)
			_add_ring(snap.pos_x[row], snap.pos_y[row], foot.size)
			return
	var cap: int = snap.ghost_id.size() / maxi(snap.ghost_count.size(), 1)
	if player < 0 or player >= snap.ghost_count.size():
		return
	for record: int in snap.ghost_count[player]:
		var at: int = player * cap + record
		if snap.ghost_id[at] != id:
			continue
		var cell: int = snap.ghost_cell[at]
		var cols: int = maxi(snap.map_cols, 1)
		var type: int = snap.ghost_type[at]
		var size: Vector2i = Vector2i(snap.type_foot_w[type], snap.type_foot_h[type])
		var milli: int = World.MILLI_PER_TILE
		_add_ring((cell % cols) * milli + milli / 2, (cell / cols) * milli + milli / 2, size)
		return


@warning_ignore("integer_division")
func _add_ring(x: int, y: int, foot: Vector2i) -> void:
	if _ring_at.size() <= _rings:
		_ring_at.resize(_rings + 4)  # Grows a few times in a match, never per frame.
		_ring_size.resize(_rings + 4)
	var lift: int = unit_layer.world_sort.relief.lift_at(x, y) if unit_layer != null else 0
	_ring_at[_rings] = IsoProjection.ground_to_px(x, y) - Vector2(0.0, lift)
	_ring_size[_rings] = IsoProjection.ellipse_px(
		maxi(foot.x, foot.y) * World.MILLI_PER_TILE * 3 / 4
	)
	_rings += 1


func _draw() -> void:
	if _outlines.is_empty() and _rings == 0:
		return
	var unit: float = UiScale.base_px_per_dp() / get_canvas_transform().get_scale().x
	var stroke: float = STROKE_DP * unit
	var outline: float = stroke + FeedbackStyle.OUTLINE_DP * unit * 2.0
	for line: PackedVector2Array in _outlines:
		draw_polyline(line, FeedbackStyle.OUTLINE, outline, true)
		draw_polyline(line, COLOUR, stroke, true)
	for index: int in _rings:
		var centre: Vector2 = _ring_at[index]
		var semi: Vector2 = _ring_size[index]
		for step: int in RING_POINTS + 1:
			_ring[step] = centre + _unit[step] * semi
		draw_polyline(_ring, FeedbackStyle.OUTLINE, outline, true)
		draw_polyline(_ring, RING_COLOUR, stroke, true)
