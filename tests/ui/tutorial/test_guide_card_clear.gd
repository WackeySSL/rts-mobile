extends "res://tests/ui/tutorial/support/coach_mark_suite.gd"
## The guide card keeps off the placement buttons (plan row TUT1): `GuideCardClear` on crafted
## rects, and the coach mark over a stand-in for `GhostControls`, at the smallest phone a reviewer
## plays on (915x412 and 412x915 at a ratio of 2) and at the six sizes of ADR 0015. The card stands
## the HUD's 16 dp from a button or folds to its tab, and Skip is never within 48 dp plus that gap.

const GAP_DP: float = 16.0
const SKIP_DP: float = 64.0


func _dp() -> float:
	return UiScale.base_px_per_dp()


func test_a_card_clear_of_the_buttons_stays_home() -> void:
	var dock: Rect2 = Rect2(Vector2(100.0, 50.0), Vector2(400.0, 300.0))
	var avoid: Array[Rect2] = [Rect2(Vector2(900.0, 50.0), Vector2(64.0, 128.0))]
	var spot: Rect2 = GuideCardClear.place(Vector2(300.0, 100.0), dock, avoid, 1.0, false)
	assert_that(spot).is_equal(Rect2(dock.position, Vector2(300.0, 100.0)))


func test_a_button_under_the_card_moves_it_to_the_foot_or_the_other_side() -> void:
	var dock: Rect2 = Rect2(Vector2(100.0, 50.0), Vector2(400.0, 300.0))
	var size: Vector2 = Vector2(300.0, 100.0)
	var avoid: Array[Rect2] = [Rect2(Vector2(150.0, 60.0), Vector2(64.0, 128.0))]
	var spot: Rect2 = GuideCardClear.place(size, dock, avoid, 1.0, false)
	assert_bool(spot.has_area()).is_true()
	assert_float(spot.position.y).is_equal(dock.end.y - size.y)  # The foot: the other edge.
	assert_bool(spot.grow(GAP_DP - 0.1).intersects(avoid[0])).is_false()
	var tall: Array[Rect2] = [Rect2(Vector2(100.0, 50.0), Vector2(64.0, 300.0))]
	spot = GuideCardClear.place(size, dock, tall, 1.0, false)
	assert_bool(spot.has_area()).is_true()
	assert_float(spot.position.x).is_equal(dock.end.x - size.x)  # The other side.
	assert_bool(spot.grow(GAP_DP - 0.1).intersects(tall[0])).is_false()


func test_no_clear_place_folds_the_card() -> void:
	var dock: Rect2 = Rect2(Vector2(100.0, 50.0), Vector2(400.0, 300.0))
	var avoid: Array[Rect2] = [Rect2(Vector2(250.0, 50.0), Vector2(64.0, 300.0))]
	(
		assert_bool(GuideCardClear.place(Vector2(300.0, 100.0), dock, avoid, 1.0, false).has_area())
		. is_false()
	)


func test_skip_is_judged_by_a_touch_target_plus_the_gap() -> void:
	var skip: Rect2 = Rect2(Vector2(0.0, 0.0), Vector2(100.0, 48.0))
	var avoid: Array[Rect2] = [Rect2(Vector2(100.0 + SKIP_DP + 1.0, 0.0), Vector2(64.0, 64.0))]
	assert_bool(GuideCardClear.skip_too_near(skip, avoid, 1.0)).is_false()
	avoid[0].position.x = 100.0 + SKIP_DP - 1.0
	assert_bool(GuideCardClear.skip_too_near(skip, avoid, 1.0)).is_true()


## A `GhostControls` that reports the rects a test gives (the placement it needs is not built).
class FakeGhost:
	extends Control
	var rects: Array[Rect2] = []

	func button_rects(out: Array[Rect2]) -> void:
		out.append_array(rects)


## The two buttons (64 dp each, 16 dp apart) as a column with its top left at `at`.
func _column(at: Vector2) -> Array[Rect2]:
	var side: float = GhostControls.ACTION_DP * _dp()
	var rects: Array[Rect2] = []
	for index: int in 2:
		rects.append(
			Rect2(
				at + Vector2(0.0, index * (side + GhostControls.BETWEEN_DP * _dp())),
				Vector2(side, side)
			)
		)
	return rects


