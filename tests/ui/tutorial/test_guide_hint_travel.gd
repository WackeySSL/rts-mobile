extends GdUnitTestSuite
## How `GuideHintPlan` fits a drag's travel to the screen (ADR 0048 section 6, plan row P592): a tip
## in the press ring's band by the edge keeps its drag along the edge, a drag toward the near edge
## turns round, and a safe rect smaller than twice the ring's reach does not bend or cut the drag.
## Pure: a control anchor with a given ring box, no camera and no node.

const Lesson: GDScript = preload("res://tests/ui/tutorial/support/lesson_rig.gd")
const SAFE: Rect2 = Rect2(Vector2(20.0, 20.0), Vector2(1000.0, 600.0))
const DRAG: Vector2i = Vector2i(-160, 0)

var _plan: GuideHintPlan = GuideHintPlan.new()
var _settings: GuideSettingsDef = null
var _reach: float = 0.0


func before_test() -> void:
	_settings = GuideSettingsDef.new()
	_settings.hint_size_dp = 64.0
	_settings.hint_margin_dp = 4.0
	_reach = GestureHint.ring_reach_dp(_settings.hint_size_dp, 1)


func test_a_tip_in_the_bottom_band_keeps_its_drag_along_the_edge() -> void:
	_run(Vector2(500.0, SAFE.end.y - _reach * 0.5), DRAG, SAFE)
	assert_int(_plan.kind).is_equal(TutorialBeatDef.Gesture.DRAG)
	assert_that(_plan.vector_dp).is_equal(Vector2(DRAG))


func test_a_tip_in_the_corner_band_turns_its_drag_round_and_keeps_its_length() -> void:
	var corner: Vector2 = Vector2(SAFE.position.x + _reach * 0.5, SAFE.end.y - _reach * 0.5)
	_run(corner, DRAG, SAFE)
	assert_that(_plan.vector_dp).is_equal(-Vector2(DRAG))
	_run(corner, Vector2i(-160, 120), SAFE)  # Out on both axes: back the other way.
	assert_that(_plan.vector_dp).is_equal(Vector2(160.0, -120.0))


func test_a_drag_that_leaves_the_screen_either_way_is_cut_at_the_ring_band() -> void:
	_run(Vector2(500.0, 300.0), Vector2i(-900, 0), SAFE)
	assert_float(_plan.vector_dp.y).is_equal(0.0)
	assert_float(_plan.point.x + _plan.vector_dp.x).is_equal_approx(SAFE.position.x + _reach, 0.01)


func test_a_safe_rect_under_twice_the_reach_keeps_the_drag() -> void:
	var thin: Rect2 = Rect2(Vector2.ZERO, Vector2(400.0, _reach))  # Shorter than 2x the reach.
	_run(thin.get_center(), DRAG, thin)
	assert_that(_plan.vector_dp).is_equal(Vector2(DRAG))
	_run(thin.get_center(), Vector2i(-160, 40), thin)  # Up or down there is no room: cut flat.
	assert_float(_plan.vector_dp.y).is_equal_approx(0.0, 0.01)
	assert_float(_plan.vector_dp.x).is_less(0.0)


func _run(tip: Vector2, vector_dp: Vector2i, safe: Rect2) -> void:
	var beat: TutorialBeatDef = Lesson.beat(
		"drag",
		TutorialConditions.Kind.NEXT,
		{"gesture": TutorialBeatDef.Gesture.DRAG, "gesture_vector_dp": vector_dp}
	)
	var aim: TutorialLeadInDef = TutorialLeadInDef.new()
	aim.anchor = TutorialBeatDef.Anchor.CONTROL
	var ring: Rect2 = Rect2(tip - Vector2(24.0, 24.0), Vector2(48.0, 48.0))
	_plan.resolve(beat, aim, false, ring, null, func() -> Vector2: return tip, safe, 1.0, _settings)
