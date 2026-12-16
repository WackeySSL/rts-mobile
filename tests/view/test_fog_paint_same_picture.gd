extends GdUnitTestSuite
## The fog patch writes and hands on only the tiles whose alpha changed, and uploads only when one
## did (row 211). The picture must not move: two layers over one runner, the new `FogLayer` and the
## old paint (`tests/support/old_fog_layer.gd`), each with its own `WallLayer` over the same rock,
## are compared after every step: the fog's bytes and fade goal, and every wall cell's state and
## the silhouette mask. The steps:
## - scripted flips, among them a tile that flips off and on again in one update (listed, alpha
##   unchanged) and a tile whose count only moves (2 to 1, listed, alpha unchanged);
## - a satellite sweep's fade, a patch inside the fade, and the end of the fade;
## - the real sim, with the tanks driven toward the red block so the fog moves on its own.
## And that a patch which changed nothing uploads nothing, and one that did uploads once.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const WallRig: GDScript = preload("res://tests/view/support/wall_rig.gd")
const OldFog: GDScript = preload("res://tests/support/old_fog_layer.gd")
const LIFE: LifeSettings = preload("res://data/life_settings.tres")
## Rock beside the blue block, where the sight of its tanks flips tiles, and by the far corner.
const ROCK: Array[Vector2i] = [
	Vector2i(14, 18),
	Vector2i(14, 19),
	Vector2i(15, 18),
	Vector2i(18, 20),
	Vector2i(19, 20),
	Vector2i(40, 40),
	Vector2i(41, 40),
	Vector2i(40, 41),
]
const FAR: Vector2i = Vector2i(40, 40)


class Pair:
	var fog: FogLayer
	var walls: WallLayer
	var sort: WorldSort


var _runner: MatchRunner
var _now: Array[int] = [1000]
var _new: Pair
var _old: Pair


func before_test() -> void:
	MenuRig.begin()
	_now[0] = 1000
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.scenario(1)
	_runner.start()
	var snap: MatchSnapshot = _runner.snapshot
	var rock: int = snap.terrain_ids.find(&"rock")
	for cell: Vector2i in ROCK:
		snap.terrain[cell.y * snap.map_cols + cell.x] = rock
	snap.map_version += 1
	_new = _pair(FogLayer.new())
	_old = _pair(OldFog.new())


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()


func _pair(fog: FogLayer) -> Pair:
	var pair: Pair = Pair.new()
	pair.fog = auto_free(fog)
	pair.fog.runner = _runner
	pair.fog.life = LIFE.duplicate()
	pair.fog.msec_clock = func() -> int: return _now[0]
	pair.fog.frame_clock = func() -> int: return _now[0]  # Each step is a new frame.
	add_child(pair.fog)
	pair.fog.set_process(false)
	pair.sort = auto_free(WorldSort.new())
	pair.sort.runner = _runner
	add_child(pair.sort)
	pair.walls = auto_free(WallLayer.new())
	pair.walls.runner = _runner
	pair.walls.world_sort = pair.sort
	pair.walls.fog = pair.fog
	pair.walls.walls_enabled = true
	pair.walls.loader = Callable(self, "_pieces")
	add_child(pair.walls)
	pair.walls.set_process(false)
	pair.walls._process(0.0)
	return pair


func _pieces(_look: StringName) -> Dictionary[StringName, Image]:
	return WallRig.pieces()


## Both layers see the step (the fog by `ticked`, the fade by a frame), then are compared.
func _step(frames: bool = true) -> void:
	if frames:
		for pair: Pair in [_new, _old]:
			pair.fog._process(0.0)
			pair.walls._process(0.0)
	var a: FogLayer = _new.fog
	var b: FogLayer = _old.fog
	assert_array(a.image().get_data()).override_failure_message("image").is_equal(
		b.image().get_data()
	)
	assert_array(a._bytes).override_failure_message("bytes").is_equal(b._bytes)
	assert_bool(a.is_fading()).is_equal(b.is_fading())
	if a.is_fading():
		assert_array(a._goal).override_failure_message("goal").is_equal(b._goal)
	assert_array(_new.walls._state).override_failure_message("wall states").is_equal(
		_old.walls._state
	)
	assert_array(_new.walls._mask).override_failure_message("wall mask").is_equal(_old.walls._mask)


func _tick(state: int, changes: Callable) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.reveal = PackedInt32Array([0, state, 0])
	changes.call(snap)
	_runner.ticked.emit(snap.tick)
	_step(false)


