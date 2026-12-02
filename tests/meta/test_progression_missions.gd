extends GdUnitTestSuite
## Progression's mission branch (ADR 0056 section 13, plan P707): unlock order per chapter with the
## chapters independent, XP once per mission and once per star, nothing for a loss or a replay,
## the stars on the award, Double XP, no skirmish career count, the two trophy kinds and their
## back-fill, the save round trip, a save from before missions, a read-only save and the last side.

const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const Fixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")
const PAR: int = 9000

var _dir: String = ""
var _log: Array[String] = []


func before_test() -> void:
	_dir = "user://test_prog_missions_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	_log = []


func after_test() -> void:
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)


func _sink(text: String) -> void:
	_log.append(text)


func _save() -> Node:
	var save: Node = auto_free(load(SAVE_SCRIPT).new())
	save.call("set_path_override", _dir.path_join("save.cfg"))
	save.set("error_sink", _sink)
	return save


func _service(save: Node, per_chapter: int = 6) -> Node:
	var service: Node = auto_free(load(SERVICE_SCRIPT).new())
	service.set("error_sink", _sink)
	service.call("bind", save, null, null, Fixture.catalog(per_chapter, PAR))
	return service


func _book(service: Node) -> MissionBook:
	return service.get("missions") as MissionBook


## A mission try: `stars` 1 = a plain win, 2 = with every bonus, 3 = with the bonus inside par.
func _try(mission_id: StringName, stars: int, outcome: StringName = &"win") -> MatchSummary:
	var summary: MatchSummary = MatchSummary.new()
	summary.outcome = outcome
	summary.mission_id = mission_id
	summary.level = &"normal"
	summary.faction = &"fossil"
	summary.bonus_done = stars >= 2
	summary.ticks = PAR if stars >= 3 else PAR + 1
	return summary


func _award(service: Node, summary: MatchSummary) -> XpAward:
	return service.call("award_match", summary) as XpAward


func _xp(service: Node) -> int:
	return int(service.call("xp"))


func test_unlock_order_per_chapter_and_the_chapters_are_independent() -> void:
	var service: Node = _service(_save())
	var book: MissionBook = _book(service)
	assert_bool(book.is_unlocked(&"c1m1")).is_true()
	assert_bool(book.is_unlocked(&"c2m1")).is_true()
	assert_bool(book.is_unlocked(&"c1m2")).is_false()
	assert_bool(book.is_unlocked(&"c2m2")).is_false()
	assert_bool(book.is_unlocked(&"c9m9")).is_false()
	_award(service, _try(&"c1m1", 1, &"loss"))
	assert_bool(book.is_unlocked(&"c1m2")).is_false()
	_award(service, _try(&"c1m1", 1))
	assert_bool(book.is_unlocked(&"c1m2")).is_true()
	assert_bool(book.is_unlocked(&"c1m3")).is_false()
	assert_bool(book.is_unlocked(&"c2m2")).is_false()


func test_the_first_win_pays_120_and_each_new_star_30_once() -> void:
	var service: Node = _service(_save())
	var first: XpAward = _award(service, _try(&"c1m1", 1))
	assert_int(first.base_xp).is_equal(150)
	assert_int(first.stars).is_equal(1)
	assert_int(first.new_stars).is_equal(1)
	assert_str(String(first.id)).is_not_empty()
	var replay: XpAward = _award(service, _try(&"c1m1", 1))
	assert_int(replay.base_xp).is_equal(0)
	assert_int(replay.new_stars).is_equal(0)
	assert_str(String(replay.id)).is_empty()
	var better: XpAward = _award(service, _try(&"c1m1", 3))
	assert_int(better.base_xp).is_equal(60)
	assert_int(better.stars).is_equal(3)
	assert_int(better.new_stars).is_equal(2)
	assert_int(_award(service, _try(&"c1m1", 3)).base_xp).is_equal(0)
	assert_int(_award(service, _try(&"c1m1", 2)).base_xp).is_equal(0)
	assert_int(_xp(service)).is_equal(210)
	assert_int(_book(service).stars(&"c1m1")).is_equal(3)
	assert_int(_book(service).best_ticks(&"c1m1")).is_equal(PAR)


