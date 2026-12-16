extends GdUnitTestSuite
## The timeout tiebreak of the balance summary (row 206, report only): the leader of a timed-out
## match from its players' `end_value`, the even margin and weights from data, and the block it
## adds to the summary and the markdown.

const Leader: GDScript = preload("res://tests/smoke/timeout_leader_summary.gd")
const Summary: GDScript = preload("res://tests/smoke/balance_summary.gd")


func _def(
	even_percent: int = 10, base_weight: int = 100, army_weight: int = 100
) -> TimeoutLeaderDef:
	var def: TimeoutLeaderDef = TimeoutLeaderDef.new()
	def.even_percent = even_percent
	def.base_weight = base_weight
	def.army_weight = army_weight
	return def


func _player(faction: String, seat: String, base: int, army: int) -> Dictionary:
	return {
		"faction": faction,
		"seat": seat,
		"level": "normal",
		"end_value": {"base": base, "army": army},
	}


func _record(end: String, first: Dictionary, second: Dictionary) -> Dictionary:
	return {"end": end, "players": [first, second]}


func test_the_data_file_carries_the_margin_and_the_weights() -> void:
	var def: TimeoutLeaderDef = load(Leader.DEF_PATH) as TimeoutLeaderDef
	assert_object(def).is_not_null()
	assert_array([def.base_weight, def.army_weight, def.even_percent]).is_equal([100, 100, 10])


## A clear lead: 10000 + 5000 against 6000 + 2000 is far outside 10 %.
func test_a_clear_lead_names_the_leading_player() -> void:
	var first: Dictionary = _player("fossil", "top", 10000, 5000)
	var second: Dictionary = _player("renew", "bottom", 6000, 2000)
	assert_str(Leader.leader(_record("timeout", first, second), _def())).is_equal("0")
	assert_str(Leader.leader(_record("timeout", second, first), _def())).is_equal("1")


## Even: 9000 against 10000 is exactly 10 % lower (even), 8999 is not; both 0 is even.
func test_within_the_margin_is_even_and_the_edge_is_inclusive() -> void:
	var ten: Dictionary = _player("fossil", "top", 10000, 0)
	var edge: Dictionary = _record("timeout", ten, _player("renew", "bottom", 9000, 0))
	assert_str(Leader.leader(edge, _def())).is_equal(Leader.EVEN)
	var past: Dictionary = _record("timeout", ten, _player("renew", "bottom", 8999, 0))
	assert_str(Leader.leader(past, _def())).is_equal("0")
	var zero: Dictionary = _record(
		"timeout", _player("fossil", "top", 0, 0), _player("renew", "bottom", 0, 0)
	)
	assert_str(Leader.leader(zero, _def())).is_equal(Leader.EVEN)


## The weights come from the def: with the army at 0 % only the buildings count.
func test_the_weights_choose_what_counts() -> void:
	var first: Dictionary = _player("fossil", "top", 5000, 9000)
	var second: Dictionary = _player("renew", "bottom", 8000, 1000)
	assert_str(Leader.leader(_record("timeout", first, second), _def())).is_equal("0")
	assert_str(Leader.leader(_record("timeout", first, second), _def(10, 100, 0))).is_equal("1")


## A decided match, and a timeout of an older report without `end_value`, get no leader.
func test_a_decided_match_or_an_older_record_has_no_leader() -> void:
	var first: Dictionary = _player("fossil", "top", 10000, 5000)
	var second: Dictionary = _player("renew", "bottom", 1000, 0)
	for end: String in ["victory", "draw"]:
		assert_str(Leader.leader(_record(end, first, second), _def())).is_empty()
	var old: Dictionary = {"faction": "renew", "seat": "bottom"}
	assert_str(Leader.leader(_record("timeout", first, old), _def())).is_empty()


func test_the_block_counts_leads_per_faction_and_seat_and_skips_decided_matches() -> void:
	var matches: Array = [
		_record("timeout", _player("fossil", "top", 9000, 0), _player("renew", "bottom", 100, 0)),
		_record("timeout", _player("renew", "top", 9000, 0), _player("fossil", "bottom", 100, 0)),
		_record("timeout", _player("fossil", "top", 5000, 0), _player("renew", "bottom", 5000, 0)),
		_record("victory", _player("fossil", "top", 9000, 0), _player("renew", "bottom", 0, 0)),
	]
	var built: Dictionary = Leader.build(matches)
	assert_int(built["judged"]).is_equal(3)
	assert_int(built["even"]).is_equal(1)
	assert_dict(built["leads"]["faction"]).is_equal({"fossil": 1, "renew": 1})
	assert_dict(built["leads"]["seat"]).is_equal({"top": 2})
	assert_bool(built["leads"].has("level")).is_false()
	var lines: PackedStringArray = PackedStringArray()
	Leader.append_lines(built, lines)
	var text: String = "\n".join(lines)
	assert_str(text).contains("### Timeouts by leader")
	assert_str(text).contains("3 timeouts judged, 1 even (within 10 %).")
	assert_str(text).contains("| seat | top | 2 |")
	# No timeout: no block.
	assert_dict(Leader.build([matches[3]])).is_empty()


## A real match record carries `end_value`: the buildings and armed units at the end, as values.
func test_a_smoke_record_carries_the_end_values() -> void:
	var record: Dictionary = Summary.Smoke.play(1, 300)
	for player: Dictionary in record["players"]:
		var value: Dictionary = player["end_value"]
		assert_int(int(value["base"])).is_greater(0)
		assert_int(int(value["army"])).is_greater_equal(0)