func _expect_apart(label: String, buttons: Array[Rect2]) -> void:
	var card: Rect2 = _mark.card_rect()
	var skip: Button = _mark.find_child("Skip", true, false) as Button
	for part: Rect2 in buttons:
		if _mark.card_open():
			(
				assert_bool(card.grow(GAP_DP * _dp() - 0.1).intersects(part))
				. override_failure_message("%s: card %s meets %s" % [label, card, part])
				. is_false()
			)
		if skip.is_visible_in_tree():
			(
				assert_float(_gap_between(skip.get_global_rect(), part))
				. override_failure_message(label + ": skip gap")
				. is_greater_equal(SKIP_DP * _dp() - 0.5)
			)


static func _gap_between(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), 0.0)
	var dy: float = maxf(maxf(a.position.y - b.end.y, b.position.y - a.end.y), 0.0)
	return maxf(dx, dy)


func _profiles() -> Array[UiMetrics]:
	var out: Array[UiMetrics] = []
	for profiles: Dictionary[StringName, UiMetrics] in [
		UiProfiles.review_phone(), UiProfiles.all(), UiProfiles.portrait()
	]:
		out.append_array(profiles.values())
	return out


func test_the_card_keeps_clear_of_the_placement_buttons_and_skip_keeps_its_distance() -> void:
	for profile: UiMetrics in _profiles():
		await _open(profile, _control_beat("hit", NEXT))
		var home: Rect2 = _mark.card_rect()
		var ghost: FakeGhost = FakeGhost.new()
		_hud_root.add_child(ghost)
		_mark.ghost = ghost
		# Over the card's own corner: the worst case, the buttons where the card stands.
		ghost.rects = _column(home.position + home.size * 0.25)
		for turn: int in 4:  # The mark looks again at once (a throttled find, then a layout).
			await await_idle_frame()
		_expect_apart(str(profile.window_size), ghost.rects)
		var moved: bool = _mark.card_rect() != home or not _mark.card_open()
		(
			assert_bool(moved)
			. override_failure_message(str(profile.window_size) + ": card stayed")
			. is_true()
		)
		ghost.rects = []
		for turn: int in 3:
			await await_idle_frame()
		assert_that(_mark.card_rect()).is_equal(home)  # The buttons went: the card is home again.
		_close()


func test_the_card_keeps_clear_of_the_carry_buttons_too() -> void:
	for profile: UiMetrics in _profiles():
		await _open(profile, _control_beat("hit", NEXT))
		var home: Rect2 = _mark.card_rect()
		var carry: FakeGhost = FakeGhost.new()
		_hud_root.add_child(carry)
		_mark.carry = carry
		carry.rects = _column(home.position + home.size * 0.25)
		for turn: int in 4:
			await await_idle_frame()
		_expect_apart(str(profile.window_size) + " carry", carry.rects)
		# With the placement buttons up as well, the card keeps off both sets.
		var ghost: FakeGhost = FakeGhost.new()
		_hud_root.add_child(ghost)
		_mark.ghost = ghost
		ghost.rects = _column(home.position + home.size * Vector2(0.75, 0.25))
		for turn: int in 4:
			await await_idle_frame()
		var both: Array[Rect2] = []
		both.append_array(carry.rects)
		both.append_array(ghost.rects)
		_expect_apart(str(profile.window_size) + " both", both)
		carry.rects = []
		ghost.rects = []
		for turn: int in 3:
			await await_idle_frame()
		assert_that(_mark.card_rect()).is_equal(home)
		_close()


func test_a_card_shows_skip_again_when_the_buttons_go() -> void:
	await _open(UiProfiles.review_phone()[&"review_phone"], _control_beat("hit", NEXT))
	var skip: Button = _mark.find_child("Skip", true, false) as Button
	assert_bool(skip.is_visible_in_tree()).is_true()
	var home: Rect2 = _mark.card_rect()
	var ghost: FakeGhost = FakeGhost.new()
	_hud_root.add_child(ghost)
	_mark.ghost = ghost
	ghost.rects = _column(Vector2(home.position.x, home.end.y + 4.0 * _dp()))
	for turn: int in 4:
		await await_idle_frame()
	_expect_apart("near", ghost.rects)
	ghost.rects = []
	for turn: int in 4:
		await await_idle_frame()
	assert_bool(skip.is_visible_in_tree()).is_true()
	_close()
