extends GdUnitTestSuite
## The director does not keep a published snapshot past the frame (row 211 PR 4, #1238): the last
## reference to a retired snapshot would otherwise free it on the main thread, which PR 2 moved to
## the sim worker. It remembers the tick and match of the last check, not the snapshot, and clears
## the context's reference after each look.

const Rig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Lesson: GDScript = preload("res://tests/ui/tutorial/support/lesson_rig.gd")

var _world: World
var _runner: MatchRunner
var _director: TutorialDirector
var _dir: String = ""


func before_test() -> void:
	_dir = "user://test_tutorial_keeps_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	SaveService.set_path_override(_dir.path_join("save.cfg"))
	_world = Rig.start()
	_runner = auto_free(MatchRunner.new())
	_director = auto_free(TutorialDirector.new())
	_director.runner = _runner
	_director.hud = HudState.new()
	_director.selection = SelectionModel.new()


func after_test() -> void:
	SaveService.clear_path_override()
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)


## A beat on a tick-driven condition that never holds, shown.
func _start_waiting() -> void:
	var beat: TutorialBeatDef = Lesson.beat(
		"own", TutorialConditions.Kind.OWN_AT_LEAST, {"type_id": &"rifle_squad", "count": 99}
	)
	_director.start(Lesson.lesson("basics", [beat]))
	_director.advance()


func test_a_retired_snapshot_is_not_kept_by_the_director() -> void:
	var snap: MatchSnapshot = Lesson.snapshot(_world)
	var weak: WeakRef = weakref(snap)
	_runner.snapshot = snap
	snap = null
	_start_waiting()
	_director.advance()  # The tick-driven check on this snapshot.
	_director.advance()  # The same snapshot again: not checked twice.
	assert_bool(weak.get_ref() != null).is_true()  # The runner still holds it.
	_runner.snapshot = Lesson.snapshot(_world)  # Retired, as the runner does on a publish.
	assert_bool(weak.get_ref() == null).is_true()


func test_a_tick_driven_beat_is_checked_again_on_a_new_tick_and_a_new_match() -> void:
	var beat: TutorialBeatDef = Lesson.beat(
		"own", TutorialConditions.Kind.OWN_AT_LEAST, {"type_id": &"rifle_squad", "count": 99}
	)
	_runner.snapshot = Lesson.snapshot(_world)
	_director.start(Lesson.lesson("basics", [beat]))
	_director.advance()
	assert_int(_director._checked_tick).is_equal(-1)  # Shown, not yet checked.
	_director.advance()
	var first: int = _director._checked_tick
	assert_int(first).is_equal(_runner.snapshot.tick)
	_director.advance()
	assert_int(_director._checked_tick).is_equal(first)
	var rig_loop: MatchLoop = Rig.loop_of(_world)
	Rig.step(_world, rig_loop)
	_runner.snapshot = Lesson.snapshot(_world)
	_director.advance()
	assert_int(_director._checked_tick).is_equal(first + 1)


func test_the_context_and_the_baseline_hold_no_snapshot_after_a_look() -> void:
	_runner.snapshot = Lesson.snapshot(_world)
	_start_waiting()
	assert_object(_director._ctx.snapshot).is_null()
	assert_object(_director._start.snapshot).is_null()
	_director.advance()
	assert_object(_director._ctx.snapshot).is_null()


func test_a_submitted_command_leaves_no_snapshot_in_the_context() -> void:
	var snap: MatchSnapshot = Lesson.snapshot(_world)
	var weak: WeakRef = weakref(snap)
	_runner.snapshot = snap
	snap = null
	_start_waiting()
	_director._on_submitted(Command.stop(1, PackedInt32Array([1])))
	assert_object(_director._ctx.snapshot).is_null()
	_runner.snapshot = Lesson.snapshot(_world)
	assert_bool(weak.get_ref() == null).is_true()
