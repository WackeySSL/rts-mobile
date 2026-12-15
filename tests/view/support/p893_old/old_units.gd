extends UnitLayer
## The reference of plan P893a's same-picture suite (`tests/view/test_p893_same_picture.gd`):
## the methods P893a changed, with their bodies from before it (OldUnits). Not a suite.

const OldSilhouette: GDScript = preload("res://tests/view/support/p893_old/old_silhouette.gd")
const OldDocks: GDScript = preload("res://tests/view/support/p893_old/old_docks.gd")

var passes: int = 0  ## The passes `_update_rigs` has made (this reference's own count).


func _init() -> void:
	docks = OldDocks.new()


## A rig with the old silhouettes from the moment it is made, so even its first step (in
## `_merge`'s `_update_rigs`, inside `_sync_rigs`) and every step after a pooled take's `reset`
## run the old code.
func _make_rig(kind: int) -> Rig:
	var rig: Rig = super(kind)
	if rig.silhouette != null:
		rig.silhouette = OldSilhouette.of(rig.silhouette)
	return rig


## A merge as it was before P211: always followed by a full pass at step 0, even with no new row
## (the new `_merge` places only the rows it made, and the inherited call may have done so).
func _merge(snap: MatchSnapshot) -> void:
	var before: int = passes
	super(snap)
	if passes == before:
		_update_rigs(snap, 0.0)


func _process(delta: float) -> void:
	var snap: MatchSnapshot = _sync_rigs()
	if snap != null:
		_update_rigs(snap, delta)
		_kick_rigs(snap)
		_write_damage()
		old_follow_all(snap, _rigs, _dp_px, camera, world_sort)
		if not _ringed.is_empty() and camera.zoom.x != _ring_zoom:
			_refresh_rings(snap)


static func old_follow_all(
	snap: MatchSnapshot, rigs: Array[Node2D], dp_px: float, camera: Camera2D, world_sort: WorldSort
) -> void:
	var unit: float = dp_px / (camera.zoom.x if camera != null else 1.0)
	for row: int in rigs.size():
		var rig: UnitLayer.Rig = rigs[row] as UnitLayer.Rig
		if rig != null and rig.cargo != null:
			var type: int = snap.type_index[row]
			var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
			var ring: float = RingSize.semi_px(sheet, unit) * IsoProjection.GROUND_FLATTEN
			rig.cargo.follow(
				snap.cargo[row],
				snap.type_harvest[type],
				unit,
				ring + TankerCargo.GAP_DP * unit + rig.shift.y
			)


## The lift as `ReliefField.lift_between` read it before P893a: `Relief.lift_px` at the point.
static func old_lift(field: ReliefField, x0: int, y0: int, x1: int, y1: int, alpha: float) -> int:
	if field.cols <= 0:
		return 0
	var x: int = x0 + int(float(x1 - x0) * alpha)
	var y: int = y0 + int(float(y1 - y0) * alpha)
	return Relief.lift_px(field.height, field.cols, field.ramps, x, y, field.by_cell)


