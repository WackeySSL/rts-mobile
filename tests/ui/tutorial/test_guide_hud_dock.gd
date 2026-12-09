extends GdUnitTestSuite
## `GuideHudDock.refresh`: the dock is stood again only when what it is built from changed (the
## key cache), and the placement read reports a change of the buttons once.

const SAFE: Rect2 = Rect2(20.0, 20.0, 1240.0, 680.0)
const DP: float = 1.0

var _band: Rect2 = Rect2()
var _settings: GuideSettingsDef = load("res://data/tutorial/guide_settings.tres")


func _ad_band() -> Rect2:
	return _band


func _refresh(dock: GuideHudDock, director: TutorialDirector, mirror: bool = false) -> bool:
	return dock.refresh(null, director, SAFE, DP, mirror, _settings, _ad_band)


func _director() -> TutorialDirector:
	var director: TutorialDirector = auto_free(TutorialDirector.new())
	director.hud = HudState.new()
	return director


func before_test() -> void:
	_band = Rect2()


func test_the_same_inputs_twice_stand_the_dock_once() -> void:
	var dock: GuideHudDock = GuideHudDock.new()
	var director: TutorialDirector = _director()
	assert_bool(_refresh(dock, director)).is_true()
	var placed: Rect2 = dock.dock
	assert_bool(placed.has_area()).is_true()
	assert_bool(_refresh(dock, director)).is_false()
	assert_that(dock.dock).is_equal(placed)


func test_a_changed_ad_band_stands_the_dock_again() -> void:
	var dock: GuideHudDock = GuideHudDock.new()
	var director: TutorialDirector = _director()
	_refresh(dock, director)
	_band = Rect2(SAFE.position.x, SAFE.end.y - 60.0, SAFE.size.x, 60.0)
	assert_bool(_refresh(dock, director)).is_true()
	assert_that(dock.dock_rects[GuideDock.AD_BAND]).is_equal(_band)
	assert_bool(_refresh(dock, director)).is_false()


func test_a_changed_flag_stands_the_dock_again() -> void:
	var dock: GuideHudDock = GuideHudDock.new()
	var director: TutorialDirector = _director()
	_refresh(dock, director)
	director.hud.set_bar(true, 150.0, true)
	assert_bool(_refresh(dock, director)).is_true()
	assert_bool(_refresh(dock, director)).is_false()
	assert_bool(_refresh(dock, director, true)).is_true()  # The mirror is a flag of the key too.


func test_a_cleared_key_forces_the_next_refresh() -> void:
	var dock: GuideHudDock = GuideHudDock.new()
	var director: TutorialDirector = _director()
	_refresh(dock, director)
	dock.dock_key = -1
	assert_bool(_refresh(dock, director)).is_true()
	assert_int(dock.dock_key).is_not_equal(-1)


func test_the_placement_read_reports_a_change_of_the_buttons_once() -> void:
	var dock: GuideHudDock = GuideHudDock.new()
	assert_bool(dock.read_placement(null)).is_false()  # Nothing shows: nothing changed.
	var ghost: GhostControls = auto_free(GhostControls.new())
	dock.ghost = ghost
	var changed: bool = dock.read_placement(null)
	assert_bool(changed == (not dock.avoid.is_empty())).is_true()
	assert_bool(dock.read_placement(null)).is_false()
