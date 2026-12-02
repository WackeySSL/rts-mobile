extends GdUnitTestSuite
## The mission catalog and the stars (ADR 0056 sections 1, 13 and 19, plan P707): the shipped
## catalog has the two chapters in order, one per side; a broken catalog reports its problem; the
## neighbours of a mission stay inside its chapter; and the stars of a try.

const Fixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")


func crafted(per_chapter: int) -> MissionCatalog:
	return Fixture.catalog(per_chapter)


func mission(chapter: int, place: int, side: StringName, par: int = 0) -> MissionDef:
	return Fixture.mission(chapter, place, side, par)


func _win(ticks: int, bonus: bool, assisted: bool = false) -> MatchSummary:
	var summary: MatchSummary = MatchSummary.new()
	summary.outcome = MatchSummary.OUTCOME_WIN
	summary.mission_id = &"c1m1"
	summary.ticks = ticks
	summary.bonus_done = bonus
	summary.assisted = assisted
	return summary


func test_shipped_catalog_has_two_chapters_one_per_side() -> void:
	var catalog: MissionCatalog = MissionCatalog.load_default()
	assert_object(catalog).is_not_null()
	assert_str(catalog.problem()).is_empty()
	assert_int(catalog.chapters.size()).is_equal(2)
	assert_int(catalog.chapters[0].number).is_equal(1)
	assert_str(String(catalog.chapters[0].side)).is_equal("fossil")
	assert_int(catalog.chapters[1].number).is_equal(2)
	assert_str(String(catalog.chapters[1].side)).is_equal("renew")
	assert_str(catalog.chapters[1].title_key()).is_equal("mission.chapter.2.title")
	assert_str(catalog.chapters[1].hook_key()).is_equal("mission.chapter.2.hook")


func test_ids_text_keys_and_lookups() -> void:
	var catalog: MissionCatalog = crafted(6)
	assert_str(catalog.problem()).is_empty()
	assert_array(catalog.mission_ids()).has_size(12)
	assert_str(String(catalog.mission_ids()[0])).is_equal("c1m1")
	assert_str(String(catalog.mission_ids()[11])).is_equal("c2m6")
	assert_str(catalog.find(&"c2m3").text_key("brief")).is_equal("mission.c2m3.brief")
	assert_object(catalog.find(&"c3m1")).is_null()
	assert_str(String(catalog.chapter_for_side(&"renew").side)).is_equal("renew")
	assert_object(catalog.chapter(3)).is_null()


func test_neighbours_stay_inside_the_chapter() -> void:
	var catalog: MissionCatalog = crafted(6)
	assert_object(catalog.previous(&"c1m1")).is_null()
	assert_object(catalog.previous(&"c2m1")).is_null()
	assert_str(String(catalog.previous(&"c1m4").id)).is_equal("c1m3")
	assert_str(String(catalog.next(&"c2m5").id)).is_equal("c2m6")
	assert_object(catalog.next(&"c1m6")).is_null()
	assert_object(catalog.next(&"nope")).is_null()


func test_broken_catalogs_report_a_problem() -> void:
	assert_str(MissionCatalog.new().problem()).is_not_empty()
	var swapped: MissionCatalog = crafted(2)
	swapped.chapters[1].number = 3
	assert_str(swapped.problem()).contains("in order")
	var same_side: MissionCatalog = crafted(2)
	same_side.chapters[1].side = &"fossil"
	assert_str(same_side.problem()).contains("side")
	var bad_id: MissionCatalog = crafted(2)
	bad_id.chapters[0].missions[1].id = &"c1m1"
	assert_str(bad_id.problem()).contains("c1m2")
	var out_of_place: MissionCatalog = crafted(2)
	out_of_place.chapters[0].missions[1].place = 5
	assert_str(out_of_place.problem()).contains("place")
	var wrong_side: MissionCatalog = crafted(2)
	wrong_side.chapters[0].missions[0].side = &"renew"
	assert_str(wrong_side.problem()).contains("side")
	var bad_par: MissionCatalog = crafted(2)
	bad_par.chapters[1].missions[0].par_ticks = -1
	assert_str(bad_par.problem()).contains("par_ticks")
	var over: MissionCatalog = crafted(2)
	over.chapters[0].planned = 1  # Two listed, one planned.
	assert_str(over.problem()).contains("more missions than planned")
	over.chapters[0].planned = 6
	assert_str(over.problem()).is_empty()
	assert_int(MissionCatalog.load_default().chapters[0].planned).is_equal(6)


func test_stars_win_bonus_and_par() -> void:
	var def: MissionDef = mission(1, 1, &"fossil", 9000)
	assert_int(def.stars_for(_win(9500, false))).is_equal(1)
	assert_int(def.stars_for(_win(9500, true))).is_equal(2)
	assert_int(def.stars_for(_win(9000, false))).is_equal(2)  # par is inclusive
	assert_int(def.stars_for(_win(9000, true))).is_equal(3)
	assert_int(def.stars_for(_win(9001, true))).is_equal(2)


func test_no_star_for_a_loss_and_no_third_star_when_assisted_or_without_par() -> void:
	var def: MissionDef = mission(1, 1, &"fossil", 9000)
	var lost: MatchSummary = _win(100, true)
	lost.outcome = MatchSummary.OUTCOME_LOSS
	assert_int(def.stars_for(lost)).is_equal(0)
	assert_int(def.stars_for(null)).is_equal(0)
	assert_int(def.stars_for(_win(100, true, true))).is_equal(2)
	assert_int(mission(1, 1, &"fossil", 0).stars_for(_win(1, true))).is_equal(2)
