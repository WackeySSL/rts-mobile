extends GdUnitTestSuite
## The timeout classes of the balance summary (row 252, report only): the class of a timed-out
## match (starved, unfinished, stalemate) from its closeout facts, the "ended by 15:00" count of a
## set run with a longer cap, and the block they add to the summary and the markdown.

const Classes: GDScript = preload("res://tests/smoke/timeout_class_summary.gd")
const Summary: GDScript = preload("res://tests/smoke/balance_summary.gd")


func _player(base: int, army: int, refineries: Array = [573, 4500]) -> Dictionary:
	return {"end_value": {"base": base, "army": army}, "refinery_ticks": {"done": refineries}}


func _record(end: String, first: Dictionary, second: Dictionary, end_tick: int = 0) -> Dictionary:
	return {"end": end, "match_end_tick": end_tick, "players": [first, second]}


## Starved comes first: both sides' second refinery after tick 8000 (or never: a site is -1, one
## refinery only is none), whatever the values. One side on time is not starved.
func test_starved_needs_both_second_refineries_late() -> void:
	var late: Dictionary = _player(8000, 9000, [753, 8001])
	var never: Dictionary = _player(8000, 0, [753, -1])
	assert_str(Classes.class_of(_record("timeout", late, never))).is_equal(Classes.STARVED)
	var one: Dictionary = _record("timeout", never, _player(8000, 0, [573]))
	assert_str(Classes.class_of(one)).is_equal(Classes.STARVED)
	var edge: Dictionary = _player(8000, 0, [753, 8000])
	var calm: Dictionary = _player(8000, 0, [753, 8001])
	assert_str(Classes.class_of(_record("timeout", calm, edge))).is_equal(Classes.STALEMATE)
	assert_int(Classes.second_refinery({"done": [9000, -1, 600, 4000]})).is_equal(4000)
	assert_int(Classes.second_refinery({"done": []})).is_equal(Classes.NEVER)


## Unfinished: an army at least 3x the other's and at least 3000 (either seat), or the base plus
## army at least 3x the other's; the edges are inclusive. Else a stalemate.
func test_unfinished_is_a_clear_lead_and_the_rest_is_a_stalemate() -> void:
	var army_lead: Dictionary = _record("timeout", _player(6000, 1000), _player(6000, 3000))
	assert_str(Classes.class_of(army_lead)).is_equal(Classes.UNFINISHED)
	var under_floor: Dictionary = _record("timeout", _player(6000, 2999), _player(6000, 0))
	assert_str(Classes.class_of(under_floor)).is_equal(Classes.STALEMATE)
	var under_ratio: Dictionary = _record("timeout", _player(6000, 3001), _player(6000, 9000))
	assert_str(Classes.class_of(under_ratio)).is_equal(Classes.STALEMATE)
	var total_lead: Dictionary = _record("timeout", _player(1000, 0), _player(1000, 2000))
	assert_str(Classes.class_of(total_lead)).is_equal(Classes.UNFINISHED)
	var total_under: Dictionary = _record("timeout", _player(1001, 0), _player(1000, 2000))
	assert_str(Classes.class_of(total_under)).is_equal(Classes.STALEMATE)
	var both_zero: Dictionary = _record("timeout", _player(0, 0), _player(0, 0))
	assert_str(Classes.class_of(both_zero)).is_equal(Classes.STALEMATE)


## A decided match, and a timeout of an older report without the facts, get no class.
func test_a_decided_match_or_an_older_record_has_no_class() -> void:
	for end: String in ["victory", "draw"]:
		assert_str(Classes.class_of(_record(end, _player(9000, 0), _player(0, 0)))).is_empty()
	var old: Dictionary = {"end_value": {"base": 100, "army": 0}}
	assert_str(Classes.class_of(_record("timeout", _player(9000, 0), old))).is_empty()


## A 20-minute set: the matches that ended by tick 13500 (inclusive) next to those that ended by
## the cap, and the classes of the timeouts at the cap, every class listed.
func test_a_longer_cap_counts_the_matches_ended_by_15_minutes() -> void:
	var matches: Array = [
		_record("victory", _player(0, 0), _player(9000, 0), 11000),
		_record("victory", _player(0, 0), _player(9000, 0), 13500),
		_record("draw", _player(0, 0), _player(0, 0), 13501),
		_record("victory", _player(0, 0), _player(9000, 0), 17000),
		_record("timeout", _player(6000, 9000), _player(6000, 0)),
		_record("timeout", _player(6000, 0, [753, 9000]), _player(6000, 0, [753])),
	]
	var built: Dictionary = Classes.build(matches, 18000)
	assert_int(built["cap"]).is_equal(18000)
	assert_int(built["matches"]).is_equal(6)
	assert_int(built["ended_by_base"]).is_equal(2)
	assert_int(built["ended"]).is_equal(4)
	assert_int(built["judged"]).is_equal(2)
	assert_dict(built["classes"]).is_equal({"starved": 1, "unfinished": 1, "stalemate": 0})
	var lines: PackedStringArray = PackedStringArray()
	Classes.append_lines(built, lines)
	var text: String = "\n".join(lines)
	assert_str(text).contains("### Timeouts by class (report only)")
	assert_str(text).contains(
		"Ended by 15:00 (tick 13500): 2 of 6; by the cap (tick 18000): 4 of 6."
	)
	assert_str(text).contains(
		"2 timeouts at the cap classed: 1 starved, 1 unfinished, 0 stalemate."
	)


## At the 15-minute cap there is no ended-by line, only the classes; with no timeout either, no
## block at all, so the other suites' summaries are as before.
func test_the_default_cap_shows_only_the_classes_and_no_timeout_no_block() -> void:
	var timeout: Dictionary = _record("timeout", _player(6000, 1000), _player(6000, 1000))
	var built: Dictionary = Classes.build([timeout], Classes.BASE_TICKS)
	assert_bool(built.has("ended_by_base")).is_false()
	var lines: PackedStringArray = PackedStringArray()
	Classes.append_lines(built, lines)
	assert_str("\n".join(lines)).not_contains("Ended by 15:00")
	assert_str("\n".join(lines)).contains("1 timeouts at the cap classed: 0 starved")
	var won: Dictionary = _record("victory", _player(0, 0), _player(9000, 0), 9000)
	assert_dict(Classes.build([won], Classes.BASE_TICKS)).is_empty()
	var empty: PackedStringArray = PackedStringArray()
	Classes.append_lines({}, empty)
	assert_int(empty.size()).is_equal(0)