func _update_rigs(snap: MatchSnapshot, delta: float) -> void:
	passes += 1
	var alpha: float = runner.alpha()
	var step: float = turn_rate * delta
	var prev_x: PackedInt32Array = snap.prev_pos_x
	var prev_y: PackedInt32Array = snap.prev_pos_y
	var cur_x: PackedInt32Array = snap.pos_x
	var cur_y: PackedInt32Array = snap.pos_y
	var types: PackedInt32Array = snap.type_index
	var speeds: PackedInt32Array = snap.type_speed
	var targets: PackedInt32Array = snap.target
	var target_rows: PackedInt32Array = snap.target_row
	var ids: PackedInt32Array = snap.unit_id
	var rigs: Array[Node2D] = _rigs
	var layers: Array[Sprite2D] = _layers
	var owners: PackedInt32Array = snap.owner
	var player: int = FogLayer.local_player_of(runner)
	var fog: FogGrid = snap.fog
	var fogged: bool = not reveal_enemies and FogLayer.covers(fog, player)
	var counts: PackedInt32Array = fog.visible
	var counts_at: int = (player - 1) * fog.cells
	var view: Rect2 = Rect2()
	if camera != null:
		view = camera.visible_world_rect().grow(IDLE_MARGIN_PX)
	var idle_ms: float = _rig_life.idle_clock(snap, alpha)
	var armours: PackedInt32Array = snap.type_armour
	var orders: PackedInt32Array = snap.order
	var reduced: bool = life.reduced
	var cells: PackedInt32Array = snap.deploy_cell
	var readies: PackedInt32Array = snap.ready_tick
	var field: ReliefField = world_sort.relief
	var lifting: bool = not field.flat()
	docks.begin(snap, world_sort, player, idle_ms, life, reveal_enemies)
	_poses.begin(snap.tick, alpha, idle_ms, _walk, ids, targets)
	for row: int in rigs.size():
		if rigs[row] == null:
			continue
		var from: Vector2 = IsoProjection.ground_to_px(prev_x[row], prev_y[row])
		var to: Vector2 = IsoProjection.ground_to_px(cur_x[row], cur_y[row])
		var at: Vector2 = from.lerp(to, alpha) + docks.offset_px(row, from.lerp(to, alpha))
		var lift: int = 0
		if lifting:
			lift = old_lift(field, prev_x[row], prev_y[row], cur_x[row], cur_y[row], alpha)
			if (rigs[row] as Rig).lift_to(lift):
				RigShadow.show(world_sort, rigs[row], _sheets[row], _heading[row], owners[row])
		var sorted_at: Vector2 = at + Vector2(0.0, Relief.pad_px(lift)) if lift > 0 else at
		if rigs[row].position != sorted_at:
			rigs[row].position = sorted_at
		var fold: int = DeployView.NONE
		if cells[row] > 0 and readies[row] > 0:
			fold = DeployView.hull_step(snap, row, idle_ms, life)
		var shown: bool = fold != DeployView.HIDDEN
		if fogged and owners[row] != player:
			shown = shown and counts[counts_at + snap.cell_of(cur_x[row], cur_y[row])] > 0
		if rigs[row].visible != shown:
			rigs[row].visible = shown
			if shown and (rigs[row] as Rig).damage != null:
				var seen: VehicleDamage.Parts = (rigs[row] as Rig).damage
				if seen.stale:
					var placed: int = VehicleDamage.place(seen, life.damage_loose)
					_follow_writes += placed
					_rig_life.writes += placed
				_queue_damage(rigs[row] as Rig)
		if walls != null and (rigs[row] as Rig).silhouette != null:
			(rigs[row] as Rig).silhouette.step(snap, row, walls, shown and lift == 0)
		var moved_x: int = cur_x[row] - prev_x[row]
		var moved_y: int = cur_y[row] - prev_y[row]
		var moved: int = moved_x * moved_x + moved_y * moved_y
		var speed: int = speeds[types[row]]
		var walking: bool = moved > 0 and 4 * moved >= speed * speed
		if walking:
			_aim[row] = atan2(float(moved_y), float(moved_x))
		_aim[row] = docks.heading(row, _aim[row])
		if fold >= 0:
			_aim[row] = DeployView.heading_rad(life)
		var posed: RigLife.Pose = (rigs[row] as Rig).pose
		if posed.quarter > 0:
			var hull: Sprite2D = layers[row * PARTS + HULL]
			_poses.step(
				row,
				posed,
				(rigs[row] as Rig).idle,
				hull,
				moved,
				walking,
				shown and view.has_point(at)
			)
		var stands: bool = (
			moved == 0
			and targets[row] == 0
			and armours[types[row]] != World.Armour.INFANTRY
			and not reduced
		)
		var drives: bool = (
			walking
			and orders[row] != World.Order.IDLE
			and armours[types[row]] != World.Armour.INFANTRY
			and not reduced
		)
		var idle: RigLife.Idle = (rigs[row] as Rig).idle
		if stands or drives or idle.live:
			var changed: int = _rig_life.idle_step(
				idle, ids[row], idle_ms, stands, drives, shown and view.has_point(at)
			)
			if changed != 0:
				_apply_idle(row, changed, owners[row])
		var seen: int = target_rows[row]
		var turret: Sprite2D = layers[row * PARTS + TURRET]
		var bearing: float = 0.0
		if seen >= 0:
			bearing = atan2(
				lerpf(prev_y[seen], cur_y[seen], alpha) - lerpf(prev_y[row], cur_y[row], alpha),
				lerpf(prev_x[seen], cur_x[seen], alpha) - lerpf(prev_x[row], cur_x[row], alpha)
			)
			if turret == null:
				_aim[row] = bearing
		if _heading[row] != _aim[row]:
			var turn: float = angle_difference(_heading[row], _aim[row])
			_heading[row] = (
				_aim[row] if absf(turn) <= step else _heading[row] + signf(turn) * step
			)
			_show_hull(row, owners[row])
		var braced: int = fold if fold >= 0 and _heading[row] == _aim[row] else DeployView.NONE
		if braced != (rigs[row] as Rig).brace:
			_show_brace(row, owners[row], braced)
		if turret == null:
			continue
		var want: float = _heading[row]
		if seen >= 0:
			want = bearing
		elif targets[row] != 0:
			want = _turret[row]
		# P896 (after P893a): a SHOT turns the turret to the shot's own bearing at once, in the old
		# path as in the new one; this suite compares what P893a changed, and the snap is not that.
		# `_shots` is the inherited `TurretAim`, filled by the inherited `_on_ticked`.
		var fired: float = _shots.bearing(snap.unit_id[row])
		var reach: float = step if is_nan(fired) else INF
		want = want if is_nan(fired) else fired
		if _turret[row] != want:
			var swing: float = angle_difference(_turret[row], want)
			_turret[row] = want if absf(swing) <= reach else _turret[row] + signf(swing) * step
			_show_turret(row, owners[row])
	_shots.clear()
