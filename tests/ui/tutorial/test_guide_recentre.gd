extends "res://tests/ui/tutorial/support/coach_mark_suite.gd"
## The camera eases to a beat's off-screen subject at the beat's start, and never again during the
## beat (plan row TUT1): `GuideRecentre` on its own, then the coach mark over a camera, at the
## smallest phone a reviewer plays on (915x412 and 412x915 at a ratio of 2) and at the six sizes of
## ADR 0015. The camera stands at the world's origin when a beat starts: the tile (0, 0) is on the
## screen there and the tile (40, 40) is not.

const FAR_TILE: Vector2i = Vector2i(40, 40)
const NEAR_TILE: Vector2i = Vector2i(0, 0)


func _tile_beat(
	tile: Vector2i, kind: TutorialConditions.Kind = NEXT, id: String = "tile"
) -> TutorialBeatDef:
	return Lesson.beat(id, kind, {"anchor": TutorialBeatDef.Anchor.TILE, "anchor_tile": tile})


func _profiles() -> Array[UiMetrics]:
	var out: Array[UiMetrics] = []
	for profiles: Dictionary[StringName, UiMetrics] in [
		UiProfiles.review_phone(), UiProfiles.all(), UiProfiles.portrait()
	]:
		out.append_array(profiles.values())
	return out


func _target_of(beat: TutorialBeatDef) -> Vector2:
	return GuideRecentre.target(
		beat, TutorialChain.final_step(beat), _camera, GuideUnitAnchor.new(), _safe()
	)


func _on_screen(tile: Vector2i) -> bool:
	var at: Vector2 = _camera.world_to_screen(IsoProjection.cell_centre_px(tile.x, tile.y))
	return _safe().grow(TOLERANCE_PX).has_point(at)


func test_the_target_is_the_tile_only_when_it_is_off_the_screen() -> void:
	await _open(_profile(ScreenSizes.LANDSCAPE[0]), _tile_beat(NEAR_TILE), true)
	assert_bool(_on_screen(NEAR_TILE)).is_true()
	assert_vector(_target_of(_tile_beat(NEAR_TILE))).is_equal(Vector2.INF)
	assert_vector(_target_of(_tile_beat(FAR_TILE))).is_equal(
		IsoProjection.cell_centre_px(FAR_TILE.x, FAR_TILE.y)
	)
	_close()


func test_a_beat_that_asks_for_a_pan_or_names_no_subject_does_not_move_the_camera() -> void:
	await _open(_profile(ScreenSizes.LANDSCAPE[0]), _tile_beat(NEAR_TILE), true)
	var pan: TutorialBeatDef = _tile_beat(FAR_TILE, TutorialConditions.Kind.CAMERA_PANNED)
	assert_vector(_target_of(pan)).is_equal(Vector2.INF)
	assert_vector(_target_of(Lesson.beat("bare", NEXT, {}))).is_equal(Vector2.INF)
	(
		assert_vector(
			GuideRecentre.target(
				_tile_beat(FAR_TILE), null, _camera, GuideUnitAnchor.new(), _safe()
			)
		)
		. is_equal(Vector2.INF)
	)
	_close()


func test_a_beat_that_starts_with_its_tile_off_the_screen_eases_the_camera_to_it() -> void:
	for profile: UiMetrics in _profiles():
		await _open(profile, _tile_beat(FAR_TILE), true)
		var label: String = str(profile.window_size)
		(
			assert_bool(_camera.easing() or _on_screen(FAR_TILE))
			. override_failure_message(label + ": not eased")
			. is_true()
		)
		await await_millis(550)
		(
			assert_bool(_on_screen(FAR_TILE))
			. override_failure_message(label + ": tile still off screen")
			. is_true()
		)
		assert_bool(_camera.easing()).is_false()
		_close()


func test_a_beat_that_starts_with_its_tile_on_the_screen_leaves_the_camera() -> void:
	for profile: UiMetrics in _profiles():
		await _open(profile, _tile_beat(NEAR_TILE), true)
		var label: String = str(profile.window_size)
		assert_bool(_on_screen(NEAR_TILE)).override_failure_message(label + ": off").is_true()
		assert_bool(_camera.easing()).override_failure_message(label).is_false()
		assert_vector(_camera.position).override_failure_message(label).is_equal(Vector2.ZERO)
		_close()


func test_a_pan_during_the_beat_is_not_fought() -> void:
	await _open(_profile(ScreenSizes.LANDSCAPE[0]), _tile_beat(FAR_TILE), true)
	await await_millis(550)
	_camera.pan_by_screen(Vector2(400.0, 0.0))  # The player pans away on his own.
	var panned: Vector2 = _camera.position
	for turn: int in 6:
		await await_idle_frame()
	assert_vector(_camera.position).is_equal(panned)
	assert_bool(_camera.easing()).is_false()
	_close()


func test_a_pan_ends_an_ease_in_flight() -> void:
	await _open(_profile(ScreenSizes.LANDSCAPE[0]), _tile_beat(FAR_TILE), true)
	assert_bool(_camera.easing()).is_true()
	_camera.pan_by_screen(Vector2(10.0, 0.0))
	assert_bool(_camera.easing()).is_false()
	_close()


func test_the_next_beat_eases_again_when_its_tile_is_off_the_screen() -> void:
	var first: TutorialBeatDef = _tile_beat(NEAR_TILE, NEXT, "first")
	var second: TutorialBeatDef = _tile_beat(FAR_TILE, NEXT, "second")
	await _open(_profile(ScreenSizes.LANDSCAPE[0]), first, true, [first, second])
	assert_bool(_camera.easing()).is_false()
	_director.next()
	_director.advance()
	for turn: int in 4:
		await await_idle_frame()
	assert_bool(_camera.easing() or _on_screen(FAR_TILE)).is_true()
	_close()


func test_reduced_effects_jump_instead_of_easing() -> void:
	await _open(_profile(ScreenSizes.LANDSCAPE[0]), _tile_beat(FAR_TILE), true, [], true)
	assert_bool(_camera.easing()).is_false()
	assert_bool(_on_screen(FAR_TILE)).is_true()
	_close()
