extends GdUnitTestSuite
## The balance gate's `PLAYER_ONLY` types (P266, ADR 0031 note of 2026-12-15) are reported and never
## banded or judged by check 4, so no AI data may name one: an AI that starts building a type must
## first take it off that list.

const Summary: GDScript = preload("res://tests/smoke/balance_summary.gd")


func test_no_ai_data_names_a_player_only_type() -> void:
	# The share band and check 4 skip a `PLAYER_ONLY` type, so an AI that starts building one must
	# first take it off that list: no opponent, build order or difficulty file may name it.
	var files: Array[String] = _tres_under("res://data/ai")
	assert_bool(files.has("res://data/ai/opponent_fossil.tres")).is_true()
	assert_bool(files.has("res://data/ai/build_orders/renew_standard.tres")).is_true()
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		for type_id: String in Summary.PLAYER_ONLY:
			(
				assert_bool(text.contains('"%s"' % type_id))
				. override_failure_message("%s names PLAYER_ONLY '%s'" % [path, type_id])
				. is_false()
			)


func _tres_under(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".tres"):
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_tres_under(folder.path_join(sub)))
	return found