func test_a_loss_a_draw_a_surrender_and_an_abandoned_try_pay_and_change_nothing() -> void:
	var save: Node = _save()
	var service: Node = _service(save)
	for outcome: StringName in [&"loss", &"draw", &"surrender", &"abandoned"]:
		assert_object(_award(service, _try(&"c1m1", 3, outcome))).is_null()
	assert_int(_xp(service)).is_equal(0)
	(
		assert_bool((save.call("get_section", MissionProgress.SECTION) as Dictionary).is_empty())
		. is_true()
	)
	assert_bool(_book(service).is_won(&"c1m1")).is_false()


func test_an_unknown_mission_or_no_mission_catalog_gives_no_award() -> void:
	var service: Node = _service(_save())
	assert_object(_award(service, _try(&"c7m1", 3))).is_null()
	assert_str(_log.back()).contains("unknown mission")
	var shipped: Node = auto_free(load(SERVICE_SCRIPT).new())
	shipped.set("error_sink", _sink)
	shipped.call("bind", _save(), null)
	assert_object(_award(shipped, _try(&"c9m1", 3))).is_null()  # No chapter ships this id.
	assert_bool(_book(shipped).is_unlocked(&"c9m1")).is_false()


func test_a_paying_mission_award_takes_double_xp_once() -> void:
	var service: Node = _service(_save())
	var award: XpAward = _award(service, _try(&"c2m1", 2))
	assert_int(award.base_xp).is_equal(180)
	assert_bool(service.call("apply_bonus", award.id, 2)).is_true()
	assert_bool(service.call("apply_bonus", award.id, 2)).is_false()
	assert_int(_xp(service)).is_equal(360)


func test_missions_do_not_count_in_the_skirmish_career_or_match_trophies() -> void:
	var service: Node = _service(_save())
	var award: XpAward = _award(service, _try(&"c1m1", 3))
	var career: Dictionary = service.call("career")
	assert_int(career["finished"]).is_equal(0)
	assert_int(career["wins"]).is_equal(0)
	assert_dict(career["wins_faction"]).is_empty()
	# `clean_sheet` (a win with no building lost) is a skirmish trophy only.
	assert_array(award.trophies).is_empty()
	assert_bool(service.call("is_earned", &"clean_sheet")).is_false()


func test_chapter_trophies_and_full_marks() -> void:
	var service: Node = _service(_save())
	for place: int in range(1, 6):
		assert_array(_award(service, _try(MissionDef.id_for(1, place), 3)).trophies).is_empty()
	assert_array(_award(service, _try(&"c1m6", 1)).trophies).is_equal([&"the_treadline"])
	for place: int in range(1, 7):
		var award: XpAward = _award(service, _try(MissionDef.id_for(2, place), 3))
		assert_array(award.trophies).is_equal([&"still_air"] if place == 6 else [])
	assert_bool(service.call("is_earned", &"full_marks")).is_false()
	assert_array(_award(service, _try(&"c1m6", 3)).trophies).is_equal([&"full_marks"])
	assert_int(_xp(service)).is_equal(2520)


func test_mission_trophies_back_fill_from_saved_state() -> void:
	var save: Node = _save()
	var stars: Dictionary = {}
	for place: int in range(1, 7):
		stars[String(MissionDef.id_for(2, place))] = 1
	save.call("set_section", MissionProgress.SECTION, {"format": 1, "stars": stars})
	var service: Node = _service(save)
	assert_array(service.call("refresh_trophies")).contains([&"still_air"])
	assert_bool(service.call("is_earned", &"the_treadline")).is_false()
	assert_array(service.call("refresh_trophies")).is_empty()


