extends GdUnitTestSuite
## The strike button's foot (P609b): the "Ready" banner's plate and the time stand inside the ring,
## so no corner of a foot label crosses the ring's inner edge, at the dp of every phone profile;
## and the foot never comes closer than FOOT_DP to the plate's edge.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TOLERANCE_PX: float = 0.5


func after_test() -> void:
	UiScale.clear_override()


func test_the_foot_labels_stay_inside_the_ring() -> void:
	var profiles: Dictionary[StringName, UiMetrics] = UiProfiles.all()
	profiles.merge(UiProfiles.portrait())
	for profile_name: StringName in profiles:
		UiScale.set_override(profiles[profile_name])
		for state: Array in [[true, "Ready"], [false, "time"]]:
			var button: StrikeButton = auto_free(StrikeButton.new())
			add_child(button)
			button.size = Vector2.ONE * UiScale.dp(StrikeButton.SIZE_DP)
			button.show_state(null, state[0], 1.0 if state[0] else 0.5, 75)
			await await_idle_frame()
			var label: Label = button.get_node("StrikeReady" if state[0] else "StrikeTime")
			var why: String = "%s %s" % [profile_name, state[1]]
			assert_bool(label.visible).override_failure_message(why).is_true()
			var middle: Vector2 = button.size * 0.5
			var inner: float = middle.x - UiScale.dp(StrikeButton.RING_DP)
			var rect: Rect2 = Rect2(label.position, label.size)
			for corner: Vector2 in [
				rect.position,
				Vector2(rect.end.x, rect.position.y),
				rect.end,
				Vector2(rect.position.x, rect.end.y)
			]:
				(
					assert_float(corner.distance_to(middle))
					. override_failure_message("%s corner %s" % [why, corner])
					. is_less_equal(inner + TOLERANCE_PX)
				)
			assert_float(button.size.y - rect.end.y).is_greater_equal(
				UiScale.dp(StrikeButton.FOOT_DP) - TOLERANCE_PX
			)
			remove_child(button)
