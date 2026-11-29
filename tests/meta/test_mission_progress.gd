extends GdUnitTestSuite
## The `missions` save section (ADR 0056 section 13, plan P707): read with clamps and drops,
## unknown keys carried, the round trip, a save from before missions, XP once per mission and once
## per star, the best stars and time, and the last side.

const Fixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")

var _log: Array[String] = []


func before_test() -> void:
	_log = []


func _warn(text: String) -> void:
	_log.append(text)


func test_no_section_reads_as_nothing_played() -> void:
	var progress: MissionProgress = MissionProgress.read({}, _warn)
	assert_int(progress.format).is_equal(MissionProgress.FORMAT)
	assert_int(progress.stars_of(&"c1m1")).is_equal(0)
	assert_bool(progress.is_won(&"c1m1")).is_false()
	assert_int(progress.best_ticks_of(&"c1m1")).is_equal(0)
	assert_str(String(progress.side())).is_equal("fossil")
	assert_array(_log).is_empty()


func test_round_trip_keeps_everything_and_unknown_keys() -> void:
	var progress: MissionProgress = MissionProgress.read({"future": {"a": 1}}, _warn)
	progress.record_win(&"c1m1", 2, 4000, 120, 30)
	progress.record_win(&"c2m1", 3, 6000, 120, 30)
	progress.last_side = "renew"
	var section: Dictionary = progress.to_section()
	assert_dict(section["future"]).is_equal({"a": 1})
	var again: MissionProgress = MissionProgress.read(section, _warn)
	assert_dict(again.to_section()).is_equal(section)
	assert_int(again.stars_of(&"c1m1")).is_equal(2)
	assert_int(again.best_ticks_of(&"c2m1")).is_equal(6000)
	assert_str(String(again.side())).is_equal("renew")
	assert_array(_log).is_empty()


func test_read_clamps_and_drops_malformed_entries() -> void:
	var raw: Dictionary = {
		"format": 1,
		"stars": {"c1m1": 9, "c1m2": -4, "c1m3": "x", "a=b": 2},
		"best_ticks": {"c1m1": 0, "c1m2": 2000000000},
		"paid": ["c1m1", "c1m1", 7, "a;b"],
		"stars_paid": {"c1m1": 5, "c1m2": -1},
		"last_side": "pirates",
	}
	var progress: MissionProgress = MissionProgress.read(raw, _warn)
	assert_int(progress.stars_of(&"c1m1")).is_equal(3)
	assert_int(progress.stars_of(&"c1m2")).is_equal(1)
	assert_bool(progress.stars.has("c1m3")).is_false()
	assert_bool(progress.stars.has("a=b")).is_false()
	assert_int(progress.best_ticks_of(&"c1m1")).is_equal(1)
	assert_int(progress.best_ticks_of(&"c1m2")).is_equal(MatchSetup.LIMIT)
	assert_array(Array(progress.paid)).is_equal(["c1m1"])
	assert_int(progress.stars_paid["c1m1"]).is_equal(3)
	assert_int(progress.stars_paid["c1m2"]).is_equal(0)
	assert_str(progress.last_side).is_empty()
	assert_int(_log.size()).is_equal(6)  # c1m3, a=b, the second c1m1, 7, a;b, pirates


func test_known_keys_without_a_format_are_not_trusted() -> void:
	var progress: MissionProgress = MissionProgress.read({"stars": {"c1m1": 3}}, _warn)
	assert_int(progress.stars_of(&"c1m1")).is_equal(0)


func test_xp_pays_the_first_win_once_and_each_star_once() -> void:
	var progress: MissionProgress = MissionProgress.read({}, _warn)
	assert_int(progress.record_win(&"c1m1", 1, 5000, 120, 30)).is_equal(150)
	assert_int(progress.record_win(&"c1m1", 1, 4000, 120, 30)).is_equal(0)
	assert_int(progress.record_win(&"c1m1", 3, 6000, 120, 30)).is_equal(60)
	assert_int(progress.record_win(&"c1m1", 2, 3000, 120, 30)).is_equal(0)
	assert_int(progress.record_win(&"c1m1", 3, 3000, 120, 30)).is_equal(0)
	assert_int(progress.stars_of(&"c1m1")).is_equal(3)
	assert_int(progress.best_ticks_of(&"c1m1")).is_equal(3000)


func test_every_mission_with_every_star_pays_2520_in_all() -> void:
	var progress: MissionProgress = MissionProgress.read({}, _warn)
	var total: int = 0
	var catalog: MissionCatalog = Fixture.catalog(6)
	for id: StringName in catalog.mission_ids():
		total += progress.record_win(id, 3, 100, 120, 30)
		total += progress.record_win(id, 3, 50, 120, 30)
	assert_int(total).is_equal(2520)
	assert_int(progress.total_stars(catalog.mission_ids())).is_equal(36)
	var fewer: Array[StringName] = [&"c1m1", &"gone"]
	assert_int(progress.total_stars(fewer)).is_equal(3)
