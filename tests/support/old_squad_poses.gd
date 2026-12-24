extends SquadPoses
## The squads' step as it was before row 283 guarded its two calls, byte for byte: the reference of
## `test_unit_layer_still_same.gd`. Not a suite.


func step(
	row: int,
	pose: RigLife.Pose,
	idle: RigLife.Idle,
	hull: Sprite2D,
	moved: int,
	walking: bool,
	in_view: bool
) -> bool:
	var at: int = row * RigLife.WALK_INTS
	RigLife.travel_step(_walk, at, _tick, moved, walking, pose.stride)
	var idle_frame: int = rig_life.pose_step(
		idle,
		_ids[row],
		_now_ms,
		_tick_ms,
		not walking and _targets[row] == 0,
		pose.frames[RigLife.POSE_IDLE]
	)
	if not in_view:
		return false
	var want: int = RigLife.POSE_HULL
	var frame: int = 0
	if walking:
		want = RigLife.POSE_WALK
		frame = RigLife.walk_frame(_walk, at, _alpha, pose.quarter, pose.frames[RigLife.POSE_WALK])
	elif idle_frame >= 0:
		want = RigLife.POSE_IDLE
		frame = idle_frame
	if want == pose.shown and frame == pose.frame:
		return false
	if want != pose.shown:
		pose.shown = want
	pose.frame = frame
	world_sort.show_base(hull, pose.bases[want], frame)
	rig_life.writes += 1
	return true
