extends GdUnitTestSuite
## A fog reveal written from outside a step (the high-ground suite's dim pass) reaches the fog
## layer's image only when the next step is not the player's fog turn: `FogUpdate.begin` empties
## the player's dirty list on that turn before the step is published, so the reveal's cells are
## never repainted (CI, test_high_ground_look's dim pass: every drawn wall cell stayed HIDDEN). The
## game reveals inside the step (`Reveal.run` after `FogUpdate.begin`), so only tests can do this;
## `FogRig.reveal_between_ticks` steps past the turn first. On controls_test: player 1 never sees
## tile (40, 40) at the start.

const Fog: GDScript = preload("res://tests/view/support/fog_rig.gd")
const FAR: Vector2i = Vector2i(40, 40)

var _runner: MatchRunner
var _layer: FogLayer


func after_test() -> void:
	if _layer != null and is_instance_valid(_layer):
		remove_child(_layer)
		_layer.free()
	_layer = null
	CommandQueue.clear()


## A paused match in `mode` with a fog layer on it, `ticks` ticks in. On the worker thread one more
## tick follows as a job of its own, which finishes and waits to be published (the state the
## high-ground suite reveals in: `runner.world` a tick ahead of `runner.snapshot`).
func _start(mode: int, ticks: int) -> void:
	_runner = MatchRunner.new()
	_runner.scenario = Fog.scenario(1)
	_runner.tick_mode = mode
	_runner.paused = true
	add_child(auto_free(_runner))
	_runner.start()
	_runner.paused = true
	if _layer != null:
		remove_child(_layer)
		_layer.free()
	_layer = FogLayer.new()
	_layer.runner = _runner
	add_child(_layer)
	_runner.run_ticks(ticks)
	_runner.wait_idle()
	if mode == MatchRunner.TickMode.WORKER:
		_runner.paused = false
		await await_idle_frame()  # The refill from IDLE posts a job.
		_runner.paused = true
		_runner.wait_idle()
		assert_int(_runner.world.tick).is_equal(_runner.snapshot.tick + 1)


func _far_alpha() -> int:
	return _layer.target_alpha(FAR.y * _runner.snapshot.map_cols + FAR.x)


## The cause, pinned: written just before player 1's fog turn, the reveal is in the world's grid
## but never in the image, however many ticks follow.
func test_a_reveal_written_before_the_players_fog_turn_never_reaches_the_image() -> void:
	await _start(MatchRunner.TickMode.SYNC, 3)
	var period: int = _runner.world.fog_period_ticks
	assert_int(_runner.world.tick % period).is_equal(0)  # The next step begins player 1's turn.
	_runner.world.fog.reveal(1, 1)
	_runner.run_ticks(2 * period)
	assert_bool(_runner.snapshot.fog.is_visible(1, FAR.y * Fog.COLS + FAR.x)).is_true()
	assert_int(_far_alpha()).is_equal(255)


## The rig's reveal reaches the image at every phase of the fog period, inline and with a finished
## worker job waiting to be published (its world a tick ahead: the phases are then ticks 2 to 4),
## and so does taking it back (the tile is then explored).
func test_the_rig_reveal_reaches_the_image_at_every_tick_phase() -> void:
	for mode: int in [MatchRunner.TickMode.SYNC, MatchRunner.TickMode.WORKER]:
		for phase: int in 3:
			var tag: String = "mode %d phase %d" % [mode, phase]
			await _start(mode, phase + 1)
			Fog.reveal_between_ticks(_runner, 1, 1)
			_runner.run_ticks(1)
			_runner.wait_idle()
			assert_int(_far_alpha()).override_failure_message(tag).is_equal(0)
			Fog.reveal_between_ticks(_runner, 1, -1)
			_runner.run_ticks(1)
			_runner.wait_idle()
			assert_int(_far_alpha()).override_failure_message(tag).is_equal(Fog.EXPLORED)