func test_the_save_round_trip_keeps_the_missions_and_the_xp_in_one_flush() -> void:
	var save: Node = _save()
	var service: Node = _service(save)
	_award(service, _try(&"c1m1", 2))
	assert_bool(_book(service).set_last_side(&"renew")).is_true()
	assert_int(save.call("flush")).is_equal(OK)
	var reloaded: Node = _save()
	reloaded.call("_load")
	var again: Node = _service(reloaded)
	assert_int(_xp(again)).is_equal(180)
	assert_int(_book(again).stars(&"c1m1")).is_equal(2)
	assert_int(_book(again).best_ticks(&"c1m1")).is_equal(PAR + 1)
	assert_str(String(_book(again).last_side())).is_equal("renew")
	assert_bool(_book(again).is_unlocked(&"c1m2")).is_true()
	var section: Dictionary = reloaded.call("get_section", MissionProgress.SECTION)
	assert_int(section["format"]).is_equal(MissionProgress.FORMAT)
	assert_array(Array(section["paid"])).is_equal(["c1m1"])
	assert_int((section["stars_paid"] as Dictionary)["c1m1"]).is_equal(2)


func test_a_save_from_before_missions_migrates_without_loss() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "version", 1)
	config.set_value("progress", "xp", 300)
	config.set_value("progress", "next_award_id", 4)
	config.set_value("progress", "awards", [])
	config.set_value("progress", "lessons", ["basics"])
	config.set_value("career", "format", 1)
	config.set_value("career", "finished", 3)
	config.set_value("career", "wins", 2)
	config.set_value("career", "earned", ["first_sortie"])
	config.set_value("tutorial", "done", ["basics"])
	var body: String = config.encode_to_text()
	var file: FileAccess = FileAccess.open(_dir.path_join("save.cfg"), FileAccess.WRITE)
	file.store_string("; sha256=%s\n%s" % [body.sha256_text(), body])
	file.close()
	var save: Node = _save()
	save.call("_load")
	var service: Node = _service(save)
	var book: MissionBook = _book(service)
	assert_int(book.progress().stars.size()).is_equal(0)
	assert_str(String(book.last_side())).is_equal("fossil")
	assert_bool(book.is_unlocked(&"c1m1")).is_true()
	assert_bool(book.is_unlocked(&"c1m2")).is_false()
	assert_int(_award(service, _try(&"c1m1", 1)).base_xp).is_equal(150)
	assert_int(save.call("flush")).is_equal(OK)
	var reloaded: Node = _save()
	reloaded.call("_load")
	var progress: Dictionary = reloaded.call("get_section", &"progress")
	assert_int(progress["xp"]).is_equal(450)
	assert_array(progress["lessons"]).is_equal(["basics"])
	var career: Dictionary = reloaded.call("get_section", &"career")
	assert_int(career["finished"]).is_equal(3)
	assert_int(career["wins"]).is_equal(2)
	# The award back-fills what the old save already met; it earns no mission trophy.
	assert_array(Array(career["earned"])).contains(["first_sortie", "briefed", "ground_won"])
	assert_array(Array(career["earned"])).not_contains(["the_treadline", "full_marks"])
	var missions: Dictionary = reloaded.call("get_section", MissionProgress.SECTION)
	assert_int(missions["format"]).is_equal(MissionProgress.FORMAT)
	assert_dict(missions["stars"]).is_equal({"c1m1": 1})
	assert_array(_log).is_empty()


func test_a_read_only_save_changes_nothing() -> void:
	var save: Node = _save()
	var service: Node = _service(save)
	save.set("_read_only", true)
	assert_object(_award(service, _try(&"c1m1", 3))).is_null()
	assert_bool(_book(service).set_last_side(&"renew")).is_false()
	(
		assert_bool((save.call("get_section", MissionProgress.SECTION) as Dictionary).is_empty())
		. is_true()
	)
	assert_int(_xp(service)).is_equal(0)


func test_last_side_refuses_an_unknown_side() -> void:
	var service: Node = _service(_save())
	assert_bool(_book(service).set_last_side(&"pirates")).is_false()
	assert_str(String(_book(service).last_side())).is_equal("fossil")
	assert_bool(_book(service).set_last_side(&"renew")).is_true()
	assert_str(String(_book(service).last_side())).is_equal("renew")
