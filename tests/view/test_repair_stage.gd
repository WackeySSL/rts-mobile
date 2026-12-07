extends GdUnitTestSuite
## The gallery's live repair demo (plan P281, `RepairStage`): the real `AirFx` and `RepairFx` fed
## the records a repairer writes once a second, on a demo clock stepped by the test.


func _stage(look: StringName) -> RepairStage:
	var stage: RepairStage = auto_free(RepairStage.new())
	stage.look = look
	add_child(stage)
	stage.set_process(false)
	return stage


func _repair(stage: RepairStage) -> RepairFx:
	return stage.air().repairs()


func test_the_weld_shed_stage_throws_sparks_and_flashes_every_second() -> void:
	var stage: RepairStage = _stage(&"weld")
	stage.advance(100.0)
	assert_int(_repair(stage).weld.count()).is_greater(0)
	stage.advance(2000.0)  # The records of the next seconds.
	assert_int(_repair(stage).weld.count()).is_greater(0)


func test_the_drone_stage_sends_the_drone_out_and_has_it_home_before_the_cycle_repeats() -> void:
	var stage: RepairStage = _stage(&"drone")
	stage.advance(700.0)
	assert_int(_repair(stage).drone_count()).is_equal(1)
	stage.advance(2300.0)  # 3 s: still being repaired.
	assert_int(_repair(stage).drone_count()).is_equal(1)
	stage.advance(4900.0)  # 7.9 s: no record for five seconds, it flew back and is gone.
	assert_int(_repair(stage).drone_count()).is_equal(0)
	stage.advance(200.0)  # The next cycle's first record, at 8 s.
	assert_int(_repair(stage).drone_count()).is_equal(1)


func test_the_medic_stages_glow_in_their_tints() -> void:
	var warm: RepairStage = _stage(&"glow_warm")
	var mint: RepairStage = _stage(&"glow_mint")
	warm.advance(200.0)
	mint.advance(200.0)
	var heal_warm: FxRing = _repair(warm).heal
	var heal_mint: FxRing = _repair(mint).heal
	assert_int(heal_warm.count()).is_equal(1)
	assert_int(heal_mint.count()).is_equal(1)
	_air_frame(warm)
	_air_frame(mint)
	assert_int(heal_warm.quad_seed(0) & 255).is_equal(0)
	assert_int(heal_mint.quad_seed(0) & 255).is_equal(128)


func test_a_hidden_stage_does_not_run_its_clock() -> void:
	var stage: RepairStage = _stage(&"weld")
	var snap: MatchSnapshot = stage.air().runner.snapshot
	stage.hide()
	stage._process(1.0)  # A second of frames while the page is hidden.
	assert_int(snap.tick).is_equal(0)
	stage.show()
	stage._process(1.0)
	assert_int(snap.tick).is_equal(Sim.TICK_RATE)


func _air_frame(stage: RepairStage) -> void:
	stage.air()._process(0.0)
