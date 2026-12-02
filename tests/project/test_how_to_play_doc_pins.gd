extends GdUnitTestSuite
## A row of `docs/HOW_TO_PLAY.md` and its player text in `data/help/how_to_play.tres` are written
## apart on purpose (the doc is the spec, the help body the player's copy), so a change to one must
## make someone look at the other (P730 changed a row and not its help body). Each row with a help
## entry is pinned in `help_doc_pins.json` (beside this suite, test-only) by the SHA-256 of its text
## column: a changed row fails until its help body has been reviewed and the row re-pinned (the
## failure prints the new pin); a row with a help entry and no pin fails, and so does a pin whose
## row is gone.

const DOC: String = "res://docs/HOW_TO_PLAY.md"
const HELP: String = "res://data/help/how_to_play.tres"
const PINS: String = "res://tests/project/help_doc_pins.json"
const NOT_FOR_PLAYERS: String = "Not yet in the game"

var _help: HelpDef


func before_test() -> void:
	_help = load(HELP) as HelpDef


func after_test() -> void:
	_help = null


func test_every_pinned_row_is_unchanged() -> void:
	var pins: Dictionary = _pins()
	var rows: Dictionary = _texts(FileAccess.get_file_as_string(DOC))
	var checked: int = 0
	for id: String in rows:
		if not pins.has(id):
			continue
		checked += 1
		var now: String = String(rows[id]).sha256_text()
		(
			assert_str(now)
			. override_failure_message(
				(
					(
						"docs/HOW_TO_PLAY.md row %s changed: review its help body in"
						+ ' data/help/how_to_play.tres, then re-pin\n  "%s": "%s"'
					)
					% [id, id, now]
				)
			)
			. is_equal(String(pins[id]))
		)
	assert_int(checked).is_greater(100)


func test_every_row_with_help_text_is_pinned() -> void:
	var pins: Dictionary = _pins()
	var rows: Dictionary = _texts(FileAccess.get_file_as_string(DOC))
	for id: String in rows:
		(
			assert_bool(pins.has(id))
			. override_failure_message(
				(
					'row %s has help text and no pin; add\n  "%s": "%s"'
					% [id, id, rows[id].sha256_text()]
				)
			)
			. is_true()
		)


func test_every_pin_names_a_row_with_help_text() -> void:
	var rows: Dictionary = _texts(FileAccess.get_file_as_string(DOC))
	for id: String in _pins():
		assert_bool(rows.has(id)).override_failure_message("stale pin: " + id).is_true()


## The rule itself on a crafted doc: a wording change to one row moves only that row's pin.
func test_a_changed_row_moves_only_its_own_pin() -> void:
	var doc: String = FileAccess.get_file_as_string(DOC)
	var rows: Dictionary = _texts(doc)
	var id: String = rows.keys()[0]
	var changed: Dictionary = _texts(doc.replace(rows[id], rows[id] + " Now longer."))
	var moved: Array[String] = []
	for key: String in rows:
		if String(rows[key]).sha256_text() != String(changed[key]).sha256_text():
			moved.append(key)
	assert_array(moved).is_equal([id])


## Row id -> its text column, for every row of a player section that has a help entry.
func _texts(doc: String) -> Dictionary:
	var texts: Dictionary = {}
	var section: String = ""
	var in_table: bool = false
	for line: String in doc.split("\n"):
		if line.begins_with("## "):
			section = line.substr(3).strip_edges()
			in_table = false
		elif line.begins_with("| Id |"):
			in_table = true
		elif in_table and line.begins_with("|---"):
			continue
		elif in_table and line.begins_with("|"):
			var cells: PackedStringArray = line.split("|")
			var id: String = cells[1].strip_edges()
			if section != NOT_FOR_PLAYERS and _help.entry(StringName(id)) != null:
				texts[id] = cells[3].strip_edges()
		else:
			in_table = false
	return texts


func _pins() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PINS))
	(
		assert_bool(parsed is Dictionary)
		. override_failure_message(PINS + " is no JSON object")
		. is_true()
	)
	return parsed if parsed is Dictionary else {}
