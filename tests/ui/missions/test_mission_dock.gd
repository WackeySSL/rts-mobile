extends GdUnitTestSuite
## `MissionDock` stands the mission card's dock through `GuideHudDock`: for the same HUD facts it
## places what the guide card's dock places, and it stands it again only when they changed.

const SAFE: Rect2 = Rect2(20.0, 20.0, 1240.0, 680.0)
const DP: float = 1.0

var _settings: MissionHudSettingsDef = load("res://data/missions/hud_settings.tres")


func _no_band() -> Rect2:
	return Rect2()


func _mission(hud: HudState, mirror: bool) -> MissionDock:
	var dock: MissionDock = MissionDock.new()
	dock.hud = hud
	dock.mirror = mirror
	dock.settings = _settings
	return dock


func _guide(hud: HudState, mirror: bool) -> GuideHudDock:
	var dock: GuideHudDock = GuideHudDock.new()
	var wide: float = _settings.card_max_width_dp
	var tall: float = float(_settings.card_max_height_pct)
	dock.refresh(null, hud, null, SAFE, DP, mirror, wide, tall, _no_band)
	return dock


func test_the_mission_dock_places_what_the_guide_dock_places_for_the_same_hud() -> void:
	for mirror: bool in [false, true]:
		for bar: bool in [false, true]:
			var hud: HudState = HudState.new()
			hud.set_bar(bar, 150.0, true)
			var mission: MissionDock = _mission(hud, mirror)
			assert_bool(mission.refresh(SAFE, DP)).is_true()
			var guide: GuideHudDock = _guide(hud, mirror)
			assert_bool(mission.dock.has_area()).is_true()
			assert_that(mission.dock).is_equal(guide.dock)
			assert_that(mission.tab_slot).is_equal(guide.tab_slot)
			assert_bool(mission.roomy).is_equal(guide.roomy_now)


func test_a_second_refresh_with_nothing_changed_stands_nothing() -> void:
	var hud: HudState = HudState.new()
	var mission: MissionDock = _mission(hud, false)
	assert_bool(mission.refresh(SAFE, DP)).is_true()
	assert_bool(mission.refresh(SAFE, DP)).is_false()
	mission.stale()  # A resize or a turn reported by the card.
	assert_bool(mission.refresh(SAFE, DP)).is_true()
	hud.set_bar(true, 150.0, true)
	assert_bool(mission.refresh(SAFE, DP)).is_true()
	assert_bool(mission.refresh(SAFE, DP)).is_false()


func test_a_changed_safe_size_stands_the_dock_again_without_stale() -> void:
	var mission: MissionDock = _mission(HudState.new(), false)
	mission.refresh(SAFE, DP)
	var shorter: Rect2 = Rect2(SAFE.position, SAFE.size - Vector2(0.0, 40.0))
	assert_bool(mission.refresh(shorter, DP)).is_true()
	assert_bool(mission.dock.end.y <= shorter.end.y).is_true()
