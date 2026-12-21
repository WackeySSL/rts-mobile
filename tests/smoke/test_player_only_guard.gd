extends GdUnitTestSuite
## The balance gate's `PLAYER_ONLY` types (P266, ADR 0031 note of 2026-12-15; Michael's player-only
## set of 2026-12-21, ADR 0030 note, row P4B-1) are reported and never banded or judged by check 4,
## so no AI build order or difficulty may name one: an AI that starts building a type must first
## take it off that list. The opponent defs may name the aircraft and drone types in their air
## fields only (`fighter_type`, `bomber_type`, `drone_type`): `AiProduction` would build them once
## the AI owns an airfield, so that is allowed only while no shipped build order names an airfield
## (`test_ai_air_tech.gd` locks that too); an order that brings the airfield back fails here until
## the air and drone types leave `PLAYER_ONLY`.

const Summary: GDScript = preload("res://tests/smoke/balance_summary.gd")
## The opponent def fields that may name an aircraft or drone type (read to count, never built).
const AIR_FIELDS: Array[String] = ["fighter_type", "bomber_type", "drone_type"]


func test_no_ai_data_names_a_player_only_type() -> void:
	# The share band and check 4 skip a `PLAYER_ONLY` type, so an AI that starts building one must
	# first take it off that list: no build order or difficulty file may name it, and an opponent
	# def only in its air fields while no build order names an airfield.
	var files: Array[String] = _tres_under("res://data/ai")
	assert_bool(files.has("res://data/ai/opponent_fossil.tres")).is_true()
	assert_bool(files.has("res://data/ai/build_orders/renew_standard.tres")).is_true()
	var airfield: bool = false
	for path: String in _tres_under("res://data/ai/build_orders"):
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			airfield = airfield or (not line.begins_with(";") and line.contains("_airfield"))
	for path: String in files:
		var opponent: bool = path.get_file().begins_with("opponent_") and not airfield
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			var field: String = line.get_slice(" = ", 0)
			for type_id: String in Summary.PLAYER_ONLY:
				var named: bool = line.contains('"%s"' % type_id)
				var allowed: bool = opponent and field in AIR_FIELDS
				(
					assert_bool(named and not allowed)
					. override_failure_message("%s names PLAYER_ONLY '%s'" % [path, type_id])
					. is_false()
				)


func test_the_player_only_set_is_michaels_and_leaves_the_ai_types_gated() -> void:
	# Michael, 2026-12-21: "kun for spilleren" (ADR 0030 note): both factions' fighters, bombers,
	# drone squads and transports, and the two ground carriers.
	var sorted: Array[String] = Summary.PLAYER_ONLY.duplicate()
	sorted.sort()
	assert_array(Summary.PLAYER_ONLY).is_equal(sorted)
	assert_int(Summary.PLAYER_ONLY.size()).is_equal(10)
	var factions: Array[String] = ["fossil", "renew"]
	var rosters: Dictionary[String, Array] = Summary.rosters_of(factions)
	var ungated: Array[String] = Summary.ungated_of(factions)
	var gated: Array[String] = []
	for faction: String in rosters:
		for type_id: String in rosters[faction]:
			if not type_id in ungated:
				gated.append(type_id)
	# 28 roster types: 2 HQ vehicles (`owned_max`) and the 10 player-only types are not gated.
	assert_int(rosters["fossil"].size() + rosters["renew"].size()).is_equal(28)
	assert_int(ungated.size()).is_equal(12)
	assert_int(gated.size()).is_equal(16)
	for type_id: String in Summary.PLAYER_ONLY:
		assert_bool(type_id in ungated).override_failure_message(type_id).is_true()


func _tres_under(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".tres"):
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_tres_under(folder.path_join(sub)))
	return found