func test_scripted_flips_a_flip_back_a_count_move_and_a_fade_leave_the_same_picture() -> void:
	var rock: Array[Vector2i] = [ROCK[0], ROCK[1], ROCK[2]]
	var around: Array[Vector2i] = [Vector2i(13, 18), Vector2i(16, 21), Vector2i(17, 19)]
	_step()
	# A tile seen, and a wall tile seen (dim then lit), one update each.
	_tick(Reveal.State.OFF, func(s: MatchSnapshot) -> void: Rig.flip(s, 1, rock, true))
	_tick(Reveal.State.OFF, func(s: MatchSnapshot) -> void: Rig.flip(s, 1, around, true))
	# A tile that flips off and on in one update: listed, its alpha as it was.
	_tick(
		Reveal.State.OFF,
		func(s: MatchSnapshot) -> void:
			Rig.flip(s, 1, rock, false)
			var fog: FogGrid = s.fog  # flip() began the update; the second flip lists the same cells.
			for tile: Vector2i in rock:
				fog.visible[tile.y * fog.cols + tile.x] = 1
	)
	# A tile whose count moves but stays above 0: listed, the alpha as it was.
	_tick(
		Reveal.State.OFF,
		func(s: MatchSnapshot) -> void:
			Rig.flip(s, 1, around, true)
			s.fog.visible[around[0].y * s.fog.cols + around[0].x] = 2
	)
	# The sweep begins: a fade; a patch in the middle of it; then the rest of the fade.
	_tick(
		Reveal.State.ON,
		func(s: MatchSnapshot) -> void: Rig.flip(s, 1, [FAR] as Array[Vector2i], true)
	)
	assert_bool(_new.fog.is_fading()).is_true()
	_now[0] += LIFE.reveal_fade_ms / 2
	_step()
	_tick(
		Reveal.State.ON,
		func(s: MatchSnapshot) -> void: Rig.flip(s, 1, [ROCK[6]] as Array[Vector2i], true)
	)
	_now[0] += LIFE.reveal_fade_ms
	_step()
	assert_bool(_new.fog.is_fading()).is_false()
	_tick(
		Reveal.State.PAUSED,
		func(s: MatchSnapshot) -> void: Rig.flip(s, 1, [FAR] as Array[Vector2i], false)
	)
	_now[0] += LIFE.reveal_fade_ms * 2
	_step()
	# A gap in the ticks: a rebuild, as ever.
	_tick(Reveal.State.OFF, func(s: MatchSnapshot) -> void: Rig.flip(s, 1, rock, false, 3))


func test_the_real_sim_with_tanks_driving_leaves_the_same_picture_at_every_tick() -> void:
	var ids: PackedInt32Array = PackedInt32Array([1, 2, 3, 4, 5, 6])
	CommandQueue.submit(Command.attack_move(1, ids, 30000, 12000))
	for tick: int in 60:
		_runner.run_ticks(1)  # `ticked` reaches both layers.
		_step()
	assert_int(_new.fog.upload_count()).is_greater(3)  # The fog did move.
	assert_int(_old.fog.upload_count()).is_greater_equal(_new.fog.upload_count())


func test_a_patch_that_changed_nothing_uploads_nothing_and_one_that_did_uploads_once() -> void:
	var tile: Array[Vector2i] = [Vector2i(13, 18)]
	_step()
	_tick(Reveal.State.OFF, func(s: MatchSnapshot) -> void: Rig.flip(s, 1, tile, false))  # Warm.
	var uploads: int = _new.fog.upload_count()
	var updates: int = _new.fog.update_count()
	# The tile was never seen and is again not seen: it is listed, nothing changes.
	_tick(Reveal.State.OFF, func(s: MatchSnapshot) -> void: Rig.flip(s, 1, tile, false))
	assert_int(_new.fog.upload_count()).is_equal(uploads)
	assert_int(_new.fog.update_count()).is_equal(updates + 1)  # The card still sees an update.
	assert_int(_old.fog.upload_count()).is_equal(uploads + 1)  # The old paint uploaded anyway.
	_tick(Reveal.State.OFF, func(s: MatchSnapshot) -> void: Rig.flip(s, 1, tile, true))
	assert_int(_new.fog.upload_count()).is_equal(uploads + 1)
	assert_int(_new.fog.update_count()).is_equal(updates + 2)
