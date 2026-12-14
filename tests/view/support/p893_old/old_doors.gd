extends BuildingDoors
## The reference of plan P893a's same-picture suite (`tests/view/test_p893_same_picture.gd`):
## the methods P893a changed, with their bodies from before it (OldDoors). Not a suite.


func play(
	world_sort: WorldSort,
	snap: MatchSnapshot,
	alpha: float,
	life: LifeSettings,
	docks: DockView = null
) -> void:
	var column: PackedInt32Array = exit_column(snap)
	var now_ms: float = LifeClock.ms(snap, alpha)
	var tick_ms: float = LifeClock.tick_ms(snap.tick)
	for entry: BuildingLayer.Entry in doors:
		if not entry.shown:
			continue
		var door: Door = entry.door
		var row: int = entry.row
		var frame: int = HIDDEN
		var gate: int = column[row] if row < column.size() else 0
		var gone: bool = snap.build_left[row] > 0 or entry.stage_shown >= BuildingDamage.KRITISK
		var offline: bool = snap.offline_until[row] > snap.tick
		if door.arm:
			var busy: bool = docks != null and docks.bay_busy(snap.unit_id[row])
			frame = _arm_frame(door, gone, offline, busy, tick_ms, now_ms, life)
		elif gone or offline:
			_rest(door)
		elif gate > 0:
			door.span = maxi(door.span, gate)
			door.hold_from_ms = -1.0
			door.close_from_ms = -1.0
			var done: float = (float(door.span - gate) + alpha) / float(door.span)
			frame = open_frame(done, door.frames)
		elif door.span > 0 or door.hold_from_ms >= 0.0 or door.close_from_ms >= 0.0:
			frame = _after_open(
				door, old_leaving_inside(snap, column, entry.tiles), tick_ms, now_ms, life
			)
		if frame != door.shown:
			_show(world_sort, door, frame)


func old_leaving_inside(snap: MatchSnapshot, column: PackedInt32Array, tiles: Rect2i) -> bool:
	var left: int = tiles.position.x * World.MILLI_PER_TILE
	var top: int = tiles.position.y * World.MILLI_PER_TILE
	var right: int = tiles.end.x * World.MILLI_PER_TILE
	var bottom: int = tiles.end.y * World.MILLI_PER_TILE
	var speeds: PackedInt32Array = snap.type_speed
	for row: int in mini(column.size(), snap.pos_x.size()):
		if column[row] <= 0 or speeds[snap.type_index[row]] <= 0:
			continue
		var x: int = snap.pos_x[row]
		var y: int = snap.pos_y[row]
		if x >= left and x < right and y >= top and y < bottom:
			return true
	return false
