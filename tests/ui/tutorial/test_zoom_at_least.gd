extends GdUnitTestSuite
## ADR 0050 section 6 (plan row P633): `ZOOM_AT_LEAST` holds at its level and at every closer one,
## so a further zoom level (P634's 2.0) never stalls Basics' zoom beat; `ZOOM_LEVEL` keeps its
## equality. The hint only zooms in for it, and Basics' beat uses it with level 2.

const Rig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Lesson: GDScript = preload("res://tests/ui/tutorial/support/lesson_rig.gd")
const AT_LEAST: TutorialConditions.Kind = TutorialConditions.Kind.ZOOM_AT_LEAST
const LEVEL: TutorialConditions.Kind = TutorialConditions.Kind.ZOOM_LEVEL
const GESTURE: Dictionary = TutorialBeatDef.Gesture


func test_it_holds_at_its_level_and_closer_and_the_equality_kind_stays_equal() -> void:
	var ctx: TutorialContext = Lesson.context(Rig.start())
	var at_least: TutorialBeatDef = Lesson.beat("a", AT_LEAST, {"value": 2})
	var equal: TutorialBeatDef = Lesson.beat("b", LEVEL, {"value": 2})
	for level: int in [0, 1, 2, 3]:
		ctx.zoom_level = level
		var note: String = "level %d" % level
		var holds: bool = TutorialConditions.check(at_least, ctx, ctx.baseline())
		assert_bool(holds).override_failure_message(note).is_equal(level >= 2)
		var same: bool = TutorialConditions.check(equal, ctx, ctx.baseline())
		assert_bool(same).override_failure_message(note).is_equal(level == 2)


## A real camera on four levels (a list made here, as P634 ships it), read as the director reads it
## (`zoom_level_index`): a full pinch settles on the last level and ends the beat; level 2 ends it;
## level 1 does not.
func test_a_full_pinch_to_the_last_of_four_levels_ends_the_beat() -> void:
	var camera: RtsCamera = auto_free(RtsCamera.new())
	camera.settings = InputSettings.new()
	camera.settings.zoom_levels = PackedFloat32Array([0.75, 1.0, 1.5, 2.0])
	camera.settings.zoom_snap_ms = 0
	add_child(camera)
	var ctx: TutorialContext = Lesson.context(Rig.start())
	var beat: TutorialBeatDef = Lesson.beat("zoom", AT_LEAST, {"value": 2})
	camera.zoom = Vector2.ONE * camera.settings.zoom_levels[1]
	camera.pinch(Vector2(100, 100), 10.0)  # All the way in, past the last level.
	camera.end_gesture()
	assert_int(camera.zoom_level_index()).is_equal(3)
	ctx.zoom_level = camera.zoom_level_index()
	assert_bool(TutorialConditions.check(beat, ctx, ctx.baseline())).is_true()
	for level: int in [2, 1]:
		camera.zoom = Vector2.ONE * camera.settings.zoom_levels[level]
		ctx.zoom_level = camera.zoom_level_index()
		var holds: bool = TutorialConditions.check(beat, ctx, ctx.baseline())
		assert_bool(holds).override_failure_message("level %d" % level).is_equal(level == 2)


func test_it_is_a_zoom_kind_a_lead_in_kind_and_needs_no_ticks() -> void:
	assert_int(AT_LEAST).is_equal(19)  # Appended: the values are stored in data/tutorial/*.tres.
	assert_bool(TutorialConditions.is_zoom(AT_LEAST)).is_true()
	assert_bool(TutorialConditions.is_zoom(LEVEL)).is_true()
	assert_bool(TutorialConditions.is_zoom(TutorialConditions.Kind.CAMERA_PANNED)).is_false()
	assert_bool(TutorialConditions.LEAD_IN_KINDS.has(AT_LEAST)).is_true()
	assert_bool(TutorialConditions.needs_ticks(AT_LEAST)).is_false()


## The hint pinches out (zooms in) below the level and shows nothing at or past it; the equality
## kind still pinches in past its level. On four levels, as P634 ships them.
func test_the_hint_only_zooms_in_for_an_at_least_beat() -> void:
	var camera: RtsCamera = auto_free(RtsCamera.new())
	camera.settings = InputSettings.new()
	camera.settings.zoom_levels = PackedFloat32Array([0.75, 1.0, 1.5, 2.0])
	var anchor: TutorialBeatDef.Anchor = TutorialBeatDef.Anchor.NONE
	var at_least: TutorialBeatDef = Lesson.beat("a", AT_LEAST, {"value": 2})
	var equal: TutorialBeatDef = Lesson.beat("b", LEVEL, {"value": 2})
	var want_at_least: Array[int] = [
		GESTURE.PINCH_OUT, GESTURE.PINCH_OUT, GESTURE.NONE, GESTURE.NONE
	]
	var want_equal: Array[int] = [
		GESTURE.PINCH_OUT, GESTURE.PINCH_OUT, GESTURE.NONE, GESTURE.PINCH_IN
	]
	for level: int in 4:
		camera.zoom = Vector2.ONE * camera.settings.zoom_levels[level]
		var note: String = "level %d" % level
		(
			assert_int(GuideHintPlan._auto(at_least, anchor, camera))
			. override_failure_message(note)
			. is_equal(want_at_least[level])
		)
		(
			assert_int(GuideHintPlan._auto(equal, anchor, camera))
			. override_failure_message(note)
			. is_equal(want_equal[level])
		)


func test_basics_zoom_beat_asks_for_level_two_or_closer() -> void:
	var basics: TutorialLessonDef = load("res://data/tutorial/basics.tres") as TutorialLessonDef
	var found: int = 0
	for beat: TutorialBeatDef in basics.beats:
		if beat.id == &"zoom":
			assert_int(beat.kind).is_equal(AT_LEAST)
			assert_int(beat.value).is_equal(2)
			found += 1
	assert_int(found).is_equal(1)
