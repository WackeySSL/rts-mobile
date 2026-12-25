extends UnitLayer
## The reference of `test_unit_layer_still_same.gd` (row 274): `UnitLayer._update_rigs`
## as it was when it placed every rig in every frame, byte for byte. Not a suite.


func _update_rigs(snap: MatchSnapshot, delta: float) -> void:
	var only: PackedInt32Array = _only  # A merge's: just its new rows, and `_shots` is kept.
	var whole: bool = only.is_empty()
	rig_passes += int(whole)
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
	# The fog hides an enemy rig on a tile the local player does not see. The tile is the one of
	# the unit's position in this tick (`snapshot.cell_of`), so the flag changes per tick.
	var owners: PackedInt32Array = snap.owner
	var player: int = FogLayer.local_player_of(runner)
	var fog: FogGrid = snap.fog
	var fogged: bool = not reveal_enemies and FogLayer.covers(fog, player)
	var counts: PackedInt32Array = fog.visible
	var counts_at: int = (player - 1) * fog.cells
	# Idle life (P140): the view rect, grown by a tile, and the clock that never goes back.
	var view: Rect2 = Rect2()  # Without a camera nothing is in view.
	if camera != null:
		view = camera.visible_world_rect().grow(IDLE_MARGIN_PX)
	var idle_ms: float = _rig_life.idle_clock(snap, alpha)
	var armours: PackedInt32Array = snap.type_armour
	var orders: PackedInt32Array = snap.order
	var reduced: bool = life.reduced
	var cells: PackedInt32Array = snap.deploy_cell  # P863: only a deploying row asks DeployView.
	var readies: PackedInt32Array = snap.ready_tick
	var field: ReliefField = world_sort.relief
	var lifting: bool = not field.flat()
	docks.begin(snap, world_sort, player, idle_ms, life, reveal_enemies)
	var docking: PackedByteArray = docks.touched  # P893a: only these rows ask the docks.
	_poses.begin(snap.tick, alpha, idle_ms, _walk, ids, targets)
	var no_shots: bool = _shots.is_empty()  # Most frames: no bearing to look up per turret.
	# The stagger (row 249): on a publish frame half the rigs skip the hull side of their flip work
	# (idle, silhouette, heading, hull, brace) and do it next frame (`FlipStagger`); what a tick's
	# pair gives them (aim, poses) is taken in every frame.
	# Position, visibility, turret and ring are never skipped.
	if whole:
		_flips.begin(stagger, snap.tick, delta)
	if _framing and whole:
		sink.mark(PhaseMarks.UNIT_LOOP)
	for index: int in rigs.size() if whole else only.size():
		var row: int = index if whole else only[index]
		var node: Node2D = rigs[row]
		if node == null:
			continue  # A building: BuildingLayer draws it.
		var rig: Rig = node as Rig
		var flip: int = _flips.take(row) if whole else FlipStagger.RUN
		var skip: bool = flip == FlipStagger.SKIP  # This rig's hull side waits for the next frame.
		var row_step: float = (
			step + (turn_rate * _flips.catch_up_s if flip == FlipStagger.CATCH_UP else 0.0)
		)
		var from: Vector2 = IsoProjection.ground_to_px(prev_x[row], prev_y[row])
		var to: Vector2 = IsoProjection.ground_to_px(cur_x[row], cur_y[row])
		var at: Vector2 = from.lerp(to, alpha)
		if docking[row] != 0:
			at += docks.offset_px(row, at)
		var lift: int = 0
		if lifting:  # A standing rig reads its last lift again (P893a).
			lift = rig.lift_between(field, prev_x[row], prev_y[row], cur_x[row], cur_y[row], alpha)
			if rig.lift_to(lift):
				RigShadow.show(world_sort, node, _sheets[row], _heading[row], owners[row])
		var sorted_at: Vector2 = at + Vector2(0.0, Relief.pad_px(lift)) if lift > 0 else at
		if node.position != sorted_at:
			node.position = sorted_at
		var fold: int = DeployView.NONE  # P863: the brace step, or HIDDEN; on the idle clock.
		if cells[row] > 0 and readies[row] > 0:
			fold = DeployView.hull_step(snap, row, idle_ms, life)
		var shown: bool = fold != DeployView.HIDDEN
		if fogged and owners[row] != player:
			shown = shown and counts[counts_at + snap.cell_of(cur_x[row], cur_y[row])] > 0
		if node.visible != shown:
			node.visible = shown
			if shown and rig.damage != null:
				var seen: VehicleDamage.Parts = rig.damage
				if seen.stale:  # Turned while hidden: placed at the frame of now, never deferred.
					var placed: int = VehicleDamage.place(seen, life.damage_loose)
					_follow_writes += placed
					_rig_life.writes += placed
				_queue_damage(rig)  # A stage that changed meanwhile.
		if not skip and walls != null and rig.silhouette != null:
			rig.silhouette.step(snap, row, walls, shown and lift == 0)
		var seen: int = target_rows[row]
		var turret: Sprite2D = layers[row * PARTS + TURRET]
		var bearing: float = 0.0  # To the target as drawn, from rig to rig, on the grid.
		if seen >= 0:
			bearing = atan2(
				lerpf(prev_y[seen], cur_y[seen], alpha) - lerpf(prev_y[row], cur_y[row], alpha),
				lerpf(prev_x[seen], cur_x[seen], alpha) - lerpf(prev_x[row], cur_x[row], alpha)
			)
		# What a tick's pair gives the hull (the aim it moved to, a squad's step of the walk and its
		# pose) is taken in every frame, also by a rig whose writes wait: no tick's input is lost.
		# A unit that stood still last tick keeps its heading. So does one that moved under half a
		# full step: the step onto its goal is an integer remainder and can point anywhere.
		var moved_x: int = cur_x[row] - prev_x[row]
		var moved_y: int = cur_y[row] - prev_y[row]
		var moved: int = moved_x * moved_x + moved_y * moved_y
		var speed: int = speeds[types[row]]
		var walking: bool = moved > 0 and 4 * moved >= speed * speed
		if walking:
			_aim[row] = atan2(float(moved_y), float(moved_x))
		if docking[row] != 0:
			_aim[row] = docks.heading(row, _aim[row])  # Side-on at the bay; as it was otherwise.
		if fold >= 0:
			_aim[row] = DeployView.heading_rad(life)  # An HQ vehicle turns to set up.
		var posed: RigLife.Pose = rig.pose
		if posed.quarter > 0:  # A squad with poses (P142).
			var hull: Sprite2D = layers[row * PARTS + HULL]
			if _poses.step(
				row, posed, rig.idle, hull, moved, walking, shown and view.has_point(at)
			):
				rig.touch()
		var on_hull: bool = _turret[row] == _heading[row]  # Before the hull turns.
		if not skip:
			var stands: bool = (  # A vehicle that stood still with no target is idle.
				moved == 0
				and targets[row] == 0
				and armours[types[row]] != World.Armour.INFANTRY
				and not reduced
			)
			# A vehicle that drove half a step or more last tick on an order rumbles (P140b); one pushed
			# with no order (after it arrives) and a creep under half a step neither drive nor stand.
			var drives: bool = (
				walking
				and orders[row] != World.Order.IDLE
				and armours[types[row]] != World.Armour.INFANTRY
				and not reduced
			)
			var idle: RigLife.Idle = rig.idle
			if stands or drives or idle.live:  # A rig that is at rest and fires is not asked.
				var changed: int = _rig_life.idle_step(
					idle, ids[row], idle_ms, stands, drives, shown and view.has_point(at)
				)
				if changed != 0:
					_apply_idle(row, changed, owners[row])
			if seen >= 0 and turret == null and not (walking and orders[row] == World.Order.ATTACK):
				_aim[row] = bearing  # The whole rig faces its target, but walks to an ordered one.
			if _heading[row] != _aim[row]:
				# Not rotate_toward: after a turn through +-PI it ends at the aim +- TAU, never equal.
				var turn: float = angle_difference(_heading[row], _aim[row])
				_heading[row] = (
					_aim[row] if absf(turn) <= row_step else _heading[row] + signf(turn) * row_step
				)
				_show_hull(row, owners[row])
			var braced: int = fold if fold >= 0 and _heading[row] == _aim[row] else DeployView.NONE
			if braced != rig.brace:
				_show_brace(row, owners[row], braced)
		if turret == null:
			continue
		# The turret follows the hull while there is no target, and eases to the bearing of one.
		# A target that is gone but still held (`target` not yet replaced by the sim) leaves it.
		var want: float = _heading[row]
		if seen >= 0:
			want = bearing
		elif targets[row] != 0:
			want = _turret[row]
		var fired: float = NAN if no_shots else _shots.bearing(ids[row])  # A shot: the barrel (P896).
		# A turret that sits on the hull and follows it turns as far as the hull did (a rig that
		# caught up turned two frames at once); one that aims at a target, or trails, keeps its step.
		var turn_by: float = row_step if on_hull and seen < 0 and targets[row] == 0 else step
		var reach: float = turn_by if is_nan(fired) else INF
		want = want if is_nan(fired) else fired
		if _turret[row] != want:
			var swing: float = angle_difference(_turret[row], want)
			_turret[row] = want if absf(swing) <= reach else _turret[row] + signf(swing) * turn_by
			_show_turret(row, owners[row])
	if whole:
		_shots.clear()
	_walk_all_silhouettes()


## The merge frame's catch-up asked every rig, as `RigSilhouette.catch_up` did before row 274.
func _walk_all_silhouettes() -> void:
	_walled_count = 0
	for row: int in _rigs.size():
		if walls != null and _rigs[row] != null and (_rigs[row] as Rig).silhouette != null:
			_walled[_walled_count] = row
			_walled_count += 1
